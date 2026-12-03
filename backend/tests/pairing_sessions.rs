mod common;

use axum::http::StatusCode;
use serde_json::{Value, json};
use tower::ServiceExt;

#[sqlx::test(migrations = "./migrations")]
async fn create_join_and_probes_advance_state(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    common::seed_device(&pool, "space-1", "device-a", &owner_seed, true).await;
    let app = common::test_app_with_state(state.clone());

    let created = common::create_pairing(
        &app,
        common::TARGET_DEVICE_ID,
        [4u8; 32],
        [5u8; 32],
        [6u8; 32],
    )
    .await;
    let code = created["code"].as_str().unwrap().to_string();
    let pairing_id = created["pairingId"].as_str().unwrap().to_string();

    let join = json!({"code": code, "ephemeralPub": common::hex(&[9u8; 32])});
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join,
        "device-a",
        owner_seed,
    );
    let response = app.clone().oneshot(request).await.unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    let body = common::json_body(response).await;
    assert_eq!(body["target"]["deviceId"], common::TARGET_DEVICE_ID);

    let source_probe = json!({"probe": common::b64(&[1u8; 64])});
    let request = common::signed_json_request(
        &state,
        "PUT",
        &format!("/v1/pairing/sessions/{pairing_id}/probe/source"),
        &source_probe,
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::OK
    );
    let target_probe = json!({"probe": common::b64(&[2u8; 64])});
    let request = common::json_request(
        "PUT",
        &format!("/v1/pairing/sessions/{pairing_id}/probe/target"),
        &target_probe,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::OK
    );

    let request = common::json_request(
        "GET",
        &format!("/v1/pairing/sessions/{pairing_id}"),
        &json!({}),
    );
    let body = common::json_body(app.oneshot(request).await.unwrap()).await;
    assert_eq!(body["state"], "probes_ready");
}

#[sqlx::test(migrations = "./migrations")]
async fn code_is_one_time_and_requires_admin(pool: sqlx::PgPool) {
    common::assert_code_one_time(&pool).await;
}

#[sqlx::test(migrations = "./migrations")]
async fn poll_and_status_expose_only_the_expected_fields(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let app = common::test_app_with_state(state.clone());

    let created = common::create_pairing(
        &app,
        common::TARGET_DEVICE_ID,
        [4u8; 32],
        [5u8; 32],
        [6u8; 32],
    )
    .await;
    let pairing_id = created["pairingId"].as_str().unwrap().to_string();
    let join = json!({
        "code": created["code"],
        "ephemeralPub": common::hex(&[9u8; 32]),
    });
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join,
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::OK
    );

    let request = common::json_request(
        "GET",
        &format!("/v1/pairing/sessions/{pairing_id}"),
        &json!({}),
    );
    let body = common::json_body(app.clone().oneshot(request).await.unwrap()).await;
    assert_eq!(body["state"], "joined");
    assert_eq!(body["spaceId"], "space-1");
    assert_eq!(body["sourceDeviceId"], "device-a");
    assert_eq!(body["sourceEphemeralPub"], common::hex(&[9u8; 32]));
    assert_eq!(body["sourceProbe"], Value::Null);
    assert_eq!(body["targetDeviceId"], common::TARGET_DEVICE_ID);
    assert_eq!(body["cert"], Value::Null);
    assert_eq!(body["snapshotSeq"], Value::Null);

    let request = common::signed_request(
        &state,
        "GET",
        &format!("/v1/pairing/sessions/{pairing_id}/status"),
        b"",
        "device-a",
        owner_seed,
    );
    let body = common::json_body(app.oneshot(request).await.unwrap()).await;
    assert_eq!(body["state"], "joined");
    assert_eq!(body["target"]["deviceId"], common::TARGET_DEVICE_ID);
    assert_eq!(
        body["target"]["ephemeralPub"],
        common::hex(&common::pubkey([6u8; 32]))
    );
    assert_eq!(body["target"]["targetProbe"], Value::Null);
}

