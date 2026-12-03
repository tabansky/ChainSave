//! Sealed per-device key envelopes.

use axum::Extension;
use axum::Json;
use axum::extract::{Path, State};
use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use serde_json::{Value, json};

use crate::auth::AuthDevice;
use crate::error::AppError;
use crate::state::AppState;

use super::require_space;

/// Returns the current-epoch envelope for the authenticated device.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the path names another space or device,
/// [`AppError::not_found`] when no envelope exists for the current epoch, and
/// [`AppError::internal`] on database failure.
pub async fn get_envelope(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path((space_id, device_id)): Path<(String, String)>,
) -> Result<Json<Value>, AppError> {
    require_space(&auth, &space_id)?;
    if auth.device_id != device_id {
        return Err(AppError::forbidden());
    }

    let row: Option<(i64, Vec<u8>)> = sqlx::query_as(
        "SELECT k.epoch, k.envelope FROM key_envelopes k \
         JOIN spaces s ON s.space_id = k.space_id AND s.epoch = k.epoch \
         WHERE k.space_id = $1 AND k.device_id = $2",
    )
    .bind(&space_id)
    .bind(&device_id)
    .fetch_optional(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;
    let (epoch, envelope) = row.ok_or_else(AppError::not_found)?;

    Ok(Json(json!({
        "epoch": epoch,
        "envelope": STANDARD.encode(envelope),
    })))
}
