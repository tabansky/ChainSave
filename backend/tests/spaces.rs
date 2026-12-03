mod common;

use axum::body::Body;
use axum::http::{Request, StatusCode};
use http_body_util::BodyExt;
use serde_json::{Value, json};
use tower::ServiceExt;

async fn error_body(response: axum::response::Response) -> Value {
    let bytes = response.into_body().collect().await.unwrap().to_bytes();
    serde_json::from_slice(&bytes).unwrap()
}

#[sqlx::test(migrations = "./migrations")]
async fn create_space_is_idempotent(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    let cert = common::make_cert("space-1", "device-a", None, owner_seed, true);
    let body = common::space_body("space-1", owner_seed, cert);
    let app = common::test_app_with_state(state);
    let first = app
        .clone()
        .oneshot(common::json_request("POST", "/v1/spaces", &body))
        .await
        .unwrap();
    assert_eq!(first.status(), StatusCode::OK);
    let second = app
        .oneshot(common::json_request("POST", "/v1/spaces", &body))
        .await
        .unwrap();
    assert_eq!(second.status(), StatusCode::OK);

    let count: i64 = sqlx::query_scalar("SELECT count(*) FROM devices WHERE space_id = 'space-1'")
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(count, 1);
}

#[sqlx::test(migrations = "./migrations")]
async fn different_owner_or_joined_cert_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::insert_space(&pool, "space-1", &common::pubkey(owner_seed)).await;
    let other = common::make_cert("space-1", "device-x", None, [8u8; 32], true);
    let body = common::space_body("space-1", [8u8; 32], other);
    let response = common::test_app_with_state(state)
        .oneshot(common::json_request("POST", "/v1/spaces", &body))
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::CONFLICT);
}

#[sqlx::test(migrations = "./migrations")]
async fn get_space_returns_public_fields_and_creates_cursor(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    let cert = common::make_cert("space-1", "device-a", None, owner_seed, true);
    let body = common::space_body("space-1", owner_seed, cert);
    let app = common::test_app_with_state(state);
    let created = app
        .clone()
        .oneshot(common::json_request("POST", "/v1/spaces", &body))
        .await
        .unwrap();
    assert_eq!(created.status(), StatusCode::OK);

    let response = app
        .oneshot(common::json_request(
            "GET",
            "/v1/spaces/space-1",
            &Value::Null,
        ))
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    let bytes = response.into_body().collect().await.unwrap().to_bytes();
    let json: Value = serde_json::from_slice(&bytes).unwrap();
    assert_eq!(json["spaceId"], "space-1");
    assert_eq!(
        json["ownerSignPub"],
        hex::encode(common::pubkey(owner_seed))
    );
    assert_eq!(json["epoch"], 0);
    assert_eq!(json["headSeq"], 0);
    assert_eq!(json["schemaVersion"], 1);

    let cursor: i64 = sqlx::query_scalar(
        "SELECT last_pulled_seq FROM device_cursors \
         WHERE space_id = 'space-1' AND device_id = 'device-a'",
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(cursor, 0);

    let missing = common::test_app_with_state(common::test_state(pool))
        .oneshot(common::json_request(
            "GET",
            "/v1/spaces/missing",
            &Value::Null,
        ))
        .await
        .unwrap();
    assert_eq!(missing.status(), StatusCode::NOT_FOUND);
}

#[sqlx::test(migrations = "./migrations")]
async fn root_cert_must_be_owner_signed_admin(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    let joined = common::make_cert("space-1", "device-a", Some("owner"), owner_seed, true);
    let body = common::space_body("space-1", owner_seed, joined);
    let response = common::test_app_with_state(state.clone())
        .oneshot(common::json_request("POST", "/v1/spaces", &body))
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::BAD_REQUEST);

    let non_admin = common::make_cert("space-1", "device-a", None, owner_seed, false);
    let body = common::space_body("space-1", owner_seed, non_admin);
    let response = common::test_app_with_state(state)
        .oneshot(common::json_request("POST", "/v1/spaces", &body))
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::BAD_REQUEST);
}

