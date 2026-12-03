//! HTTP error type: every failure renders as `{"error":"code"}`.

use axum::Json;
use axum::extract::rejection::JsonRejection;
use axum::http::StatusCode;
use axum::response::{IntoResponse, Response};
use serde_json::json;

#[derive(Debug)]
pub struct AppError {
    status: StatusCode,
    code: &'static str,
}

impl AppError {
    fn new(status: StatusCode, code: &'static str) -> Self {
        Self { status, code }
    }

    pub fn bad_request() -> Self {
        Self::new(StatusCode::BAD_REQUEST, "bad_request")
    }

    pub fn unauthorized() -> Self {
        Self::new(StatusCode::UNAUTHORIZED, "unauthorized")
    }

    pub fn forbidden() -> Self {
        Self::new(StatusCode::FORBIDDEN, "forbidden")
    }

    pub fn not_found() -> Self {
        Self::new(StatusCode::NOT_FOUND, "not_found")
    }

    pub fn conflict() -> Self {
        Self::new(StatusCode::CONFLICT, "conflict")
    }

    pub fn payload_too_large() -> Self {
        Self::new(StatusCode::PAYLOAD_TOO_LARGE, "payload_too_large")
    }

    pub fn update_required() -> Self {
        Self::new(StatusCode::UPGRADE_REQUIRED, "update_required")
    }

    pub fn too_many_requests() -> Self {
        Self::new(StatusCode::TOO_MANY_REQUESTS, "rate_limited")
    }

    pub fn quota_exceeded() -> Self {
        Self::new(StatusCode::INSUFFICIENT_STORAGE, "quota_exceeded")
    }

    pub fn internal() -> Self {
        Self::new(StatusCode::INTERNAL_SERVER_ERROR, "internal")
    }
}

impl IntoResponse for AppError {
    fn into_response(self) -> Response {
        if self.status.is_server_error() {
            tracing::error!(
                status = self.status.as_u16(),
                code = self.code,
                "request failed"
            );
        }
        (self.status, Json(json!({ "error": self.code }))).into_response()
    }
}

impl From<JsonRejection> for AppError {
    fn from(rejection: JsonRejection) -> Self {
        match rejection {
            JsonRejection::BytesRejection(_) => Self::payload_too_large(),
            _ => Self::bad_request(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use http_body_util::BodyExt;
    use serde_json::{Value, json};

    #[tokio::test]
    async fn constructors_render_frozen_status_and_error_code() {
        let cases = [
            (
                AppError::bad_request(),
                StatusCode::BAD_REQUEST,
                "bad_request",
            ),
            (
                AppError::unauthorized(),
                StatusCode::UNAUTHORIZED,
                "unauthorized",
            ),
            (AppError::forbidden(), StatusCode::FORBIDDEN, "forbidden"),
            (AppError::not_found(), StatusCode::NOT_FOUND, "not_found"),
            (AppError::conflict(), StatusCode::CONFLICT, "conflict"),
            (
                AppError::payload_too_large(),
                StatusCode::PAYLOAD_TOO_LARGE,
                "payload_too_large",
            ),
            (
                AppError::update_required(),
                StatusCode::UPGRADE_REQUIRED,
                "update_required",
            ),
            (
                AppError::too_many_requests(),
                StatusCode::TOO_MANY_REQUESTS,
                "rate_limited",
            ),
            (
                AppError::quota_exceeded(),
                StatusCode::INSUFFICIENT_STORAGE,
                "quota_exceeded",
            ),
            (
                AppError::internal(),
                StatusCode::INTERNAL_SERVER_ERROR,
                "internal",
            ),
        ];

        for (error, status, code) in cases {
            let response = error.into_response();
            assert_eq!(response.status(), status, "status for {code}");
            let body = response.into_body().collect().await.unwrap().to_bytes();
            let body: Value = serde_json::from_slice(&body).unwrap();
            assert_eq!(body, json!({ "error": code }), "body for {code}");
        }
    }
}