#[sqlx::test(migrations = "./migrations")]
async fn probe_guards_reject_wrong_state_role_and_size(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    common::seed_device(&pool, "space-1", "device-b", &[8u8; 32], true).await;
    let app = common::test_app_with_state(state.clone());

    let created = common::create_pairing(
        &app,
        common::TARGET_DEVICE_ID,
        [4u8; 32],
        [5u8; 32],
        [6u8; 32],
    )
    .await;
    let pairing_id = created["pairingId"].as_str().unwrap().to_string();
    let probe = json!({"probe": common::b64(&[1u8; 64])});

    let request = common::signed_json_request(
        &state,
        "PUT",
        &format!("/v1/pairing/sessions/{pairing_id}/probe/source"),
        &probe,
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::CONFLICT,
        "probe before join"
    );

    let join = json!({
        "code": created["code"],
        "ephemeralPub": common::hex(&[9u8; 32]),
    });
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join,
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::OK
    );

    let request = common::signed_json_request(
        &state,
        "PUT",
        &format!("/v1/pairing/sessions/{pairing_id}/probe/source"),
        &probe,
        "device-b",
        [8u8; 32],
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::FORBIDDEN,
        "probe from the wrong device"
    );

    let oversized = json!({"probe": common::b64(&[1u8; 513])});
    let request = common::json_request(
        "PUT",
        &format!("/v1/pairing/sessions/{pairing_id}/probe/target"),
        &oversized,
    );
    assert_eq!(
        app.oneshot(request).await.unwrap().status(),
        StatusCode::PAYLOAD_TOO_LARGE
    );
}

#[sqlx::test(migrations = "./migrations")]
async fn source_cancel_removes_a_registered_provisional_target(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let app = common::test_app_with_state(state.clone());

    let created = common::create_pairing(
        &app,
        common::TARGET_DEVICE_ID,
        [4u8; 32],
        [5u8; 32],
        [6u8; 32],
    )
    .await;
    let pairing_id = created["pairingId"].as_str().unwrap().to_string();
    let join = json!({
        "code": created["code"],
        "ephemeralPub": common::hex(&[9u8; 32]),
    });
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join,
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::OK
    );

    let target_seed = [4u8; 32];
    let cert = common::make_cert(
        "space-1",
        common::TARGET_DEVICE_ID,
        Some("device-a"),
        owner_seed,
        true,
    );
    common::insert_device_with_cert(
        &pool,
        "space-1",
        common::TARGET_DEVICE_ID,
        &common::pubkey(target_seed),
        &cert,
    )
    .await;
    sqlx::query(
        "UPDATE devices SET provisional_session_id = $2 \
         WHERE space_id = $1 AND device_id = $3",
    )
    .bind("space-1")
    .bind(uuid::Uuid::parse_str(&pairing_id).unwrap())
    .bind(common::TARGET_DEVICE_ID)
    .execute(&pool)
    .await
    .unwrap();
    sqlx::query(
        "INSERT INTO key_envelopes (space_id, epoch, device_id, envelope) VALUES ($1, 0, $2, $3)",
    )
    .bind("space-1")
    .bind(common::TARGET_DEVICE_ID)
    .bind([1u8; 16].as_slice())
    .execute(&pool)
    .await
    .unwrap();
    sqlx::query("INSERT INTO device_cursors (space_id, device_id) VALUES ($1, $2)")
        .bind("space-1")
        .bind(common::TARGET_DEVICE_ID)
        .execute(&pool)
        .await
        .unwrap();
    sqlx::query(
        "UPDATE pairing_sessions SET state = 'authorized', target_cert = $2, snapshot_seq = 7 \
         WHERE pairing_id = $1",
    )
    .bind(uuid::Uuid::parse_str(&pairing_id).unwrap())
    .bind(&cert)
    .execute(&pool)
    .await
    .unwrap();

    let request = common::signed_request(
        &state,
        "DELETE",
        &format!("/v1/pairing/sessions/{pairing_id}"),
        b"",
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::NO_CONTENT
    );

    let sessions: i64 = sqlx::query_scalar("SELECT count(*) FROM pairing_sessions")
        .fetch_one(&pool)
        .await
        .unwrap();
    let devices: i64 = sqlx::query_scalar("SELECT count(*) FROM devices WHERE device_id = $1")
        .bind(common::TARGET_DEVICE_ID)
        .fetch_one(&pool)
        .await
        .unwrap();
    let envelopes: i64 =
        sqlx::query_scalar("SELECT count(*) FROM key_envelopes WHERE device_id = $1")
            .bind(common::TARGET_DEVICE_ID)
            .fetch_one(&pool)
            .await
            .unwrap();
    let cursors: i64 =
        sqlx::query_scalar("SELECT count(*) FROM device_cursors WHERE device_id = $1")
            .bind(common::TARGET_DEVICE_ID)
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!((sessions, devices, envelopes, cursors), (0, 0, 0, 0));
}

