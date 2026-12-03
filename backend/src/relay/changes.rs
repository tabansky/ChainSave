//! Relay change-set push and pull.

use axum::Extension;
use axum::Json;
use axum::body::Bytes;
use axum::extract::rejection::{BytesRejection, QueryRejection};
use axum::extract::{Path, Query, State};
use serde::Deserialize;
use serde_json::{Value, json};

use crate::SYNC_SCHEMA_VERSION;
use crate::auth::AuthDevice;
use crate::control::require_space;
use crate::error::AppError;
use crate::state::AppState;

/// Pull page size when the client does not ask for one.
const DEFAULT_LIMIT: i64 = 100;
/// Largest pull page the relay will return.
const MAX_LIMIT: i64 = 200;

/// `GET /v1/relay/{spaceId}/changes` query string.
#[derive(Debug, Deserialize)]
pub struct PullQuery {
    since: Option<i64>,
    limit: Option<i64>,
}

/// Rejects a change set that is malformed or bound to another identity.
///
/// # Errors
///
/// Returns [`AppError::bad_request`] when the payload is not an object, a
/// required field is missing or has the wrong type, the space or schema version
/// differs from the relay, or the epoch is stale. Returns
/// [`AppError::forbidden`] when `senderDeviceId` is not the authenticated device.
pub fn validate_change(
    payload: &Value,
    space_id: &str,
    sender_id: &str,
    epoch: i64,
) -> Result<(), AppError> {
    let object = payload.as_object().ok_or_else(AppError::bad_request)?;
    let text = |name: &str| {
        object
            .get(name)
            .and_then(Value::as_str)
            .ok_or_else(AppError::bad_request)
    };
    text("changeId")?;
    text("baseStateHash")?;
    text("newStateHash")?;
    text("manifestDelta")?;
    text("signature")?;
    if object.get("entities").and_then(Value::as_array).is_none()
        || object.get("blobs").and_then(Value::as_array).is_none()
    {
        return Err(AppError::bad_request());
    }
    if text("spaceId")? != space_id {
        return Err(AppError::bad_request());
    }
    if text("senderDeviceId")? != sender_id {
        return Err(AppError::forbidden());
    }
    if object.get("schemaVersion").and_then(Value::as_i64) != Some(SYNC_SCHEMA_VERSION)
        || object.get("epoch").and_then(Value::as_i64) != Some(epoch)
    {
        return Err(AppError::bad_request());
    }
    Ok(())
}

/// Appends a change set and advances the space head, idempotently by change id.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the path names another space or the
/// change was sent by another device, [`AppError::bad_request`] when the body is
/// malformed or fails [`validate_change`], [`AppError::payload_too_large`] when
/// the body exceeds [`crate::config::Config::change_max_bytes`],
/// [`AppError::not_found`] when the space is missing,
/// [`AppError::quota_exceeded`] when the change would exceed the space quota, and
/// [`AppError::internal`] on database failure.
pub async fn push_change(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(space_id): Path<String>,
    body: Result<Bytes, BytesRejection>,
) -> Result<Json<Value>, AppError> {
    require_space(&auth, &space_id)?;
    let body = body.map_err(|_| AppError::payload_too_large())?;
    if body.len() > state.config.change_max_bytes {
        return Err(AppError::payload_too_large());
    }
    let payload: Value = serde_json::from_slice(&body).map_err(|_| AppError::bad_request())?;

    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let epoch: Option<i64> =
        sqlx::query_scalar("SELECT epoch FROM spaces WHERE space_id = $1 FOR UPDATE")
            .bind(&space_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;
    let epoch = epoch.ok_or_else(AppError::not_found)?;

    validate_change(&payload, &space_id, &auth.device_id, epoch)?;

    let change_id = payload["changeId"]
        .as_str()
        .ok_or_else(AppError::bad_request)?;
    let new_state_hash = payload["newStateHash"]
        .as_str()
        .ok_or_else(AppError::bad_request)?;

    let existing: Option<i64> =
        sqlx::query_scalar("SELECT change_seq FROM changes WHERE space_id = $1 AND change_id = $2")
            .bind(&space_id)
            .bind(change_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;
    if let Some(seq) = existing {
        tx.commit().await.map_err(|_| AppError::internal())?;
        return Ok(Json(json!({ "seq": seq, "changeId": change_id })));
    }

    let size = i32::try_from(body.len()).map_err(|_| AppError::payload_too_large())?;
    let seq: Option<i64> = sqlx::query_scalar(
        "UPDATE spaces SET head_seq = head_seq + 1, used_bytes = used_bytes + $2, \
         head_state_hash = $3, head_epoch = $4, head_schema_version = $5 \
         WHERE space_id = $1 AND used_bytes + $2 <= quota_bytes RETURNING head_seq",
    )
    .bind(&space_id)
    .bind(i64::from(size))
    .bind(new_state_hash)
    .bind(epoch)
    .bind(SYNC_SCHEMA_VERSION)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    let seq = seq.ok_or_else(AppError::quota_exceeded)?;

    sqlx::query(
        "INSERT INTO changes \
         (space_id, change_seq, change_id, sender_device_id, epoch, payload, payload_size) \
         VALUES ($1, $2, $3, $4, $5, $6, $7)",
    )
    .bind(&space_id)
    .bind(seq)
    .bind(change_id)
    .bind(&auth.device_id)
    .bind(epoch)
    .bind(&payload)
    .bind(size)
    .execute(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;

    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(Json(json!({ "seq": seq, "changeId": change_id })))
}

/// Returns changes after the caller's cursor and records the pull.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the path names another space and
/// [`AppError::internal`] on database failure.
pub async fn pull_changes(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(space_id): Path<String>,
    query: Result<Query<PullQuery>, QueryRejection>,
) -> Result<Json<Value>, AppError> {
    require_space(&auth, &space_id)?;
    let Query(query) = query.map_err(|_| AppError::bad_request())?;
    let since = query.since.unwrap_or(0);
    let limit = query.limit.unwrap_or(DEFAULT_LIMIT).clamp(1, MAX_LIMIT);

    let rows: Vec<(i64, Value)> = sqlx::query_as(
        "SELECT change_seq, payload FROM changes \
         WHERE space_id = $1 AND change_seq > $2 ORDER BY change_seq LIMIT $3",
    )
    .bind(&space_id)
    .bind(since)
    .bind(limit)
    .fetch_all(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;

    if let Some((seq, _)) = rows.last() {
        sqlx::query(
            "UPDATE device_cursors SET last_pulled_seq = GREATEST(last_pulled_seq, $3) \
             WHERE space_id = $1 AND device_id = $2",
        )
        .bind(&space_id)
        .bind(&auth.device_id)
        .bind(seq)
        .execute(&state.pool)
        .await
        .map_err(|_| AppError::internal())?;
    }

    let changes: Vec<Value> = rows
        .into_iter()
        .map(|(seq, payload)| json!({ "seq": seq, "payload": payload }))
        .collect();
    Ok(Json(json!({ "changes": changes })))
}
