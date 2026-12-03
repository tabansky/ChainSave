//! `X-PSM-*` request authentication and nonce replay protection.

use axum::body::{Body, to_bytes};
use axum::extract::{Request, State};
use axum::http::{HeaderMap, Uri, header};
use axum::middleware::Next;
use axum::response::Response;
use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use chrono::{DateTime, TimeDelta, Utc};
use ed25519_dalek::{Signature, VerifyingKey};
use sha2::{Digest, Sha256};
use sqlx::PgPool;

use crate::certs::{CertError, DeviceCert, verify_cert_chain};
use crate::error::AppError;
use crate::state::AppState;

/// Largest request body the authentication middleware will buffer.
const MAX_BODY_BYTES: usize = 32 * 1024 * 1024;

type DeviceRow = (String, Vec<u8>, serde_json::Value, Option<DateTime<Utc>>);

/// Device identity proven by a valid request signature.
#[derive(Debug, Clone)]
pub struct AuthDevice {
    /// Space the device belongs to.
    pub space_id: String,
    /// Authenticated device.
    pub device_id: String,
    /// Ed25519 signing public key stored for the device.
    pub sign_pub: Vec<u8>,
    /// Stored device certificate.
    pub cert_json: serde_json::Value,
}

/// Verifies the `X-PSM-*` headers against the body and records the nonce.
///
/// The signed message is
/// `METHOD\nPATH_AND_QUERY\nSHA256_HEX(body)\nTIMESTAMP\nNONCE`.
///
/// # Errors
///
/// Returns [`AppError::unauthorized`] for missing or malformed headers, an
/// unknown or revoked device, a timestamp outside the configured skew, an
/// invalid signature, or a replayed nonce. Returns [`AppError::internal`] when
/// the device lookup or nonce insert fails.
pub async fn verify_request(
    pool: &PgPool,
    config: &crate::config::Config,
    method: &str,
    uri: &Uri,
    body: &[u8],
    headers: &HeaderMap,
) -> Result<AuthDevice, AppError> {
    let device_id = header(headers, "x-psm-device")?;
    let timestamp: i64 = header(headers, "x-psm-timestamp")?
        .parse()
        .map_err(|_| AppError::unauthorized())?;
    let nonce = header(headers, "x-psm-nonce")?;
    let signature = STANDARD
        .decode(header(headers, "x-psm-signature")?)
        .map_err(|_| AppError::unauthorized())?;
    let signature = Signature::from_slice(&signature).map_err(|_| AppError::unauthorized())?;

    let row: Option<DeviceRow> = sqlx::query_as(
        "SELECT space_id, sign_pub, cert, revoked_at FROM devices WHERE device_id = $1",
    )
    .bind(device_id)
    .fetch_optional(pool)
    .await
    .map_err(|_| AppError::internal())?;
    let (space_id, sign_pub, cert_json, revoked_at) = row.ok_or_else(AppError::unauthorized)?;
    if revoked_at.is_some() {
        return Err(AppError::unauthorized());
    }

    let now = Utc::now();
    let skew_ms = config
        .request_skew_seconds
        .unsigned_abs()
        .saturating_mul(1000);
    if now.timestamp_millis().abs_diff(timestamp) > skew_ms {
        return Err(AppError::unauthorized());
    }

    let key_bytes: [u8; 32] = sign_pub
        .as_slice()
        .try_into()
        .map_err(|_| AppError::unauthorized())?;
    let key = VerifyingKey::from_bytes(&key_bytes).map_err(|_| AppError::unauthorized())?;
    let path_and_query = uri.path_and_query().map_or("/", |pq| pq.as_str());
    let hash = hex::encode(Sha256::digest(body));
    let message = format!("{method}\n{path_and_query}\n{hash}\n{timestamp}\n{nonce}");
    key.verify_strict(message.as_bytes(), &signature)
        .map_err(|_| AppError::unauthorized())?;

    let ttl = TimeDelta::try_seconds(config.nonce_ttl_seconds).ok_or_else(AppError::internal)?;
    let inserted = sqlx::query(
        "INSERT INTO request_nonces (device_id, nonce, expires_at) VALUES ($1, $2, $3) \
         ON CONFLICT (device_id, nonce) DO NOTHING",
    )
    .bind(device_id)
    .bind(nonce)
    .bind(now + ttl)
    .execute(pool)
    .await
    .map_err(|_| AppError::internal())?;
    if inserted.rows_affected() == 0 {
        return Err(AppError::unauthorized());
    }

    Ok(AuthDevice {
        space_id,
        device_id: device_id.to_owned(),
        sign_pub,
        cert_json,
    })
}

/// Middleware that authenticates a request and exposes [`AuthDevice`].
///
/// # Errors
///
/// Returns what [`verify_request`] returns. Returns
/// [`AppError::payload_too_large`] when `Content-Length` exceeds the 32 MiB cap,
/// and [`AppError::bad_request`] when the body cannot be read.
pub async fn require_auth(
    State(state): State<AppState>,
    request: Request,
    next: Next,
) -> Result<Response, AppError> {
    let (mut parts, body) = request.into_parts();
    // shortcut: chunked bodies without Content-Length still fall through to
    // `to_bytes`; downcasting LengthLimitError needs http-body-util as a normal
    // dependency, which this task forbids.
    if parts
        .headers
        .get(header::CONTENT_LENGTH)
        .and_then(|value| value.to_str().ok())
        .and_then(|value| value.parse::<usize>().ok())
        .is_some_and(|length| length > MAX_BODY_BYTES)
    {
        return Err(AppError::payload_too_large());
    }
    let body = to_bytes(body, MAX_BODY_BYTES)
        .await
        .map_err(|_| AppError::bad_request())?;
    let device = verify_request(
        &state.pool,
        &state.config,
        parts.method.as_str(),
        &parts.uri,
        &body,
        &parts.headers,
    )
    .await?;
    parts.extensions.insert(device);
    Ok(next.run(Request::from_parts(parts, Body::from(body))).await)
}

/// Requires the authenticated device to hold a valid admin certificate.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the stored certificate is malformed,
/// belongs to another device, is not an admin, or fails chain verification.
/// Returns [`AppError::unauthorized`] when the space row is missing and
/// [`AppError::internal`] when a database operation fails.
pub async fn require_admin(
    pool: &PgPool,
    _state: &AppState,
    device: &AuthDevice,
) -> Result<(), AppError> {
    let cert = DeviceCert::from_json(&device.cert_json).map_err(|_| AppError::forbidden())?;
    if !cert.admin || cert.device_id != device.device_id {
        return Err(AppError::forbidden());
    }

    let owner: Option<Vec<u8>> =
        sqlx::query_scalar("SELECT owner_sign_pub FROM spaces WHERE space_id = $1")
            .bind(&device.space_id)
            .fetch_optional(pool)
            .await
            .map_err(|_| AppError::internal())?;
    let owner = owner.ok_or_else(AppError::unauthorized)?;

    verify_cert_chain(pool, &device.space_id, &owner, &cert)
        .await
        .map_err(|err| match err {
            CertError::Database(_) => AppError::internal(),
            _ => AppError::forbidden(),
        })
}

fn header<'a>(headers: &'a HeaderMap, name: &'static str) -> Result<&'a str, AppError> {
    headers
        .get(name)
        .and_then(|value| value.to_str().ok())
        .filter(|value| !value.is_empty())
        .ok_or_else(AppError::unauthorized)
}
