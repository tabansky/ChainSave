//! Relay ACK retention: advance device cursors and garbage-collect acked changes.

use axum::Extension;
use axum::Json;
use axum::extract::rejection::JsonRejection;
use axum::extract::{Path, State};
use axum::http::StatusCode;
use serde::Deserialize;
use sqlx::{PgPool, Postgres, Transaction};

use crate::auth::AuthDevice;
use crate::control::require_space;
use crate::error::AppError;
use crate::state::AppState;

/// `POST /v1/relay/{spaceId}/acks` body.
#[derive(Debug, Deserialize)]
pub struct AckBody {
    seq: i64,
}

/// Records the caller's ACK and collects changes every live device has acked.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the path names another space,
/// [`AppError::bad_request`] when the body is malformed or the sequence exceeds
/// the space head, [`AppError::internal`] on database failure.
pub async fn ack(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(space_id): Path<String>,
    payload: Result<Json<AckBody>, JsonRejection>,
) -> Result<StatusCode, AppError> {
    require_space(&auth, &space_id)?;
    let Json(body) = payload?;
    apply_ack(&state.pool, &space_id, &auth.device_id, body.seq).await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Advances `device_id`'s ACK cursor to `seq` and garbage-collects freed changes.
///
/// # Errors
///
/// Returns [`AppError::bad_request`] when `seq` is negative or exceeds the space
/// head, [`AppError::not_found`] when the space is missing, and
/// [`AppError::internal`] on database failure.
pub async fn apply_ack(
    pool: &PgPool,
    space_id: &str,
    device_id: &str,
    seq: i64,
) -> Result<(), AppError> {
    if seq < 0 {
        return Err(AppError::bad_request());
    }
    let mut tx = pool.begin().await.map_err(|_| AppError::internal())?;
    let head: Option<i64> =
        sqlx::query_scalar("SELECT head_seq FROM spaces WHERE space_id = $1 FOR UPDATE")
            .bind(space_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;
    let head = head.ok_or_else(AppError::not_found)?;
    if seq > head {
        return Err(AppError::bad_request());
    }

    sqlx::query(
        "UPDATE device_cursors \
         SET last_ack_seq = GREATEST(last_ack_seq, $3), last_ack_at = now() \
         WHERE space_id = $1 AND device_id = $2",
    )
    .bind(space_id)
    .bind(device_id)
    .bind(seq)
    .execute(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;

    gc_changes_in(&mut tx, space_id).await?;
    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(())
}

/// Deletes changes acknowledged by every live device and returns their sequences.
///
/// # Errors
///
/// Returns [`AppError::internal`] on database failure.
pub async fn gc_changes(pool: &PgPool, space_id: &str) -> Result<Vec<i64>, AppError> {
    let mut tx = pool.begin().await.map_err(|_| AppError::internal())?;
    // Lock the space first so this path orders its locks like `apply_ack`.
    let locked: Option<i32> =
        sqlx::query_scalar("SELECT 1 FROM spaces WHERE space_id = $1 FOR UPDATE")
            .bind(space_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;
    if locked.is_none() {
        return Ok(Vec::new());
    }
    let deleted = gc_changes_in(&mut tx, space_id).await?;
    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(deleted)
}

async fn gc_changes_in(
    tx: &mut Transaction<'_, Postgres>,
    space_id: &str,
) -> Result<Vec<i64>, AppError> {
    let threshold: Option<i64> = sqlx::query_scalar(
        "SELECT MIN(dc.last_ack_seq) FROM device_cursors dc \
         JOIN devices d USING (space_id, device_id) \
         WHERE dc.space_id = $1 AND d.revoked_at IS NULL",
    )
    .bind(space_id)
    .fetch_one(&mut **tx)
    .await
    .map_err(|_| AppError::internal())?;
    let Some(threshold) = threshold else {
        return Ok(Vec::new());
    };

    let deleted: Vec<(i64, i32)> = sqlx::query_as(
        "DELETE FROM changes WHERE space_id = $1 AND change_seq <= $2 \
         RETURNING change_seq, payload_size",
    )
    .bind(space_id)
    .bind(threshold)
    .fetch_all(&mut **tx)
    .await
    .map_err(|_| AppError::internal())?;
    if deleted.is_empty() {
        return Ok(Vec::new());
    }

    let freed: i64 = deleted.iter().map(|(_, size)| i64::from(*size)).sum();
    sqlx::query("UPDATE spaces SET used_bytes = GREATEST(used_bytes - $2, 0) WHERE space_id = $1")
        .bind(space_id)
        .bind(freed)
        .execute(&mut **tx)
        .await
        .map_err(|_| AppError::internal())?;

    let mut seqs: Vec<i64> = deleted.into_iter().map(|(seq, _)| seq).collect();
    seqs.sort_unstable();
    Ok(seqs)
}
