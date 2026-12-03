//! Relay space head lookup.

use axum::Extension;
use axum::Json;
use axum::extract::{Path, State};
use serde_json::{Value, json};

use crate::auth::AuthDevice;
use crate::control::require_space;
use crate::error::AppError;
use crate::state::AppState;

/// Returns the space head, which survives change-row garbage collection.
///
/// # Errors
///
/// Returns [`AppError::forbidden`] when the path names another space,
/// [`AppError::not_found`] when the space is missing, and
/// [`AppError::internal`] on database failure.
pub async fn get_heads(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthDevice>,
    Path(space_id): Path<String>,
) -> Result<Json<Value>, AppError> {
    require_space(&auth, &space_id)?;

    let row: Option<(i64, Option<String>, i64, i32)> = sqlx::query_as(
        "SELECT head_seq, head_state_hash, head_epoch, head_schema_version \
         FROM spaces WHERE space_id = $1",
    )
    .bind(&space_id)
    .fetch_optional(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;
    let (seq, state_hash, epoch, schema_version) = row.ok_or_else(AppError::not_found)?;

    Ok(Json(json!({
        "seq": seq,
        "stateHash": if seq == 0 { None } else { state_hash },
        "epoch": epoch,
        "schemaVersion": schema_version,
    })))
}
