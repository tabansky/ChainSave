mod common;

use axum::http::StatusCode;
use tower::ServiceExt;

#[sqlx::test(migrations = "./migrations")]
async fn authorize_registers_target_at_snapshot_seq(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_probes(&pool).await;
    let body = serde_json::json!({
        "cert": fixture.target_cert,
        "envelope": common::b64(&[1u8; 32]),
        "snapshotSeq": 7,
    });
    let request = common::signed_json_request(
        &fixture.state,
        "POST",
        &format!("/v1/pairing/sessions/{}/authorize", fixture.pairing_id),
        &body,
        "device-a",
        fixture.source_seed,
    );
    let response = common::test_app_with_state(fixture.state.clone())
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::OK);

    let (pulled, acked): (i64, i64) = sqlx::query_as(
        "SELECT last_pulled_seq, last_ack_seq FROM device_cursors WHERE device_id = $1",
    )
    .bind(common::TARGET_DEVICE_ID)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!((pulled, acked), (7, 7));
}

#[sqlx::test(migrations = "./migrations")]
async fn expired_provisional_device_is_removed(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_authorized(&pool, 7).await;
    sqlx::query(
        "UPDATE pairing_sessions SET expires_at = now() - interval '1 minute' \
         WHERE pairing_id = $1",
    )
    .bind(uuid::Uuid::parse_str(&fixture.pairing_id).unwrap())
    .execute(&pool)
    .await
    .unwrap();
    backend::cleanup::cleanup_once(&pool).await.unwrap();
    let devices: i64 = sqlx::query_scalar("SELECT count(*) FROM devices WHERE device_id = $1")
        .bind(common::TARGET_DEVICE_ID)
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(devices, 0);
}

#[sqlx::test(migrations = "./migrations")]
async fn explicit_cancel_after_authorize_removes_device(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_authorized(&pool, 7).await;
    let request = common::signed_request(
        &fixture.state,
        "DELETE",
        &format!("/v1/pairing/sessions/{}", fixture.pairing_id),
        b"",
        "device-a",
        fixture.source_seed,
    );
    let response = common::test_app_with_state(fixture.state.clone())
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::NO_CONTENT);
    let devices: i64 = sqlx::query_scalar("SELECT count(*) FROM devices WHERE device_id = $1")
        .bind(common::TARGET_DEVICE_ID)
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(devices, 0);
}

