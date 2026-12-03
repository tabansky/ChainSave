mod common;

use axum::Extension;
use axum::Router;
use axum::body::{Body, Bytes};
use axum::http::{HeaderMap, Method, Request, StatusCode, Uri};
use axum::middleware;
use axum::response::IntoResponse;
use axum::routing::post;
use backend::auth::AuthDevice;
use http_body_util::BodyExt;
use tower::ServiceExt;

#[sqlx::test(migrations = "./migrations")]
async fn valid_signature_authenticates(pool: sqlx::PgPool) {
    let seed = [3u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;
    let uri: Uri = "/v1/relay/space-1/heads".parse().unwrap();
    let headers = common::auth_headers(
        &state,
        "device-a",
        &seed,
        "GET",
        &uri,
        b"",
        common::now_ms(),
    );
    let device = backend::auth::verify_request(&pool, &state.config, "GET", &uri, b"", &headers)
        .await
        .unwrap();
    assert_eq!(device.device_id, "device-a");
}

#[sqlx::test(migrations = "./migrations")]
async fn replay_and_bad_signature_are_rejected(pool: sqlx::PgPool) {
    let seed = [3u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;
    let uri: Uri = "/v1/relay/space-1/heads".parse().unwrap();
    let headers = common::auth_headers(
        &state,
        "device-a",
        &seed,
        "GET",
        &uri,
        b"",
        common::now_ms(),
    );
    backend::auth::verify_request(&pool, &state.config, "GET", &uri, b"", &headers)
        .await
        .unwrap();
    assert!(
        backend::auth::verify_request(&pool, &state.config, "GET", &uri, b"", &headers)
            .await
            .is_err()
    );

    let bad = common::auth_headers(
        &state,
        "device-a",
        &[9u8; 32],
        "GET",
        &uri,
        b"x",
        common::now_ms(),
    );
    let response = backend::auth::verify_request(&pool, &state.config, "GET", &uri, b"x", &bad)
        .await
        .unwrap_err()
        .into_response();
    assert_eq!(response.status(), StatusCode::UNAUTHORIZED);
    let body = response.into_body().collect().await.unwrap().to_bytes();
    assert_eq!(body, r#"{"error":"unauthorized"}"#);
}

#[sqlx::test(migrations = "./migrations")]
async fn stale_timestamp_and_revoked_device_are_rejected(pool: sqlx::PgPool) {
    let seed = [3u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;
    let uri: Uri = "/v1/relay/space-1/heads".parse().unwrap();
    let stale = common::auth_headers(
        &state,
        "device-a",
        &seed,
        "GET",
        &uri,
        b"",
        common::now_ms() - 600_000,
    );
    assert!(
        backend::auth::verify_request(&pool, &state.config, "GET", &uri, b"", &stale)
            .await
            .is_err()
    );

    sqlx::query("UPDATE devices SET revoked_at = now() WHERE device_id = 'device-a'")
        .execute(&pool)
        .await
        .unwrap();
    let fresh = common::auth_headers(
        &state,
        "device-a",
        &seed,
        "GET",
        &uri,
        b"",
        common::now_ms(),
    );
    assert!(
        backend::auth::verify_request(&pool, &state.config, "GET", &uri, b"", &fresh)
            .await
            .is_err()
    );
}

#[sqlx::test(migrations = "./migrations")]
async fn missing_headers_are_rejected(pool: sqlx::PgPool) {
    let seed = [3u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;
    let uri: Uri = "/v1/relay/space-1/heads".parse().unwrap();
    assert!(
        backend::auth::verify_request(&pool, &state.config, "GET", &uri, b"", &HeaderMap::new())
            .await
            .is_err()
    );
}

#[sqlx::test(migrations = "./migrations")]
async fn require_admin_accepts_admin_and_rejects_non_admin(pool: sqlx::PgPool) {
    let admin_seed = [3u8; 32];
    let plain_seed = [4u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_device(&pool, "space-1", "device-a", &admin_seed, true).await;
    common::seed_device(&pool, "space-1", "device-b", &plain_seed, false).await;
    let uri: Uri = "/v1/spaces/space-1/devices".parse().unwrap();

    let admin_headers = common::auth_headers(
        &state,
        "device-a",
        &admin_seed,
        "GET",
        &uri,
        b"",
        common::now_ms(),
    );
    let admin =
        backend::auth::verify_request(&pool, &state.config, "GET", &uri, b"", &admin_headers)
            .await
            .unwrap();
    backend::auth::require_admin(&pool, &state, &admin)
        .await
        .unwrap();

    let plain_headers = common::auth_headers(
        &state,
        "device-b",
        &plain_seed,
        "GET",
        &uri,
        b"",
        common::now_ms(),
    );
    let plain =
        backend::auth::verify_request(&pool, &state.config, "GET", &uri, b"", &plain_headers)
            .await
            .unwrap();
    assert!(
        backend::auth::require_admin(&pool, &state, &plain)
            .await
            .is_err()
    );
}

#[sqlx::test(migrations = "./migrations")]
async fn middleware_injects_device_and_preserves_body(pool: sqlx::PgPool) {
    let seed = [3u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;

    async fn echo(Extension(device): Extension<AuthDevice>, body: Bytes) -> String {
        format!("{}:{}", device.device_id, String::from_utf8_lossy(&body))
    }

    let app = Router::new()
        .route("/v1/echo", post(echo))
        .layer(middleware::from_fn_with_state(
            state.clone(),
            backend::auth::require_auth,
        ))
        .with_state(state.clone());

    let signed = common::signed_request(&state, "POST", "/v1/echo", b"hello", "device-a", seed);
    let response = app.clone().oneshot(signed).await.unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    let body = response.into_body().collect().await.unwrap().to_bytes();
    assert_eq!(body, "device-a:hello");

    let unsigned = Request::builder()
        .method(Method::POST)
        .uri("/v1/echo")
        .body(Body::from("hello"))
        .unwrap();
    let response = app.oneshot(unsigned).await.unwrap();
    assert_eq!(response.status(), StatusCode::UNAUTHORIZED);
}

#[sqlx::test(migrations = "./migrations")]
async fn oversized_content_length_returns_413(pool: sqlx::PgPool) {
    let state = common::test_state(pool);
    let app = Router::new()
        .route("/v1/echo", post(|| async { "ok" }))
        .layer(middleware::from_fn_with_state(
            state.clone(),
            backend::auth::require_auth,
        ))
        .with_state(state);

    let request = Request::builder()
        .method(Method::POST)
        .uri("/v1/echo")
        .header("content-length", 32 * 1024 * 1024 + 1)
        .body(Body::empty())
        .unwrap();
    let response = app.oneshot(request).await.unwrap();
    assert_eq!(response.status(), StatusCode::PAYLOAD_TOO_LARGE);
    let body = response.into_body().collect().await.unwrap().to_bytes();
    assert_eq!(body, r#"{"error":"payload_too_large"}"#);
}
