//! Pairing session creation, joining, probes, polling, and cancellation.

use axum::Extension;
use axum::Json;
use axum::extract::rejection::JsonRejection;
use axum::extract::{ConnectInfo, Path, State};
use axum::http::StatusCode;
use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use chrono::{DateTime, TimeDelta, Utc};
use serde::Deserialize;
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use sqlx::{Postgres, Transaction};
use std::net::SocketAddr;
use uuid::Uuid;

use crate::auth::{AuthDevice, require_admin};
use crate::error::AppError;
use crate::state::AppState;

/// Crockford base32 alphabet used for pairing codes.
const CODE_ALPHABET: &[u8; 32] = b"0123456789ABCDEFGHJKMNPQRSTVWXYZ";
/// Largest decoded probe accepted.
const MAX_PROBE_BYTES: usize = 512;
const CREATE_LIMIT_KEY: &str = "pairing-create";
const JOIN_FAILED_LIMIT_KEY: &str = "pairing-join-failed";

type JoinRow = (
    Uuid,
    String,
    Vec<u8>,
    Vec<u8>,
    Vec<u8>,
    Option<String>,
    Option<String>,
);
type PollRow = (
    String,
    Option<String>,
    Option<String>,
    Option<Vec<u8>>,
    Option<Vec<u8>>,
    String,
    Option<Value>,
    Option<i64>,
    DateTime<Utc>,
);
type StatusRow = (
    String,
    Option<String>,
    Option<String>,
    String,
    Vec<u8>,
    Vec<u8>,
    Vec<u8>,
    Option<String>,
    Option<String>,
    Option<Vec<u8>>,
    DateTime<Utc>,
);
type CancelSourceRow = (Option<String>, Option<String>, String, Option<String>);
type CancelTargetRow = (Option<String>, String, Option<String>);

/// `POST /v1/pairing/sessions` body.
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CreateSession {
    device_id: String,
    device_sign_pub: String,
    device_wrap_pub: String,
    ephemeral_pub: String,
    device_name: Option<String>,
    platform: Option<String>,
}

/// `POST /v1/pairing/sessions/join` body.
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct JoinSession {
    code: String,
    ephemeral_pub: String,
}

/// `PUT .../probe/{source|target}` body.
#[derive(Debug, Deserialize)]
pub struct ProbeBody {
    probe: String,
}

/// Creates a pairing session and returns its one-time code.
///
/// # Errors
///
/// Returns [`AppError::too_many_requests`] when the per-client create limit is
/// reached, [`AppError::bad_request`] when the body, device id, or a public key
/// is malformed, and [`AppError::internal`] on database failure.
pub async fn create(
    State(state): State<AppState>,
    connect_info: Option<Extension<ConnectInfo<SocketAddr>>>,
    payload: Result<Json<CreateSession>, JsonRejection>,
) -> Result<(StatusCode, Json<Value>), AppError> {
    // `Option<ConnectInfo<_>>` has no extractor in axum 0.8, so read the
    // service-provided extension indirectly; oneshot tests fall back to a
    // single global key.
    let key = match connect_info {
        Some(Extension(ConnectInfo(addr))) => format!("{CREATE_LIMIT_KEY}:{}", addr.ip()),
        None => CREATE_LIMIT_KEY.to_owned(),
    };
    state.rate_limiter.check(&key)?;

    let Json(body) = payload?;
    let device_id = Uuid::parse_str(body.device_id.trim()).map_err(|_| AppError::bad_request())?;
    let sign_pub = decode_pub(&body.device_sign_pub)?;
    let wrap_pub = decode_pub(&body.device_wrap_pub)?;
    let ephemeral_pub = decode_pub(&body.ephemeral_pub)?;

    let pairing_id = Uuid::new_v4();
    let expires_at = Utc::now() + code_ttl(&state)?;

    // A code collision is far more likely than a pairing-id collision, so
    // regenerate it instead of failing the request.
    let mut attempt = 0;
    let code = loop {
        let candidate = generate_code();
        let result = sqlx::query(
            "INSERT INTO pairing_sessions \
             (pairing_id, code_hash, state, target_device_id, target_sign_pub, \
              target_wrap_pub, target_ephemeral_pub, target_name, target_platform, expires_at) \
             VALUES ($1, $2, 'created', $3, $4, $5, $6, $7, $8, $9)",
        )
        .bind(pairing_id)
        .bind(hash_code(&candidate))
        .bind(device_id.to_string())
        .bind(&sign_pub)
        .bind(&wrap_pub)
        .bind(&ephemeral_pub)
        .bind(&body.device_name)
        .bind(&body.platform)
        .bind(expires_at)
        .execute(&state.pool)
        .await;
        match result {
            Ok(_) => break candidate,
            Err(sqlx::Error::Database(db)) if db.is_unique_violation() && attempt < 5 => {
                attempt += 1;
            }
            Err(_) => return Err(AppError::internal()),
        }
    };

    Ok((
        StatusCode::CREATED,
        Json(json!({
            "pairingId": pairing_id.to_string(),
            "code": display_code(&code),
            "expiresAt": expires_at.timestamp_millis(),
        })),
    ))
}

