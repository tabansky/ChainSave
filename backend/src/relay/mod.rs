//! Relay routes: change push/pull, heads, and ACK retention.

pub mod acks;
pub mod changes;
pub mod heads;

use axum::Router;
use axum::extract::{DefaultBodyLimit, Request, State};
use axum::http::header::CONTENT_LENGTH;
use axum::middleware::{self, Next};
use axum::response::Response;
use axum::routing::{get, post};

use crate::auth::require_auth;
use crate::error::AppError;
use crate::state::AppState;

/// Builds the authenticated relay router.
pub fn router(state: AppState) -> Router<AppState> {
    Router::new()
        .route(
            "/v1/relay/{space_id}/changes",
            get(changes::pull_changes).post(changes::push_change),
        )
        .route("/v1/relay/{space_id}/heads", get(heads::get_heads))
        .route("/v1/relay/{space_id}/acks", post(acks::ack))
        .route_layer(middleware::from_fn_with_state(state.clone(), require_auth))
        .route_layer(middleware::from_fn_with_state(
            state.clone(),
            limit_change_body,
        ))
        .layer(DefaultBodyLimit::max(state.config.change_max_bytes))
}

async fn limit_change_body(
    State(state): State<AppState>,
    request: Request,
    next: Next,
) -> Result<Response, AppError> {
    // shortcut: chunked bodies without Content-Length are caught by the
    // handler's own length check; the auth middleware's 32 MiB cap is a backstop.
    if request
        .headers()
        .get(CONTENT_LENGTH)
        .and_then(|value| value.to_str().ok())
        .and_then(|value| value.parse::<usize>().ok())
        .is_some_and(|length| length > state.config.change_max_bytes)
    {
        return Err(AppError::payload_too_large());
    }
    Ok(next.run(request).await)
}
