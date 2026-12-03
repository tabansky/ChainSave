//! Control-plane routes.

pub mod spaces;

use axum::Router;
use axum::extract::DefaultBodyLimit;
use axum::routing::{get, post};

use crate::state::AppState;

/// Routes that do not require request authentication.
pub fn public_router() -> Router<AppState> {
    Router::new()
        .route("/v1/spaces", post(spaces::create_space))
        .route("/v1/spaces/{space_id}", get(spaces::get_space))
        .layer(DefaultBodyLimit::max(64 * 1024))
}
