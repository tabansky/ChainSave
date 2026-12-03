//! Pairing session routes.

pub mod authorize;
pub mod sessions;
pub mod snapshot;

use axum::Router;
use axum::extract::DefaultBodyLimit;
use axum::middleware;
use axum::routing::{delete, get, post, put};

use crate::auth::require_auth;
use crate::state::AppState;

/// Largest body accepted by pairing routes.
const MAX_BODY_BYTES: usize = 64 * 1024;

/// Routes authenticated by the pairing id alone (the target's bearer).
pub fn public_router() -> Router<AppState> {
    Router::new()
        .route("/v1/pairing/sessions", post(sessions::create))
        .route("/v1/pairing/sessions/{pairing_id}", get(sessions::poll))
        .route(
            "/v1/pairing/sessions/{pairing_id}/probe/target",
            put(sessions::target_probe),
        )
        .route(
            "/v1/pairing/sessions/{pairing_id}/target",
            delete(sessions::cancel_target),
        )
        .layer(DefaultBodyLimit::max(MAX_BODY_BYTES))
}

/// Routes that require a signed request from a device.
pub fn authenticated_router(state: AppState) -> Router<AppState> {
    Router::new()
        .route("/v1/pairing/sessions/join", post(sessions::join))
        .route(
            "/v1/pairing/sessions/{pairing_id}",
            delete(sessions::cancel_source),
        )
        .route(
            "/v1/pairing/sessions/{pairing_id}/probe/source",
            put(sessions::source_probe),
        )
        .route(
            "/v1/pairing/sessions/{pairing_id}/status",
            get(sessions::status),
        )
        .route(
            "/v1/pairing/sessions/{pairing_id}/authorize",
            post(authorize::authorize),
        )
        .route_layer(middleware::from_fn_with_state(state, require_auth))
        .layer(DefaultBodyLimit::max(MAX_BODY_BYTES))
}

/// Routes that stage a snapshot between the source and the target.
pub fn snapshot_router(state: AppState) -> Router<AppState> {
    let body_limit = state.config.snapshot_chunk_bytes.saturating_add(4096);
    Router::new()
        .route(
            "/v1/pairing/sessions/{pairing_id}/snapshot/chunks/{index}",
            put(snapshot::upload_chunk).get(snapshot::download_chunk),
        )
        .route(
            "/v1/pairing/sessions/{pairing_id}/snapshot/finalize",
            post(snapshot::finalize),
        )
        .route(
            "/v1/pairing/sessions/{pairing_id}/snapshot",
            get(snapshot::manifest),
        )
        .route(
            "/v1/pairing/sessions/{pairing_id}/snapshot/complete",
            post(snapshot::complete),
        )
        .layer(DefaultBodyLimit::max(body_limit))
        .route_layer(middleware::from_fn_with_state(state, require_auth))
}
