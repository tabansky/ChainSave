//! Temporary snapshot chunk storage for a pairing session.

use axum::Extension;
use axum::Json;
use axum::body::Bytes;
use axum::extract::rejection::{BytesRejection, JsonRejection};
use axum::extract::{Path, State};
use axum::http::{StatusCode, header};
use axum::response::IntoResponse;
use chrono::Utc;
use serde::Deserialize;
use serde_json::{Value, json};

use crate::auth::AuthDevice;
use crate::error::AppError;
use crate::state::AppState;

use super::sessions::{parse_id, session_ttl};

type UploadRow = (String, Option<String>, Option<String>, i64);
type FinalizeRow = (String, Option<String>, Option<String>, Option<i64>);
type ManifestRow = (
    String,
    Option<String>,
    Option<String>,
    Option<i32>,
    Option<String>,
    Option<i64>,
    Option<i64>,
    Option<i32>,
    Option<String>,
);

/// `POST .../snapshot/finalize` body.
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct FinalizeSnapshot {
    chunk_count: i64,
    plaintext_digest: String,
    snapshot: SnapshotMetadata,
}

/// Snapshot metadata the target needs to accept the downloaded chunks.
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SnapshotMetadata {
    seq: i64,
    epoch: i64,
    schema_version: i64,
    state_hash: String,
}

