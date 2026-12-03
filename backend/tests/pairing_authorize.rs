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
