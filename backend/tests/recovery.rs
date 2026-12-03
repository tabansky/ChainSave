mod common;

use axum::http::StatusCode;
use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use http_body_util::BodyExt;
use serde_json::{Value, json};
use tower::ServiceExt;

async fn json_body(response: axum::response::Response) -> Value {
    let bytes = response.into_body().collect().await.unwrap().to_bytes();
    serde_json::from_slice(&bytes).unwrap()
}

#[sqlx::test(migrations = "./migrations")]
async fn recovery_bundle_round_trips(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let ciphertext = [4u8; 64];
    let put = common::signed_json_request(
        &state,
        "PUT",
        "/v1/spaces/space-1/recovery-bundle",
        &json!({ "ciphertext": STANDARD.encode(ciphertext), "version": 1 }),
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state.clone())
        .oneshot(put)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);

    let get = common::signed_request(
        &state,
        "GET",
        "/v1/spaces/space-1/recovery-bundle",
        b"",
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(get)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    assert_eq!(
        json_body(response).await,
        json!({ "ciphertext": STANDARD.encode(ciphertext), "version": 1 })
    );
}

#[sqlx::test(migrations = "./migrations")]
async fn non_admin_cannot_touch_the_recovery_bundle(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let member_seed = [8u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    common::seed_device(&pool, "space-1", "device-b", &member_seed, false).await;

    let put = common::signed_json_request(
        &state,
        "PUT",
        "/v1/spaces/space-1/recovery-bundle",
        &json!({ "ciphertext": STANDARD.encode([1u8; 4]), "version": 1 }),
        "device-b",
        member_seed,
    );
    let response = common::test_app_with_state(state.clone())
        .oneshot(put)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);

    let get = common::signed_request(
        &state,
        "GET",
        "/v1/spaces/space-1/recovery-bundle",
        b"",
        "device-b",
        member_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(get)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);
}

#[sqlx::test(migrations = "./migrations")]
async fn oversized_recovery_bundle_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let put = common::signed_json_request(
        &state,
        "PUT",
        "/v1/spaces/space-1/recovery-bundle",
        &json!({
            "ciphertext": STANDARD.encode([0u8; 64 * 1024 + 1]),
            "version": 1,
        }),
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(put)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::PAYLOAD_TOO_LARGE);
}

#[sqlx::test(migrations = "./migrations")]
async fn missing_recovery_bundle_is_not_found(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let get = common::signed_request(
        &state,
        "GET",
        "/v1/spaces/space-1/recovery-bundle",
        b"",
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(get)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::NOT_FOUND);
}

#[sqlx::test(migrations = "./migrations")]
async fn admin_of_another_space_cannot_reach_the_recovery_bundle(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let other_seed = [9u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    common::seed_device(&pool, "space-2", "device-z", &other_seed, true).await;

    let put = common::signed_json_request(
        &state,
        "PUT",
        "/v1/spaces/space-2/recovery-bundle",
        &json!({ "ciphertext": STANDARD.encode([1u8; 4]), "version": 1 }),
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state.clone())
        .oneshot(put)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);

    let get = common::signed_request(
        &state,
        "GET",
        "/v1/spaces/space-2/recovery-bundle",
        b"",
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(get)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);

    let written: i64 =
        sqlx::query_scalar("SELECT count(*) FROM recovery_bundles WHERE space_id = 'space-2'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(written, 0);
}