#[sqlx::test(migrations = "./migrations")]
async fn authorize_rejects_a_snapshot_past_the_space_head(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_probes(&pool).await;
    let body = serde_json::json!({
        "cert": fixture.target_cert,
        "envelope": common::b64(&[1u8; 32]),
        "snapshotSeq": i64::MAX,
    });
    let request = common::signed_json_request(
        &fixture.state,
        "POST",
        &format!("/v1/pairing/sessions/{}/authorize", fixture.pairing_id),
        &body,
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(
        common::test_app_with_state(fixture.state.clone())
            .oneshot(request)
            .await
            .unwrap()
            .status(),
        StatusCode::BAD_REQUEST
    );
    let devices: i64 = sqlx::query_scalar("SELECT count(*) FROM devices WHERE device_id = $1")
        .bind(common::TARGET_DEVICE_ID)
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(devices, 0);
}

#[sqlx::test(migrations = "./migrations")]
async fn cleanup_spares_a_device_named_by_an_unauthorized_session(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_authorized(&pool, 7).await;
    sqlx::query("UPDATE pairing_sessions SET state = 'complete' WHERE pairing_id = $1")
        .bind(uuid::Uuid::parse_str(&fixture.pairing_id).unwrap())
        .execute(&pool)
        .await
        .unwrap();

    // A second session names the registered device but is abandoned before authorize.
    let app = common::test_app_with_state(fixture.state.clone());
    let created = common::create_pairing(
        &app,
        common::TARGET_DEVICE_ID,
        [4u8; 32],
        [4u8; 32],
        [6u8; 32],
    )
    .await;
    let abandoned_id = created["pairingId"].as_str().unwrap().to_string();
    let join =
        serde_json::json!({"code": created["code"], "ephemeralPub": common::hex(&[9u8; 32])});
    let request = common::signed_json_request(
        &fixture.state,
        "POST",
        "/v1/pairing/sessions/join",
        &join,
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(app.oneshot(request).await.unwrap().status(), StatusCode::OK);
    sqlx::query(
        "UPDATE pairing_sessions SET expires_at = now() - interval '1 minute' \
         WHERE pairing_id = $1",
    )
    .bind(uuid::Uuid::parse_str(&abandoned_id).unwrap())
    .execute(&pool)
    .await
    .unwrap();

    let stats = backend::cleanup::cleanup_once(&pool).await.unwrap();
    assert_eq!(stats.expired_sessions, 1);
    assert_eq!(stats.removed_devices, 0);
    let devices: i64 = sqlx::query_scalar("SELECT count(*) FROM devices WHERE device_id = $1")
        .bind(common::TARGET_DEVICE_ID)
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(devices, 1);
}

#[sqlx::test(migrations = "./migrations")]
async fn authorize_rejects_a_non_admin_cert(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_probes(&pool).await;
    let cert = common::make_cert_with_keys(
        "space-1",
        common::TARGET_DEVICE_ID,
        Some("device-a"),
        fixture.source_seed,
        false,
        [4u8; 32],
    );
    let body = serde_json::json!({
        "cert": cert,
        "envelope": common::b64(&[1u8; 32]),
        "snapshotSeq": 7,
    });
    assert_eq!(
        authorize_status(&fixture, &body).await,
        StatusCode::FORBIDDEN
    );
    assert_target_absent(&pool).await;
}

#[sqlx::test(migrations = "./migrations")]
async fn authorize_rejects_a_foreign_issuer(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_probes(&pool).await;
    common::seed_device(&pool, "space-1", "device-b", &[8u8; 32], true).await;
    let cert = common::make_cert_with_keys(
        "space-1",
        common::TARGET_DEVICE_ID,
        Some("device-b"),
        [8u8; 32],
        true,
        [4u8; 32],
    );
    let body = serde_json::json!({
        "cert": cert,
        "envelope": common::b64(&[1u8; 32]),
        "snapshotSeq": 7,
    });
    assert_eq!(
        authorize_status(&fixture, &body).await,
        StatusCode::FORBIDDEN
    );
    assert_target_absent(&pool).await;
}

#[sqlx::test(migrations = "./migrations")]
async fn authorize_rejects_a_mismatched_target_identity(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_probes(&pool).await;
    let envelope = common::b64(&[1u8; 32]);

    let wrong_pub = common::make_cert_with_keys(
        "space-1",
        common::TARGET_DEVICE_ID,
        Some("device-a"),
        fixture.source_seed,
        true,
        [5u8; 32],
    );
    let body = serde_json::json!({
        "cert": wrong_pub,
        "envelope": envelope,
        "snapshotSeq": 7,
    });
    assert_eq!(
        authorize_status(&fixture, &body).await,
        StatusCode::BAD_REQUEST,
        "mismatched public key"
    );

    let wrong_device = common::make_cert_with_keys(
        "space-1",
        "0198b6a0-0000-7000-8000-000000000002",
        Some("device-a"),
        fixture.source_seed,
        true,
        [4u8; 32],
    );
    let body = serde_json::json!({
        "cert": wrong_device,
        "envelope": envelope,
        "snapshotSeq": 7,
    });
    assert_eq!(
        authorize_status(&fixture, &body).await,
        StatusCode::BAD_REQUEST,
        "mismatched device id"
    );
    assert_target_absent(&pool).await;
}

#[sqlx::test(migrations = "./migrations")]
async fn authorize_rejects_a_negative_snapshot(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_probes(&pool).await;
    let body = serde_json::json!({
        "cert": fixture.target_cert,
        "envelope": common::b64(&[1u8; 32]),
        "snapshotSeq": -1,
    });
    assert_eq!(
        authorize_status(&fixture, &body).await,
        StatusCode::BAD_REQUEST
    );
    assert_target_absent(&pool).await;
}

async fn authorize_status(fixture: &common::PairedSession, body: &serde_json::Value) -> StatusCode {
    let request = common::signed_json_request(
        &fixture.state,
        "POST",
        &format!("/v1/pairing/sessions/{}/authorize", fixture.pairing_id),
        body,
        "device-a",
        fixture.source_seed,
    );
    common::test_app_with_state(fixture.state.clone())
        .oneshot(request)
        .await
        .unwrap()
        .status()
}

async fn assert_target_absent(pool: &sqlx::PgPool) {
    let devices: i64 = sqlx::query_scalar("SELECT count(*) FROM devices WHERE device_id = $1")
        .bind(common::TARGET_DEVICE_ID)
        .fetch_one(pool)
        .await
        .unwrap();
    assert_eq!(devices, 0);
}

#[sqlx::test(migrations = "./migrations")]
async fn cleanup_keeps_a_completed_device_and_drops_expired_nonces(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_authorized(&pool, 7).await;
    sqlx::query(
        "UPDATE pairing_sessions SET state = 'complete', \
         expires_at = now() - interval '1 minute' WHERE pairing_id = $1",
    )
    .bind(uuid::Uuid::parse_str(&fixture.pairing_id).unwrap())
    .execute(&pool)
    .await
    .unwrap();
    sqlx::query(
        "INSERT INTO request_nonces (device_id, nonce, expires_at) \
         VALUES ('device-a', 'stale', now() - interval '1 minute')",
    )
    .execute(&pool)
    .await
    .unwrap();

    let stats = backend::cleanup::cleanup_once(&pool).await.unwrap();
    assert_eq!(stats.expired_sessions, 1);
    assert_eq!(stats.removed_devices, 0);
    assert_eq!(stats.removed_nonces, 1);

    let devices: i64 = sqlx::query_scalar("SELECT count(*) FROM devices WHERE device_id = $1")
        .bind(common::TARGET_DEVICE_ID)
        .fetch_one(&pool)
        .await
        .unwrap();
    let sessions: i64 = sqlx::query_scalar("SELECT count(*) FROM pairing_sessions")
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!((devices, sessions), (1, 0));
}
