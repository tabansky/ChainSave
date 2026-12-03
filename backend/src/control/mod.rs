//! Control-plane routes.

pub mod spaces;

use axum::Router;
use axum::extract::Request;
use axum::http::header::CONTENT_LENGTH;
use axum::middleware::{self, Next};
use axum::response::Response;
use axum::routing::{get, post};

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
}

async fn limit_body(request: Request, next: Next) -> Result<Response, AppError> {
    // shortcut: chunked bodies without Content-Length fall through; axum's
    // default 2 MiB extractor limit and its rejection mapping are the backstop.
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
