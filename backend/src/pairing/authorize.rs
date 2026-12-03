//! Pairing authorization: the source registers the target device.

use axum::Extension;
use axum::Json;
use axum::extract::rejection::JsonRejection;
use axum::extract::{Path, State};
use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use chrono::Utc;
use serde::Deserialize;
use serde_json::{Value, json};

use crate::auth::AuthDevice;
use crate::certs::{CertError, DeviceCert, verify_cert_chain};
use crate::control::devices::register_device_tx;
use crate::error::AppError;
use crate::state::AppState;

use super::sessions::{parse_id, session_ttl};

/// Largest sealed key envelope accepted for a device.
const MAX_ENVELOPE_BYTES: usize = 4 * 1024;

type AuthorizeRow = (
    String,
    Option<String>,
    Option<String>,
    String,
    Vec<u8>,
    Vec<u8>,
);

/// `POST /v1/pairing/sessions/{pairing_id}/authorize` body.
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AuthorizeSession {
    cert: Value,
    envelope: String,
    snapshot_seq: i64,
}

/// Registers the target device and completes the source's side of pairing.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing, expired, or
/// owned by another space, [`AppError::forbidden`] when the caller is not the
/// session's source or the certificate is not an admin cert issued by it,
/// [`AppError::conflict`] when the session is not `probes_ready`,
/// [`AppError::bad_request`] when the certificate, envelope, or snapshot
/// sequence is invalid, [`AppError::payload_too_large`] for an envelope over
/// 4 KiB, and [`AppError::internal`] on database failure.
pub async fn authorize(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(pairing_id): Path<String>,
    payload: Result<Json<AuthorizeSession>, JsonRejection>,
) -> Result<Json<Value>, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let Json(body) = payload?;
    let cert = DeviceCert::from_json(&body.cert).map_err(|_| AppError::bad_request())?;
    let envelope = STANDARD
        .decode(&body.envelope)
        .map_err(|_| AppError::bad_request())?;
    if envelope.len() > MAX_ENVELOPE_BYTES {
        return Err(AppError::payload_too_large());
    }

    // Verify the chain before opening the write transaction: it needs its own
    // pooled connection, so holding a transaction here would use two.
    let row: Option<AuthorizeRow> = sqlx::query_as(
        "SELECT state, space_id, source_device_id, target_device_id, \
         target_sign_pub, target_wrap_pub \
         FROM pairing_sessions WHERE pairing_id = $1 AND expires_at > now()",
    )
    .bind(pairing_id)
    .fetch_optional(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;
    let row = row.ok_or_else(AppError::not_found)?;
    let space_id = validate_row(&row, &auth, &cert)?;

    let space: Option<(Vec<u8>, i64)> =
        sqlx::query_as("SELECT owner_sign_pub, head_seq FROM spaces WHERE space_id = $1")
            .bind(space_id)
            .fetch_optional(&state.pool)
            .await
            .map_err(|_| AppError::internal())?;
    let (owner_sign_pub, head_seq) = space.ok_or_else(AppError::not_found)?;
    check_snapshot(head_seq, body.snapshot_seq)?;

    verify_cert_chain(&state.pool, space_id, &owner_sign_pub, &cert)
        .await
        .map_err(|err| match err {
            CertError::Database(_) => AppError::internal(),
            _ => AppError::bad_request(),
        })?;

    // Re-check under the lock so a concurrent authorize or cancel cannot race us.
    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let locked: Option<AuthorizeRow> = sqlx::query_as(
        "SELECT state, space_id, source_device_id, target_device_id, \
         target_sign_pub, target_wrap_pub \
         FROM pairing_sessions WHERE pairing_id = $1 AND expires_at > now() FOR UPDATE",
    )
    .bind(pairing_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    let locked = locked.ok_or_else(AppError::not_found)?;
    let space_id = validate_row(&locked, &auth, &cert)?;

    let head_seq: Option<i64> =
        sqlx::query_scalar("SELECT head_seq FROM spaces WHERE space_id = $1")
            .bind(space_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;
    let head_seq = head_seq.ok_or_else(AppError::not_found)?;
    check_snapshot(head_seq, body.snapshot_seq)?;

    register_device_tx(
        &mut tx,
        space_id,
        &cert,
        &envelope,
        body.snapshot_seq,
        Some(pairing_id),
    )
    .await?;

    let expires_at = Utc::now() + session_ttl(&state)?;
    sqlx::query(
        "UPDATE pairing_sessions SET state = 'authorized', target_cert = $2, \
         snapshot_seq = $3, expires_at = $4 WHERE pairing_id = $1",
    )
    .bind(pairing_id)
    .bind(&body.cert)
    .bind(body.snapshot_seq)
    .bind(expires_at)
    .execute(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    tx.commit().await.map_err(|_| AppError::internal())?;

    Ok(Json(json!({ "deviceId": cert.device_id })))
}

/// Checks a session row against the caller and certificate, returning the
/// session's space id.
fn validate_row<'a>(
    row: &'a AuthorizeRow,
    auth: &AuthDevice,
    cert: &DeviceCert,
) -> Result<&'a str, AppError> {
    let (state_name, space_id, source_device_id, target_device_id, sign_pub, wrap_pub) = row;
    if state_name != "probes_ready" {
        return Err(AppError::conflict());
    }
    let space_id = space_id.as_deref().ok_or_else(AppError::not_found)?;
    if source_device_id.as_deref() != Some(auth.device_id.as_str())
        || space_id != auth.space_id.as_str()
    {
        return Err(AppError::forbidden());
    }
    if cert.space_id.as_str() != space_id
        || cert.device_id.as_str() != target_device_id.as_str()
        || cert.sign_pub.as_slice() != sign_pub.as_slice()
        || cert.wrap_pub.as_slice() != wrap_pub.as_slice()
    {
        return Err(AppError::bad_request());
    }
    if cert.issuer_device_id.as_deref() != Some(auth.device_id.as_str()) || !cert.admin {
        return Err(AppError::forbidden());
    }
    Ok(space_id)
}

fn check_snapshot(head_seq: i64, snapshot_seq: i64) -> Result<(), AppError> {
    if (0..=head_seq).contains(&snapshot_seq) {
        Ok(())
    } else {
        Err(AppError::bad_request())
    }
}
