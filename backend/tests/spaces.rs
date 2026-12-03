mod common;

use axum::http::StatusCode;
use http_body_util::BodyExt;
use serde_json::Value;
use tower::ServiceExt;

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
