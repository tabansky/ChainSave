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
async fn first_device_registers_its_own_envelope(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let cert = common::make_cert("space-1", "device-a", None, owner_seed, true);
    let body = json!({
        "cert": cert,
        "envelope": STANDARD.encode([1u8; 32]),
        "snapshotSeq": 0,
    });
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/spaces/space-1/devices",
        &body,
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);

    let epoch: i64 =
        sqlx::query_scalar("SELECT epoch FROM key_envelopes WHERE device_id = 'device-a'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(epoch, 0);
    let ack: i64 =
        sqlx::query_scalar("SELECT last_ack_seq FROM device_cursors WHERE device_id = 'device-a'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(ack, 0);
}

#[sqlx::test(migrations = "./migrations")]
async fn a_device_cannot_fetch_another_devices_envelope(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let a_seed = [8u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    common::seed_device(&pool, "space-1", "device-a", &a_seed, true).await;
    let request = common::signed_request(
        &state,
        "GET",
        "/v1/spaces/space-1/key-envelopes/device-b",
        b"",
        "device-a",
        a_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);
}

#[sqlx::test(migrations = "./migrations")]
async fn registered_device_reads_back_its_envelope(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let device_seed = [8u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let cert = common::make_cert_with_keys(
        "space-1",
        "device-b",
        Some("device-a"),
        owner_seed,
        true,
        device_seed,
    );
    let envelope = [2u8; 32];
    let body = json!({
        "cert": cert,
        "envelope": STANDARD.encode(envelope),
        "snapshotSeq": 3,
    });
    let registered = common::signed_json_request(
        &state,
        "POST",
        "/v1/spaces/space-1/devices",
        &body,
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state.clone())
        .oneshot(registered)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    assert_eq!(json_body(response).await, json!({ "deviceId": "device-b" }));

    let request = common::signed_request(
        &state,
        "GET",
        "/v1/spaces/space-1/key-envelopes/device-b",
        b"",
        "device-b",
        device_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    let body = json_body(response).await;
    assert_eq!(body["epoch"], 0);
    assert_eq!(body["envelope"], STANDARD.encode(envelope));
}

#[sqlx::test(migrations = "./migrations")]
async fn device_id_registered_in_another_space_conflicts(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    common::seed_device(&pool, "space-2", "device-b", &[9u8; 32], true).await;
    let cert = common::make_cert("space-1", "device-b", Some("device-a"), owner_seed, true);
    let body = json!({
        "cert": cert,
        "envelope": STANDARD.encode([1u8; 32]),
        "snapshotSeq": 0,
    });
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/spaces/space-1/devices",
        &body,
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::CONFLICT);
}

#[sqlx::test(migrations = "./migrations")]
async fn re_registration_with_a_different_signing_key_conflicts(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    common::seed_device(&pool, "space-1", "device-b", &[8u8; 32], true).await;
    let cert = common::make_cert_with_keys(
        "space-1",
        "device-b",
        Some("device-a"),
        owner_seed,
        true,
        [9u8; 32],
    );
    let body = json!({
        "cert": cert,
        "envelope": STANDARD.encode([1u8; 32]),
        "snapshotSeq": 0,
    });
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/spaces/space-1/devices",
        &body,
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::CONFLICT);
}

#[sqlx::test(migrations = "./migrations")]
async fn oversized_envelope_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let cert = common::make_cert("space-1", "device-a", None, owner_seed, true);
    let body = json!({
        "cert": cert,
        "envelope": STANDARD.encode([0u8; 4 * 1024 + 1]),
        "snapshotSeq": 0,
    });
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/spaces/space-1/devices",
        &body,
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::PAYLOAD_TOO_LARGE);
}

#[sqlx::test(migrations = "./migrations")]
async fn chunked_json_over_control_limit_returns_413(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let cert = common::make_cert("space-1", "device-a", None, owner_seed, true);
    let body = json!({
        "cert": cert,
        "envelope": STANDARD.encode([1u8; 32]),
        "snapshotSeq": 0,
        "pad": "x".repeat(64 * 1024),
    });
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/spaces/space-1/devices",
        &body,
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::PAYLOAD_TOO_LARGE);
    assert_eq!(
        json_body(response).await,
        json!({ "error": "payload_too_large" })
    );
}

#[sqlx::test(migrations = "./migrations")]
async fn roster_omits_revoked_devices(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    common::seed_device(&pool, "space-1", "device-b", &[8u8; 32], true).await;
    sqlx::query("UPDATE devices SET revoked_at = now() WHERE device_id = 'device-b'")
        .execute(&pool)
        .await
        .unwrap();

    let request = common::signed_request(
        &state,
        "GET",
        "/v1/spaces/space-1/devices",
        b"",
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    let body = json_body(response).await;
    let devices = body["devices"].as_array().unwrap();
    assert_eq!(devices.len(), 1);
    assert_eq!(devices[0]["deviceId"], "device-a");
    assert_eq!(devices[0]["cert"]["spaceId"], "space-1");
}

#[sqlx::test(migrations = "./migrations")]
async fn admin_of_another_space_cannot_reach_the_roster(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let other_seed = [9u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    common::seed_device(&pool, "space-2", "device-z", &other_seed, true).await;

    let get = common::signed_request(
        &state,
        "GET",
        "/v1/spaces/space-2/devices",
        b"",
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state.clone())
        .oneshot(get)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);

    // A cert that would otherwise register successfully if the path space were
    // not checked against the caller's space.
    let cert = common::make_cert("space-2", "device-a", None, other_seed, true);
    let body = json!({
        "cert": cert,
        "envelope": STANDARD.encode([1u8; 32]),
        "snapshotSeq": 0,
    });
    let post = common::signed_json_request(
        &state,
        "POST",
        "/v1/spaces/space-2/devices",
        &body,
        "device-a",
        owner_seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(post)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);

    let written: i64 = sqlx::query_scalar(
        "SELECT count(*) FROM devices WHERE space_id = 'space-2' AND device_id = 'device-a'",
    )
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(written, 0);
}