/// Joins a session by one-time code, binding the source device.
///
/// # Errors
///
/// Returns [`AppError::too_many_requests`] when failed joins exceed the limit,
/// [`AppError::forbidden`] when the caller is not an admin,
/// [`AppError::not_found`] when the code is unknown, used, or expired, and
/// [`AppError::internal`] on database failure.
pub async fn join(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    payload: Result<Json<JoinSession>, JsonRejection>,
) -> Result<Json<Value>, AppError> {
    let window = rate_window(&state);
    if state.rate_limiter.is_limited(
        JOIN_FAILED_LIMIT_KEY,
        state.config.pairing_join_failed_limit,
        window,
    ) {
        return Err(AppError::too_many_requests());
    }
    require_admin(&state.pool, &state, &auth).await?;

    let Json(body) = payload?;
    let ephemeral_pub = decode_pub(&body.ephemeral_pub)?;
    let code_hash = hash_code(&normalize_code(&body.code));
    let expires_at = Utc::now() + session_ttl(&state)?;

    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let row: Option<JoinRow> = sqlx::query_as(
        "SELECT pairing_id, target_device_id, target_sign_pub, target_wrap_pub, \
         target_ephemeral_pub, target_name, target_platform \
         FROM pairing_sessions \
         WHERE code_hash = $1 AND state = 'created' AND expires_at > now() \
         FOR UPDATE",
    )
    .bind(&code_hash)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;

    let Some((pairing_id, device_id, sign_pub, wrap_pub, target_ephemeral_pub, name, platform)) =
        row
    else {
        tx.rollback().await.map_err(|_| AppError::internal())?;
        state.rate_limiter.record(
            JOIN_FAILED_LIMIT_KEY,
            state.config.pairing_join_failed_limit,
            window,
        );
        return Err(AppError::not_found());
    };

    sqlx::query(
        "UPDATE pairing_sessions SET state = 'joined', code_hash = NULL, space_id = $2, \
         source_device_id = $3, source_ephemeral_pub = $4, expires_at = $5 \
         WHERE pairing_id = $1",
    )
    .bind(pairing_id)
    .bind(&auth.space_id)
    .bind(&auth.device_id)
    .bind(&ephemeral_pub)
    .bind(expires_at)
    .execute(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    tx.commit().await.map_err(|_| AppError::internal())?;

    Ok(Json(json!({
        "pairingId": pairing_id.to_string(),
        "spaceId": auth.space_id,
        "state": "joined",
        "target": {
            "deviceId": device_id,
            "deviceSignPub": hex::encode(sign_pub),
            "deviceWrapPub": hex::encode(wrap_pub),
            "ephemeralPub": hex::encode(target_ephemeral_pub),
            "deviceName": name,
            "platform": platform,
        },
        "expiresAt": expires_at.timestamp_millis(),
    })))
}

/// Stores the source probe.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing or expired,
/// [`AppError::forbidden`] when the caller is not the session's source,
/// [`AppError::conflict`] when the session is not `joined`,
/// [`AppError::payload_too_large`] for a probe over 512 bytes, and
/// [`AppError::bad_request`] for a malformed probe.
pub async fn source_probe(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(pairing_id): Path<String>,
    payload: Result<Json<ProbeBody>, JsonRejection>,
) -> Result<StatusCode, AppError> {
    put_probe(&state, &pairing_id, true, Some(&auth), payload).await
}

/// Stores the target probe, authenticated by the pairing id only.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing or expired,
/// [`AppError::conflict`] when the session is not `joined`,
/// [`AppError::payload_too_large`] for a probe over 512 bytes, and
/// [`AppError::bad_request`] for a malformed probe.
pub async fn target_probe(
    State(state): State<AppState>,
    Path(pairing_id): Path<String>,
    payload: Result<Json<ProbeBody>, JsonRejection>,
) -> Result<StatusCode, AppError> {
    put_probe(&state, &pairing_id, false, None, payload).await
}

/// Returns the target's view of a session.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing or expired and
/// [`AppError::internal`] on database failure.
pub async fn poll(
    State(state): State<AppState>,
    Path(pairing_id): Path<String>,
) -> Result<Json<Value>, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let row: Option<PollRow> = sqlx::query_as(
        "SELECT state, space_id, source_device_id, source_ephemeral_pub, source_probe, \
         target_device_id, target_cert, snapshot_seq, expires_at \
         FROM pairing_sessions WHERE pairing_id = $1 AND expires_at > now()",
    )
    .bind(pairing_id)
    .fetch_optional(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;
    let (
        state_name,
        space_id,
        source_device_id,
        source_ephemeral_pub,
        source_probe,
        target_device_id,
        target_cert,
        snapshot_seq,
        expires_at,
    ) = row.ok_or_else(AppError::not_found)?;

    Ok(Json(json!({
        "state": state_name,
        "spaceId": space_id,
        "sourceDeviceId": source_device_id,
        "sourceEphemeralPub": source_ephemeral_pub.map(hex::encode),
        "sourceProbe": source_probe.map(|bytes| STANDARD.encode(bytes)),
        "targetDeviceId": target_device_id,
        "cert": target_cert,
        "snapshotSeq": snapshot_seq,
        "expiresAt": expires_at.timestamp_millis(),
    })))
}

/// Returns the source's view of a session.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing or expired,
/// [`AppError::forbidden`] when the caller is not the session's source or
/// space, and [`AppError::internal`] on database failure.
pub async fn status(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(pairing_id): Path<String>,
) -> Result<Json<Value>, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let row: Option<StatusRow> = sqlx::query_as(
        "SELECT state, space_id, source_device_id, target_device_id, target_sign_pub, \
         target_wrap_pub, target_ephemeral_pub, target_name, target_platform, target_probe, \
         expires_at \
         FROM pairing_sessions WHERE pairing_id = $1 AND expires_at > now()",
    )
    .bind(pairing_id)
    .fetch_optional(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;
    let (
        state_name,
        space_id,
        source_device_id,
        device_id,
        sign_pub,
        wrap_pub,
        ephemeral_pub,
        name,
        platform,
        target_probe,
        expires_at,
    ) = row.ok_or_else(AppError::not_found)?;
    if source_device_id.as_deref() != Some(auth.device_id.as_str())
        || space_id.as_deref() != Some(auth.space_id.as_str())
    {
        return Err(AppError::forbidden());
    }

    Ok(Json(json!({
        "state": state_name,
        "target": {
            "deviceId": device_id,
            "deviceSignPub": hex::encode(sign_pub),
            "deviceWrapPub": hex::encode(wrap_pub),
            "ephemeralPub": hex::encode(ephemeral_pub),
            "deviceName": name,
            "platform": platform,
            "targetProbe": target_probe.map(|bytes| STANDARD.encode(bytes)),
        },
        "expiresAt": expires_at.timestamp_millis(),
    })))
}

/// Cancels a session on behalf of its source device.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing,
/// [`AppError::forbidden`] when the caller is not the session's source or
/// space, and [`AppError::internal`] on database failure.
pub async fn cancel_source(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(pairing_id): Path<String>,
) -> Result<StatusCode, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let row: Option<CancelSourceRow> = sqlx::query_as(
        "SELECT space_id, source_device_id, state, target_device_id \
         FROM pairing_sessions WHERE pairing_id = $1 FOR UPDATE",
    )
    .bind(pairing_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    let (space_id, source_device_id, state_name, target_device_id) =
        row.ok_or_else(AppError::not_found)?;
    if source_device_id.as_deref() != Some(auth.device_id.as_str())
        || space_id.as_deref() != Some(auth.space_id.as_str())
    {
        return Err(AppError::forbidden());
    }

    delete_session(
        &mut tx,
        pairing_id,
        space_id.as_deref(),
        target_device_id.as_deref(),
        &state_name,
    )
    .await?;
    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(StatusCode::NO_CONTENT)
}

/// Cancels a session using the target's pairing-id bearer.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the session is missing and
/// [`AppError::internal`] on database failure.
pub async fn cancel_target(
    State(state): State<AppState>,
    Path(pairing_id): Path<String>,
) -> Result<StatusCode, AppError> {
    let pairing_id = parse_id(&pairing_id)?;
    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let row: Option<CancelTargetRow> = sqlx::query_as(
        "SELECT space_id, state, target_device_id \
         FROM pairing_sessions WHERE pairing_id = $1 FOR UPDATE",
    )
    .bind(pairing_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    let (space_id, state_name, target_device_id) = row.ok_or_else(AppError::not_found)?;

    delete_session(
        &mut tx,
        pairing_id,
        space_id.as_deref(),
        target_device_id.as_deref(),
        &state_name,
    )
    .await?;
    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(StatusCode::NO_CONTENT)
}

async fn put_probe(
    state: &AppState,
    pairing_id: &str,
    source: bool,
    auth: Option<&AuthDevice>,
    payload: Result<Json<ProbeBody>, JsonRejection>,
) -> Result<StatusCode, AppError> {
    let pairing_id = parse_id(pairing_id)?;
    let Json(body) = payload?;
    let probe = STANDARD
        .decode(&body.probe)
        .map_err(|_| AppError::bad_request())?;
    if probe.is_empty() {
        return Err(AppError::bad_request());
    }
    if probe.len() > MAX_PROBE_BYTES {
        return Err(AppError::payload_too_large());
    }

    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let row: Option<(String, Option<String>, Option<String>)> = sqlx::query_as(
        "SELECT state, space_id, source_device_id FROM pairing_sessions \
         WHERE pairing_id = $1 AND expires_at > now() FOR UPDATE",
    )
    .bind(pairing_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;
    let (state_name, space_id, source_device_id) = row.ok_or_else(AppError::not_found)?;
    if state_name != "joined" {
        return Err(AppError::conflict());
    }
    if source {
        let auth = auth.ok_or_else(AppError::unauthorized)?;
        if source_device_id.as_deref() != Some(auth.device_id.as_str())
            || space_id.as_deref() != Some(auth.space_id.as_str())
        {
            return Err(AppError::forbidden());
        }
        sqlx::query(
            "UPDATE pairing_sessions SET source_probe = $2, \
             state = CASE WHEN target_probe IS NOT NULL THEN 'probes_ready' ELSE state END \
             WHERE pairing_id = $1",
        )
        .bind(pairing_id)
        .bind(&probe)
        .execute(&mut *tx)
        .await
        .map_err(|_| AppError::internal())?;
    } else {
        sqlx::query(
            "UPDATE pairing_sessions SET target_probe = $2, \
             state = CASE WHEN source_probe IS NOT NULL THEN 'probes_ready' ELSE state END \
             WHERE pairing_id = $1",
        )
        .bind(pairing_id)
        .bind(&probe)
        .execute(&mut *tx)
        .await
        .map_err(|_| AppError::internal())?;
    }
    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(StatusCode::OK)
}

async fn delete_session(
    tx: &mut Transaction<'_, Postgres>,
    pairing_id: Uuid,
    space_id: Option<&str>,
    target_device_id: Option<&str>,
    state_name: &str,
) -> Result<(), AppError> {
    // A completed session keeps its metadata (and device) until the TTL sweep.
    if state_name == "complete" {
        return Ok(());
    }
    if let (Some(space_id), Some(device_id)) = (space_id, target_device_id) {
        // Only remove a device this session registered; a newer session may
        // have re-registered the same device id.
        let removed = sqlx::query(
            "DELETE FROM devices \
             WHERE space_id = $1 AND device_id = $2 AND provisional_session_id = $3",
        )
        .bind(space_id)
        .bind(device_id)
        .bind(pairing_id)
        .execute(&mut **tx)
        .await
        .map_err(|_| AppError::internal())?
        .rows_affected();
        if removed == 1 {
            sqlx::query("DELETE FROM key_envelopes WHERE space_id = $1 AND device_id = $2")
                .bind(space_id)
                .bind(device_id)
                .execute(&mut **tx)
                .await
                .map_err(|_| AppError::internal())?;
            sqlx::query("DELETE FROM device_cursors WHERE space_id = $1 AND device_id = $2")
                .bind(space_id)
                .bind(device_id)
                .execute(&mut **tx)
                .await
                .map_err(|_| AppError::internal())?;
        }
    }

    sqlx::query("DELETE FROM pairing_sessions WHERE pairing_id = $1")
        .bind(pairing_id)
        .execute(&mut **tx)
        .await
        .map_err(|_| AppError::internal())?;
    Ok(())
}

/// Uppercases a code and strips spaces and dashes.
pub fn normalize_code(input: &str) -> String {
    input
        .chars()
        .filter(|character| !character.is_whitespace() && *character != '-')
        .map(|character| character.to_ascii_uppercase())
        .collect()
}

/// Hashes a normalized pairing code with SHA-256.
pub fn hash_code(code: &str) -> Vec<u8> {
    Sha256::digest(code.as_bytes()).to_vec()
}

fn generate_code() -> String {
    let random = Uuid::new_v4();
    random
        .as_bytes()
        .iter()
        .take(10)
        .map(|byte| CODE_ALPHABET[usize::from(byte & 31)] as char)
        .collect()
}

fn display_code(code: &str) -> String {
    format!("{}-{}", &code[..5], &code[5..])
}

fn decode_pub(value: &str) -> Result<Vec<u8>, AppError> {
    let bytes = hex::decode(value).map_err(|_| AppError::bad_request())?;
    if bytes.len() != 32 {
        return Err(AppError::bad_request());
    }
    Ok(bytes)
}

pub(super) fn parse_id(value: &str) -> Result<Uuid, AppError> {
    Uuid::parse_str(value).map_err(|_| AppError::not_found())
}

fn code_ttl(state: &AppState) -> Result<TimeDelta, AppError> {
    TimeDelta::try_seconds(state.config.pairing_code_ttl_seconds).ok_or_else(AppError::internal)
}

pub(super) fn session_ttl(state: &AppState) -> Result<TimeDelta, AppError> {
    TimeDelta::try_seconds(state.config.pairing_session_ttl_seconds).ok_or_else(AppError::internal)
}

fn rate_window(state: &AppState) -> std::time::Duration {
    let seconds = u64::try_from(state.config.pairing_rate_window_seconds).unwrap_or(0);
    std::time::Duration::from_secs(seconds)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn generated_codes_are_independent_and_well_formed() {
        let codes: Vec<String> = (0..64).map(|_| generate_code()).collect();
        assert!(codes.iter().all(|code| code.len() == 10));
        assert!(
            codes
                .iter()
                .all(|code| code.bytes().all(|byte| CODE_ALPHABET.contains(&byte)))
        );
        assert!(
            codes.iter().collect::<std::collections::HashSet<_>>().len() > 1,
            "codes must come from randomness, not a fixed value"
        );
    }
}
