//! Backend service library: config, state, errors, and the Axum router.

pub mod auth;
pub mod canonical;
pub mod certs;
pub mod cleanup;
pub mod config;
pub mod control;
pub mod error;
pub mod pairing;
pub mod rate_limit;
pub mod relay;
pub mod state;

use axum::Router;
use axum::routing::get;
use tower_http::trace::TraceLayer;

use crate::state::AppState;

/// Wire schema version shared by change sets, snapshots, and spaces.
pub const SYNC_SCHEMA_VERSION: i64 = 1;

/// Builds the router. Request bodies are never logged.
pub fn app(state: AppState) -> Router {
    Router::new()
        .route("/healthz", get(healthz))
        .merge(control::public_router())
        .merge(control::authenticated_router(state.clone()))
        .merge(pairing::public_router())
        .merge(pairing::authenticated_router(state.clone()))
        .merge(pairing::snapshot_router(state.clone()))
        .merge(relay::router(state.clone()))
        .layer(TraceLayer::new_for_http())
        .with_state(state)
}

async fn healthz() -> &'static str {
    "ok"
}