#[sqlx::test(migrations = "./migrations")]
async fn owner_signature_and_space_binding_are_enforced(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());

    // Certificate signed by a key other than the supplied owner key.
    let wrong_key = common::make_cert("space-1", "device-a", None, [8u8; 32], true);
    let body = common::space_body("space-1", owner_seed, wrong_key);
    let response = common::test_app_with_state(state.clone())
        .oneshot(common::json_request("POST", "/v1/spaces", &body))
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::BAD_REQUEST);

    // Certificate for a different space than the body names.
    let other_space = common::make_cert("space-2", "device-a", None, owner_seed, true);
    let body = common::space_body("space-1", owner_seed, other_space);
    let response = common::test_app_with_state(state.clone())
        .oneshot(common::json_request("POST", "/v1/spaces", &body))
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::BAD_REQUEST);

    // Owner signs the root, but the device key pair is distinct and must be stored.
    let device_seed = [9u8; 32];
    let cert =
        common::make_cert_with_keys("space-1", "device-b", None, owner_seed, true, device_seed);
    let body = common::space_body("space-1", owner_seed, cert);
    let response = common::test_app_with_state(state)
        .oneshot(common::json_request("POST", "/v1/spaces", &body))
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    let stored: Vec<u8> = sqlx::query_scalar(
        "SELECT sign_pub FROM devices WHERE space_id = 'space-1' AND device_id = 'device-b'",
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(stored, common::pubkey(device_seed));
}

#[sqlx::test(migrations = "./migrations")]
async fn json_rejections_use_error_envelope(pool: sqlx::PgPool) {
    let app = common::test_app_with_state(common::test_state(pool));

    let malformed = Request::builder()
        .method("POST")
        .uri("/v1/spaces")
        .header("content-type", "application/json")
        .body(Body::from("{"))
        .unwrap();
    let response = app.clone().oneshot(malformed).await.unwrap();
    assert_eq!(response.status(), StatusCode::BAD_REQUEST);
    assert_eq!(
        error_body(response).await,
        json!({ "error": "bad_request" })
    );

    let wrong_type = Request::builder()
        .method("POST")
        .uri("/v1/spaces")
        .header("content-type", "text/plain")
        .body(Body::from(r#"{"spaceId":"space-1"}"#))
        .unwrap();
    let response = app.clone().oneshot(wrong_type).await.unwrap();
    assert_eq!(response.status(), StatusCode::BAD_REQUEST);
    assert_eq!(
        error_body(response).await,
        json!({ "error": "bad_request" })
    );

    let oversized = Request::builder()
        .method("POST")
        .uri("/v1/spaces")
        .header("content-type", "application/json")
        .header("content-length", (64 * 1024 + 1).to_string())
        .body(Body::empty())
        .unwrap();
    let response = app.oneshot(oversized).await.unwrap();
    assert_eq!(response.status(), StatusCode::PAYLOAD_TOO_LARGE);
    assert_eq!(
        error_body(response).await,
        json!({ "error": "payload_too_large" })
    );
}

#[sqlx::test(migrations = "./migrations")]
async fn chunked_body_over_control_limit_returns_json_413(pool: sqlx::PgPool) {
    let app = common::test_app(pool);
    let body = format!(
        r#"{{"spaceId":"space-1","ownerSignPub":"","cert":{{}},"pad":"{}"}}"#,
        "x".repeat(64 * 1024)
    );
    let request = Request::builder()
        .method("POST")
        .uri("/v1/spaces")
        .header("content-type", "application/json")
        .body(Body::from(body))
        .unwrap();
    let response = app.oneshot(request).await.unwrap();
    assert_eq!(response.status(), StatusCode::PAYLOAD_TOO_LARGE);
    assert_eq!(
        error_body(response).await,
        json!({ "error": "payload_too_large" })
    );
}

#[sqlx::test(migrations = "./migrations")]
async fn seed_device_upserts_and_creates_cursor(pool: sqlx::PgPool) {
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &[8u8; 32], true).await;

    let stored: Vec<u8> = sqlx::query_scalar(
        "SELECT sign_pub FROM devices WHERE space_id = 'space-1' AND device_id = 'device-a'",
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(stored, common::pubkey([8u8; 32]));
    let cursors: i64 = sqlx::query_scalar(
        "SELECT count(*) FROM device_cursors WHERE space_id = 'space-1' AND device_id = 'device-a'",
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(cursors, 1);
}
