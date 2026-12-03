//! Control-plane routes.

pub mod devices;
pub mod envelopes;
pub mod recovery;
pub mod spaces;

use axum::Router;
use axum::extract::{DefaultBodyLimit, Request};
use axum::http::header::CONTENT_LENGTH;
use axum::middleware::{self, Next};
use axum::response::Response;
use axum::routing::{get, post, put};

use crate::auth::{AuthDevice, require_auth};
use crate::error::AppError;
use crate::state::AppState;

/// Largest request body accepted by the public control-plane routes.
const MAX_BODY_BYTES: usize = 64 * 1024;

/// Routes that do not require request authentication.
pub fn public_router() -> Router<AppState> {
    Router::new()
        .route("/v1/spaces", post(spaces::create_space))
        .route("/v1/spaces/{space_id}", get(spaces::get_space))
        .route_layer(middleware::from_fn(limit_body))
        .layer(DefaultBodyLimit::max(MAX_BODY_BYTES))
}

/// Routes that require an authenticated device.
pub fn authenticated_router(state: AppState) -> Router<AppState> {
    Router::new()
        .route(
            "/v1/spaces/{space_id}/devices",
            get(devices::list_devices).post(devices::register_device),
        )
        .route(
            "/v1/spaces/{space_id}/key-envelopes/{device_id}",
            get(envelopes::get_envelope),
        )
        .route(
            "/v1/spaces/{space_id}/recovery-bundle",
            put(recovery::put_bundle).get(recovery::get_bundle),
        )
        .route_layer(middleware::from_fn_with_state(state, require_auth))
        .route_layer(middleware::from_fn(limit_body))
        .layer(DefaultBodyLimit::max(MAX_BODY_BYTES))
}

/// Rejects a request whose authenticated device belongs to another space.
pub(crate) fn require_space(auth: &AuthDevice, space_id: &str) -> Result<(), AppError> {
    if auth.space_id == space_id {
        Ok(())
    } else {
        Err(AppError::forbidden())
    }
}

async fn limit_body(request: Request, next: Next) -> Result<Response, AppError> {
    // shortcut: chunked bodies without Content-Length skip this early check;
    // the router's DefaultBodyLimit bounds the extractor read instead.
    if request
        .headers()
        .get(CONTENT_LENGTH)
        .and_then(|value| value.to_str().ok())
        .and_then(|value| value.parse::<usize>().ok())
        .is_some_and(|length| length > MAX_BODY_BYTES)
    {
        return Err(AppError::payload_too_large());
    }
    Ok(next.run(request).await)
}
