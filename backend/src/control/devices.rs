//! Device registration and roster.

use axum::Extension;
use axum::Json;
use axum::extract::rejection::JsonRejection;
use axum::extract::{Path, State};
use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use serde::Deserialize;
use serde_json::{Value, json};
use sqlx::{Postgres, Transaction};
use uuid::Uuid;

use crate::auth::{AuthDevice, require_admin};
use crate::certs::{CertError, DeviceCert, cert_payload, verify_cert_chain};
use crate::error::AppError;
use crate::state::AppState;

use super::require_space;

/// Largest sealed key envelope accepted for a device.
const MAX_ENVELOPE_BYTES: usize = 4 * 1024;

/// `POST /v1/spaces/{spaceId}/devices` body.
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RegisterDevice {
    cert: Value,
    envelope: String,
    snapshot_seq: i64,
}

/// Registers a device, its key envelope, and its cursor.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the device is not an admin of the path
/// space or the certificate is not self-signed or issued by the caller,
/// [`AppError::bad_request`] when the certificate, envelope, or snapshot
/// sequence is malformed, [`AppError::payload_too_large`] when the envelope
/// exceeds 4 KiB, [`AppError::conflict`] when the device id is registered in
/// another space or with a different signing key, and [`AppError::internal`]
/// on database failure.
pub async fn register_device(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(space_id): Path<String>,
    payload: Result<Json<RegisterDevice>, JsonRejection>,
) -> Result<Json<Value>, AppError> {
    require_space(&auth, &space_id)?;
    require_admin(&state.pool, &state, &auth).await?;
    let Json(body) = payload?;

    let cert = DeviceCert::from_json(&body.cert).map_err(|_| AppError::bad_request())?;
    if cert.space_id != space_id || cert.device_id.is_empty() {
        return Err(AppError::bad_request());
    }
    match &cert.issuer_device_id {
        None if cert.device_id == auth.device_id => {}
        Some(issuer) if issuer == &auth.device_id => {}
        _ => return Err(AppError::forbidden()),
    }
    if body.snapshot_seq < 0 {
        return Err(AppError::bad_request());
    }
    let envelope = STANDARD
        .decode(&body.envelope)
        .map_err(|_| AppError::bad_request())?;
    if envelope.len() > MAX_ENVELOPE_BYTES {
        return Err(AppError::payload_too_large());
    }

    let owner: Option<Vec<u8>> =
        sqlx::query_scalar("SELECT owner_sign_pub FROM spaces WHERE space_id = $1")
            .bind(&space_id)
            .fetch_optional(&state.pool)
            .await
            .map_err(|_| AppError::internal())?;
    let owner = owner.ok_or_else(AppError::not_found)?;
    verify_cert_chain(&state.pool, &space_id, &owner, &cert)
        .await
        .map_err(|err| match err {
            CertError::Database(_) => AppError::internal(),
            _ => AppError::bad_request(),
        })?;

    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    register_device_tx(
        &mut tx,
        &space_id,
        &cert,
        &envelope,
        body.snapshot_seq,
        None,
    )
    .await?;
    tx.commit().await.map_err(|_| AppError::internal())?;

    Ok(Json(json!({ "deviceId": cert.device_id })))
}

/// Lists the non-revoked devices in a space.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the device is not an admin of the path
/// space and [`AppError::internal`] on database failure.
pub async fn list_devices(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(space_id): Path<String>,
) -> Result<Json<Value>, AppError> {
    require_space(&auth, &space_id)?;
    require_admin(&state.pool, &state, &auth).await?;

    let rows: Vec<(String, Value)> = sqlx::query_as(
        "SELECT device_id, cert FROM devices \
         WHERE space_id = $1 AND revoked_at IS NULL ORDER BY device_id",
    )
    .bind(&space_id)
    .fetch_all(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;

    let devices: Vec<Value> = rows
        .into_iter()
        .map(|(device_id, cert)| json!({ "deviceId": device_id, "cert": cert }))
        .collect();
    Ok(Json(json!({ "devices": devices })))
}

/// Writes the device row, epoch envelope, and cursor for a registration.
///
/// Shared by control-plane registration and pairing authorization.
/// `provisional_session_id` binds a pairing-registered device to its session so
/// cleanup cannot remove a device re-registered by a newer session.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the space is missing,
/// [`AppError::conflict`] when the device id belongs to another space or the
/// stored signing key differs from `cert`, and [`AppError::internal`] on
/// database failure.
pub async fn register_device_tx(
    tx: &mut Transaction<'_, Postgres>,
    space_id: &str,
    cert: &DeviceCert,
    envelope: &[u8],
    snapshot_seq: i64,
    provisional_session_id: Option<Uuid>,
) -> Result<(), AppError> {
    let epoch: Option<i64> = sqlx::query_scalar("SELECT epoch FROM spaces WHERE space_id = $1")
        .bind(space_id)
        .fetch_optional(&mut **tx)
        .await
        .map_err(|_| AppError::internal())?;
    let epoch = epoch.ok_or_else(AppError::not_found)?;

    let mut cert_json = cert_payload(cert);
    cert_json["signature"] = json!(STANDARD.encode(&cert.signature));

    let upserted = sqlx::query(
        "INSERT INTO devices \
         (space_id, device_id, sign_pub, wrap_pub, cert, provisional_session_id) \
         VALUES ($1, $2, $3, $4, $5, $6) \
         ON CONFLICT (space_id, device_id) DO UPDATE SET \
         wrap_pub = EXCLUDED.wrap_pub, cert = EXCLUDED.cert, \
         provisional_session_id = EXCLUDED.provisional_session_id \
         WHERE devices.sign_pub = EXCLUDED.sign_pub",
    )
    .bind(space_id)
    .bind(&cert.device_id)
    .bind(&cert.sign_pub)
    .bind(&cert.wrap_pub)
    .bind(&cert_json)
    .bind(provisional_session_id)
    .execute(&mut **tx)
    .await
    .map_err(|err| match err {
        sqlx::Error::Database(db) if db.is_unique_violation() => AppError::conflict(),
        _ => AppError::internal(),
    })?;
    if upserted.rows_affected() == 0 {
        return Err(AppError::conflict());
    }

    sqlx::query(
        "INSERT INTO key_envelopes (space_id, epoch, device_id, envelope) \
         VALUES ($1, $2, $3, $4) \
         ON CONFLICT (space_id, epoch, device_id) DO UPDATE SET envelope = EXCLUDED.envelope",
    )
    .bind(space_id)
    .bind(epoch)
    .bind(&cert.device_id)
    .bind(envelope)
    .execute(&mut **tx)
    .await
    .map_err(|_| AppError::internal())?;

    sqlx::query(
        "INSERT INTO device_cursors (space_id, device_id, last_pulled_seq, last_ack_seq) \
         VALUES ($1, $2, $3, $3) \
         ON CONFLICT (space_id, device_id) DO UPDATE SET \
         last_pulled_seq = GREATEST(device_cursors.last_pulled_seq, EXCLUDED.last_pulled_seq), \
         last_ack_seq = GREATEST(device_cursors.last_ack_seq, EXCLUDED.last_ack_seq)",
    )
    .bind(space_id)
    .bind(&cert.device_id)
    .bind(snapshot_seq)
    .execute(&mut **tx)
    .await
    .map_err(|_| AppError::internal())?;

    Ok(())
}
