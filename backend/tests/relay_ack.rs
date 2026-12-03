mod common;

use axum::http::StatusCode;
use tower::ServiceExt;

#[sqlx::test(migrations = "./migrations")]
async fn ack_by_all_devices_deletes_old_changes(pool: sqlx::PgPool) {
    let (a, b) = ([8u8; 32], [9u8; 32]);
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &a, true).await;
    common::seed_device(&pool, "space-1", "device-b", &b, true).await;
    common::push_change(&pool, "space-1", "device-a", "c1", 1).await;
    common::push_change(&pool, "space-1", "device-a", "c2", 2).await;
    let used_before: i64 =
        sqlx::query_scalar("SELECT used_bytes FROM spaces WHERE space_id = 'space-1'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert!(used_before > 0, "changes should consume quota");

    backend::relay::acks::apply_ack(&pool, "space-1", "device-a", 2)
        .await
        .unwrap();
    let remaining: i64 =
        sqlx::query_scalar("SELECT count(*) FROM changes WHERE space_id = 'space-1'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(remaining, 2);

    backend::relay::acks::apply_ack(&pool, "space-1", "device-b", 2)
        .await
        .unwrap();
    let remaining: i64 =
        sqlx::query_scalar("SELECT count(*) FROM changes WHERE space_id = 'space-1'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(remaining, 0);
    let head: i64 = sqlx::query_scalar("SELECT head_seq FROM spaces WHERE space_id = 'space-1'")
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(head, 2);
    let used_after: i64 =
        sqlx::query_scalar("SELECT used_bytes FROM spaces WHERE space_id = 'space-1'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(used_after, 0, "GC should release the acked change bytes");
    let deleted = backend::relay::acks::gc_changes(&pool, "space-1")
        .await
        .unwrap();
    assert!(deleted.is_empty());
}

#[sqlx::test(migrations = "./migrations")]
async fn gc_clamps_used_bytes_at_zero(pool: sqlx::PgPool) {
    let (a, b) = ([8u8; 32], [9u8; 32]);
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &a, true).await;
    common::seed_device(&pool, "space-1", "device-b", &b, true).await;
    common::push_change(&pool, "space-1", "device-a", "c1", 1).await;
    common::push_change(&pool, "space-1", "device-a", "c2", 2).await;
    sqlx::query("UPDATE spaces SET used_bytes = 1 WHERE space_id = 'space-1'")
        .execute(&pool)
        .await
        .unwrap();

    backend::relay::acks::apply_ack(&pool, "space-1", "device-a", 2)
        .await
        .unwrap();
    backend::relay::acks::apply_ack(&pool, "space-1", "device-b", 2)
        .await
        .unwrap();
    let used_after: i64 =
        sqlx::query_scalar("SELECT used_bytes FROM spaces WHERE space_id = 'space-1'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(used_after, 0, "used_bytes must clamp at zero");
}

#[sqlx::test(migrations = "./migrations")]
async fn snapshot_seq_blocks_gc_above_s(pool: sqlx::PgPool) {
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &[8u8; 32], true).await;
    common::push_change(&pool, "space-1", "device-a", "c1", 1).await;
    common::push_change(&pool, "space-1", "device-a", "c2", 2).await;
    common::push_change(&pool, "space-1", "device-a", "c3", 3).await;
    common::seed_device_at_snapshot(&pool, "space-1", "device-new", &[9u8; 32], 2).await;

    backend::relay::acks::apply_ack(&pool, "space-1", "device-a", 3)
        .await
        .unwrap();
    let seqs: Vec<i64> = sqlx::query_scalar(
        "SELECT change_seq FROM changes WHERE space_id = 'space-1' ORDER BY change_seq",
    )
    .fetch_all(&pool)
    .await
    .unwrap();
    assert_eq!(seqs, vec![3]);
}

#[sqlx::test(migrations = "./migrations")]
async fn heads_after_gc_keeps_head(pool: sqlx::PgPool) {
    let (a, b) = ([8u8; 32], [9u8; 32]);
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &a, true).await;
    common::seed_device(&pool, "space-1", "device-b", &b, true).await;
    common::push_change(&pool, "space-1", "device-a", "c1", 1).await;
    common::push_change(&pool, "space-1", "device-a", "c2", 2).await;

    backend::relay::acks::apply_ack(&pool, "space-1", "device-a", 2)
        .await
        .unwrap();
    backend::relay::acks::apply_ack(&pool, "space-1", "device-b", 2)
        .await
        .unwrap();
    let remaining: i64 =
        sqlx::query_scalar("SELECT count(*) FROM changes WHERE space_id = 'space-1'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(remaining, 0);

    let app = common::test_app_with_state(state.clone());
    let request =
        common::signed_request(&state, "GET", "/v1/relay/space-1/heads", b"", "device-a", a);
    let body = common::json_body(app.oneshot(request).await.unwrap()).await;
    assert_eq!(body["seq"], 2);
    assert_eq!(body["stateHash"], "hash-2");
}

#[sqlx::test(migrations = "./migrations")]
async fn ack_endpoint_returns_204_and_rejects_other_space(pool: sqlx::PgPool) {
    let seed = [8u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;
    common::push_change(&pool, "space-1", "device-a", "c1", 1).await;
    let app = common::test_app_with_state(state.clone());

    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/relay/space-1/acks",
        &serde_json::json!({ "seq": 1 }),
        "device-a",
        seed,
    );
    let response = app.clone().oneshot(request).await.unwrap();
    assert_eq!(response.status(), StatusCode::NO_CONTENT);

    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/relay/other/acks",
        &serde_json::json!({ "seq": 1 }),
        "device-a",
        seed,
    );
    let response = app.oneshot(request).await.unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);
}