#[sqlx::test(migrations = "./migrations")]
async fn target_cancel_with_the_bearer_deletes_the_session(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let app = common::test_app_with_state(state.clone());

    let created = common::create_pairing(
        &app,
        common::TARGET_DEVICE_ID,
        [4u8; 32],
        [5u8; 32],
        [6u8; 32],
    )
    .await;
    let pairing_id = created["pairingId"].as_str().unwrap().to_string();

    let request = common::json_request(
        "DELETE",
        &format!("/v1/pairing/sessions/{pairing_id}/target"),
        &json!({}),
    );
    assert_eq!(
        app.oneshot(request).await.unwrap().status(),
        StatusCode::NO_CONTENT
    );

    let sessions: i64 = sqlx::query_scalar("SELECT count(*) FROM pairing_sessions")
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(sessions, 0);
}

#[sqlx::test(migrations = "./migrations")]
async fn expired_session_is_not_pollable(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let app = common::test_app_with_state(state.clone());

    let created = common::create_pairing(
        &app,
        common::TARGET_DEVICE_ID,
        [4u8; 32],
        [5u8; 32],
        [6u8; 32],
    )
    .await;
    let pairing_id = created["pairingId"].as_str().unwrap();
    sqlx::query("UPDATE pairing_sessions SET expires_at = now() - interval '1 second'")
        .execute(&pool)
        .await
        .unwrap();

    let request = common::json_request(
        "GET",
        &format!("/v1/pairing/sessions/{pairing_id}"),
        &json!({}),
    );
    assert_eq!(
        app.oneshot(request).await.unwrap().status(),
        StatusCode::NOT_FOUND
    );
}

#[sqlx::test(migrations = "./migrations")]
async fn create_rejects_a_non_uuid_device_id(pool: sqlx::PgPool) {
    let state = common::test_state(pool.clone());
    let app = common::test_app_with_state(state);

    let body = json!({
        "deviceId": "target-1",
        "deviceSignPub": common::hex(&[4u8; 32]),
        "deviceWrapPub": common::hex(&[5u8; 32]),
        "ephemeralPub": common::hex(&[6u8; 32]),
    });
    let request = common::json_request("POST", "/v1/pairing/sessions", &body);
    assert_eq!(
        app.oneshot(request).await.unwrap().status(),
        StatusCode::BAD_REQUEST
    );

    let sessions: i64 = sqlx::query_scalar("SELECT count(*) FROM pairing_sessions")
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(sessions, 0);
}

#[sqlx::test(migrations = "./migrations")]
async fn cancelling_a_complete_session_keeps_its_metadata_and_device(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", owner_seed).await;
    let app = common::test_app_with_state(state.clone());

    let created = common::create_pairing(
        &app,
        common::TARGET_DEVICE_ID,
        [4u8; 32],
        [5u8; 32],
        [6u8; 32],
    )
    .await;
    let pairing_id = created["pairingId"].as_str().unwrap().to_string();
    let join = json!({
        "code": created["code"],
        "ephemeralPub": common::hex(&[9u8; 32]),
    });
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join,
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::OK
    );

    let cert = common::make_cert(
        "space-1",
        common::TARGET_DEVICE_ID,
        Some("device-a"),
        owner_seed,
        true,
    );
    common::insert_device_with_cert(
        &pool,
        "space-1",
        common::TARGET_DEVICE_ID,
        &common::pubkey([4u8; 32]),
        &cert,
    )
    .await;
    sqlx::query(
        "INSERT INTO key_envelopes (space_id, epoch, device_id, envelope) VALUES ($1, 0, $2, $3)",
    )
    .bind("space-1")
    .bind(common::TARGET_DEVICE_ID)
    .bind([1u8; 16].as_slice())
    .execute(&pool)
    .await
    .unwrap();
    sqlx::query("INSERT INTO device_cursors (space_id, device_id) VALUES ($1, $2)")
        .bind("space-1")
        .bind(common::TARGET_DEVICE_ID)
        .execute(&pool)
        .await
        .unwrap();
    sqlx::query(
        "UPDATE pairing_sessions SET state = 'complete', target_cert = $2, snapshot_seq = 7 \
         WHERE pairing_id = $1",
    )
    .bind(uuid::Uuid::parse_str(&pairing_id).unwrap())
    .bind(&cert)
    .execute(&pool)
    .await
    .unwrap();

    let request = common::signed_request(
        &state,
        "DELETE",
        &format!("/v1/pairing/sessions/{pairing_id}"),
        b"",
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.oneshot(request).await.unwrap().status(),
        StatusCode::NO_CONTENT
    );

    let sessions: i64 =
        sqlx::query_scalar("SELECT count(*) FROM pairing_sessions WHERE state = 'complete'")
            .fetch_one(&pool)
            .await
            .unwrap();
    let devices: i64 = sqlx::query_scalar("SELECT count(*) FROM devices WHERE device_id = $1")
        .bind(common::TARGET_DEVICE_ID)
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!((sessions, devices), (1, 1));
}