/// Uploads the next chunk of the source's snapshot.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing or expired,
/// [`AppError::forbidden`] when the caller is not the session's source,
/// [`AppError::conflict`] when the chunk is out of order or a retry differs
/// from the stored bytes, [`AppError::payload_too_large`] for a chunk over the
/// configured size plus slack, [`AppError::quota_exceeded`] when the snapshot
/// would exceed its byte limit, and [`AppError::internal`] on database failure.
pub async fn upload_chunk(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path((pairing_id, index)): Path<(String, u32)>,
    body: Result<Bytes, BytesRejection>,
) -> Result<StatusCode, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let body = body.map_err(|_| AppError::payload_too_large())?;
    let chunk_limit = state.config.snapshot_chunk_bytes.saturating_add(4096);
    if body.len() > chunk_limit {
        return Err(AppError::payload_too_large());
    }
    let index = i32::try_from(index).map_err(|_| AppError::bad_request())?;

    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let row: Option<UploadRow> = sqlx::query_as(
        "SELECT state, space_id, source_device_id, snapshot_bytes \
         FROM pairing_sessions WHERE pairing_id = $1 AND expires_at > now() FOR UPDATE",
    )
    .bind(pairing_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    let (state_name, space_id, source_device_id, snapshot_bytes) =
        row.ok_or_else(AppError::not_found)?;
    require_source(space_id.as_deref(), source_device_id.as_deref(), &auth)?;
    if !matches!(state_name.as_str(), "authorized" | "ready") {
        return Err(AppError::conflict());
    }

    let stored: i64 =
        sqlx::query_scalar("SELECT count(*) FROM snapshot_chunks WHERE pairing_id = $1")
            .bind(pairing_id)
            .fetch_one(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;

    if i64::from(index) < stored {
        let existing: Option<Vec<u8>> = sqlx::query_scalar(
            "SELECT data FROM snapshot_chunks WHERE pairing_id = $1 AND chunk_index = $2",
        )
        .bind(pairing_id)
        .bind(index)
        .fetch_optional(&mut *tx)
        .await
        .map_err(|_| AppError::internal())?;
        let existing = existing.ok_or_else(AppError::internal)?;
        if existing.as_slice() == body.as_ref() {
            tx.commit().await.map_err(|_| AppError::internal())?;
            return Ok(StatusCode::OK);
        }
        return Err(AppError::conflict());
    }
    if i64::from(index) > stored {
        return Err(AppError::conflict());
    }

    let size = i64::try_from(body.len()).map_err(|_| AppError::payload_too_large())?;
    if snapshot_bytes.saturating_add(size) > state.config.snapshot_max_bytes {
        return Err(AppError::quota_exceeded());
    }
    let size_bytes = i32::try_from(body.len()).map_err(|_| AppError::payload_too_large())?;
    sqlx::query(
        "INSERT INTO snapshot_chunks (pairing_id, chunk_index, data, size_bytes) \
         VALUES ($1, $2, $3, $4)",
    )
    .bind(pairing_id)
    .bind(index)
    .bind(body.as_ref())
    .bind(size_bytes)
    .execute(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    sqlx::query(
        "UPDATE pairing_sessions SET snapshot_bytes = snapshot_bytes + $2 WHERE pairing_id = $1",
    )
    .bind(pairing_id)
    .bind(size)
    .execute(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(StatusCode::OK)
}

/// Records the snapshot metadata and marks the session ready for the target.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing or expired,
/// [`AppError::forbidden`] when the caller is not the session's source,
/// [`AppError::conflict`] when the session is not `authorized` or `ready`,
/// [`AppError::bad_request`] when the chunk count or digest is invalid or the
/// snapshot metadata disagrees with the session or space, and
/// [`AppError::internal`] on database failure.
pub async fn finalize(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(pairing_id): Path<String>,
    payload: Result<Json<FinalizeSnapshot>, JsonRejection>,
) -> Result<StatusCode, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let Json(body) = payload?;

    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let row: Option<FinalizeRow> = sqlx::query_as(
        "SELECT state, space_id, source_device_id, snapshot_seq \
         FROM pairing_sessions WHERE pairing_id = $1 AND expires_at > now() FOR UPDATE",
    )
    .bind(pairing_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    let (state_name, space_id, source_device_id, session_seq) =
        row.ok_or_else(AppError::not_found)?;
    require_source(space_id.as_deref(), source_device_id.as_deref(), &auth)?;
    if !matches!(state_name.as_str(), "authorized" | "ready") {
        return Err(AppError::conflict());
    }

    let stored: i64 =
        sqlx::query_scalar("SELECT count(*) FROM snapshot_chunks WHERE pairing_id = $1")
            .bind(pairing_id)
            .fetch_one(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;
    if stored == 0 || body.chunk_count != stored {
        return Err(AppError::bad_request());
    }
    if body.plaintext_digest.len() != 64
        || !body
            .plaintext_digest
            .bytes()
            .all(|byte| byte.is_ascii_hexdigit())
    {
        return Err(AppError::bad_request());
    }

    let space_id = space_id.ok_or_else(AppError::not_found)?;
    let space: Option<(i64, i64)> =
        sqlx::query_as("SELECT epoch, head_seq FROM spaces WHERE space_id = $1")
            .bind(&space_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;
    let (epoch, head_seq) = space.ok_or_else(AppError::not_found)?;
    let session_seq = session_seq.ok_or_else(AppError::internal)?;
    if body.snapshot.seq != session_seq
        || body.snapshot.epoch != epoch
        || body.snapshot.schema_version != crate::SYNC_SCHEMA_VERSION
        || !(0..=head_seq).contains(&body.snapshot.seq)
    {
        return Err(AppError::bad_request());
    }
    let chunk_count = i32::try_from(stored).map_err(|_| AppError::internal())?;
    let schema_version =
        i32::try_from(body.snapshot.schema_version).map_err(|_| AppError::bad_request())?;

    sqlx::query(
        "UPDATE pairing_sessions SET state = 'ready', snapshot_chunk_count = $2, \
         snapshot_plaintext_digest = $3, snapshot_seq = $4, snapshot_epoch = $5, \
         snapshot_schema_version = $6, snapshot_state_hash = $7 WHERE pairing_id = $1",
    )
    .bind(pairing_id)
    .bind(chunk_count)
    .bind(&body.plaintext_digest)
    .bind(body.snapshot.seq)
    .bind(body.snapshot.epoch)
    .bind(schema_version)
    .bind(&body.snapshot.state_hash)
    .execute(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(StatusCode::OK)
}

/// Returns the finalized snapshot manifest to the target device.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing or expired,
/// [`AppError::forbidden`] when the caller is not the session's target,
/// [`AppError::conflict`] when the snapshot is not ready or complete, and
/// [`AppError::internal`] on database failure.
pub async fn manifest(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(pairing_id): Path<String>,
) -> Result<Json<Value>, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let row: Option<ManifestRow> = sqlx::query_as(
        "SELECT state, space_id, target_device_id, snapshot_chunk_count, \
         snapshot_plaintext_digest, snapshot_seq, snapshot_epoch, \
         snapshot_schema_version, snapshot_state_hash \
         FROM pairing_sessions WHERE pairing_id = $1 AND expires_at > now()",
    )
    .bind(pairing_id)
    .fetch_optional(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;
    let (
        state_name,
        space_id,
        target_device_id,
        chunk_count,
        plaintext_digest,
        seq,
        epoch,
        schema_version,
        state_hash,
    ) = row.ok_or_else(AppError::not_found)?;
    require_target(space_id.as_deref(), target_device_id.as_deref(), &auth)?;
    if !matches!(state_name.as_str(), "ready" | "complete") {
        return Err(AppError::conflict());
    }

    Ok(Json(json!({
        "chunkCount": chunk_count,
        "plaintextDigest": plaintext_digest,
        "snapshot": {
            "seq": seq,
            "epoch": epoch,
            "schemaVersion": schema_version,
            "stateHash": state_hash,
        },
    })))
}

/// Returns one stored chunk to the target device.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session or chunk is missing,
/// [`AppError::forbidden`] when the caller is not the session's target,
/// [`AppError::conflict`] when the snapshot is not ready or complete, and
/// [`AppError::internal`] on database failure.
pub async fn download_chunk(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path((pairing_id, index)): Path<(String, u32)>,
) -> Result<impl IntoResponse, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let index = i32::try_from(index).map_err(|_| AppError::bad_request())?;
    let row: Option<(String, Option<String>, Option<String>)> = sqlx::query_as(
        "SELECT state, space_id, target_device_id \
         FROM pairing_sessions WHERE pairing_id = $1 AND expires_at > now()",
    )
    .bind(pairing_id)
    .fetch_optional(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;
    let (state_name, space_id, target_device_id) = row.ok_or_else(AppError::not_found)?;
    require_target(space_id.as_deref(), target_device_id.as_deref(), &auth)?;
    if !matches!(state_name.as_str(), "ready" | "complete") {
        return Err(AppError::conflict());
    }

    let data: Option<Vec<u8>> = sqlx::query_scalar(
        "SELECT data FROM snapshot_chunks WHERE pairing_id = $1 AND chunk_index = $2",
    )
    .bind(pairing_id)
    .bind(index)
    .fetch_optional(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;
    let data = data.ok_or_else(AppError::not_found)?;
    Ok(([(header::CONTENT_TYPE, "application/octet-stream")], data))
}

/// Marks the snapshot complete and deletes its temporary chunk rows.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing or expired,
/// [`AppError::forbidden`] when the caller is not the session's target,
/// [`AppError::conflict`] when the snapshot is not ready, and
/// [`AppError::internal`] on database failure.
pub async fn complete(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(pairing_id): Path<String>,
) -> Result<StatusCode, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let row: Option<(String, Option<String>, Option<String>)> = sqlx::query_as(
        "SELECT state, space_id, target_device_id \
         FROM pairing_sessions WHERE pairing_id = $1 AND expires_at > now() FOR UPDATE",
    )
    .bind(pairing_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    let (state_name, space_id, target_device_id) = row.ok_or_else(AppError::not_found)?;
    require_target(space_id.as_deref(), target_device_id.as_deref(), &auth)?;
    if state_name != "ready" {
        return Err(AppError::conflict());
    }

    let expires_at = Utc::now() + session_ttl(&state)?;
    sqlx::query(
        "UPDATE pairing_sessions SET state = 'complete', expires_at = $2 WHERE pairing_id = $1",
    )
    .bind(pairing_id)
    .bind(expires_at)
    .execute(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    sqlx::query("DELETE FROM snapshot_chunks WHERE pairing_id = $1")
        .bind(pairing_id)
        .execute(&mut *tx)
        .await
        .map_err(|_| AppError::internal())?;
    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(StatusCode::NO_CONTENT)
}

fn require_source(
    space_id: Option<&str>,
    source_device_id: Option<&str>,
    auth: &AuthDevice,
) -> Result<(), AppError> {
    if source_device_id == Some(auth.device_id.as_str()) && space_id == Some(auth.space_id.as_str())
    {
        Ok(())
    } else {
        Err(AppError::forbidden())
    }
}

fn require_target(
    space_id: Option<&str>,
    target_device_id: Option<&str>,
    auth: &AuthDevice,
) -> Result<(), AppError> {
    if target_device_id == Some(auth.device_id.as_str()) && space_id == Some(auth.space_id.as_str())
    {
        Ok(())
    } else {
        Err(AppError::forbidden())
    }
}
