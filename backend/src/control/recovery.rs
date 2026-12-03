//! Space recovery bundle storage.

use axum::Extension;
use axum::Json;
use axum::extract::rejection::JsonRejection;
use axum::extract::{Path, State};
use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use serde::Deserialize;
use serde_json::{Value, json};

use crate::auth::{AuthDevice, require_admin};
use crate::error::AppError;
use crate::state::AppState;

use super::require_space;

/// Largest ciphertext accepted for a recovery bundle.
const MAX_CIPHERTEXT_BYTES: usize = 64 * 1024;

/// `PUT /v1/spaces/{spaceId}/recovery-bundle` body.
#[derive(Debug, Deserialize)]
pub struct RecoveryBundle {
    ciphertext: String,
    version: i32,
}

/// Stores the space recovery bundle, replacing any existing one.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the device is not an admin of the path
/// space, [`AppError::bad_request`] when the ciphertext is not base64,
/// [`AppError::payload_too_large`] when it exceeds 64 KiB, and
/// [`AppError::internal`] on database failure.
pub async fn put_bundle(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(space_id): Path<String>,
    payload: Result<Json<RecoveryBundle>, JsonRejection>,
) -> Result<Json<Value>, AppError> {
    require_space(&auth, &space_id)?;
    require_admin(&state.pool, &state, &auth).await?;
    let Json(body) = payload?;

    let ciphertext = STANDARD
        .decode(&body.ciphertext)
        .map_err(|_| AppError::bad_request())?;
    if ciphertext.len() > MAX_CIPHERTEXT_BYTES {
        return Err(AppError::payload_too_large());
    }

    sqlx::query(
        "INSERT INTO recovery_bundles (space_id, ciphertext, version, updated_at) \
         VALUES ($1, $2, $3, now()) \
         ON CONFLICT (space_id) DO UPDATE SET \
         ciphertext = EXCLUDED.ciphertext, version = EXCLUDED.version, \
         updated_at = EXCLUDED.updated_at",
    )
    .bind(&space_id)
    .bind(&ciphertext)
    .bind(body.version)
    .execute(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;

    Ok(Json(json!({
        "ciphertext": STANDARD.encode(ciphertext),
        "version": body.version,
    })))
}

/// Returns the space recovery bundle.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the device is not an admin of the path
/// space, [`AppError::not_found`] when no bundle is stored, and
/// [`AppError::internal`] on database failure.
pub async fn get_bundle(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(space_id): Path<String>,
) -> Result<Json<Value>, AppError> {
    require_space(&auth, &space_id)?;
    require_admin(&state.pool, &state, &auth).await?;

    let row: Option<(Vec<u8>, i32)> =
        sqlx::query_as("SELECT ciphertext, version FROM recovery_bundles WHERE space_id = $1")
            .bind(&space_id)
            .fetch_optional(&state.pool)
            .await
            .map_err(|_| AppError::internal())?;
    let (ciphertext, version) = row.ok_or_else(AppError::not_found)?;

    Ok(Json(json!({
        "ciphertext": STANDARD.encode(ciphertext),
        "version": version,
    })))
}
