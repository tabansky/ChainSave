mod common;

use axum::http::StatusCode;
use tower::ServiceExt;

#[sqlx::test(migrations = "./migrations")]
async fn push_pull_and_heads_round_trip(pool: sqlx::PgPool) {
    let seed = [8u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;
    let app = common::test_app_with_state(state.clone());
    let change = common::change_body("space-1", "device-a", "change-1", "hash-1", 1);
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/relay/space-1/changes",
        &change,
        "device-a",
        seed,
    );
    let response = app.clone().oneshot(request).await.unwrap();
    assert_eq!(response.status(), StatusCode::OK);

    let request = common::signed_request(
        &state,
        "GET",
        "/v1/relay/space-1/changes?since=0&limit=10",
        b"",
        "device-a",
        seed,
    );
    let response = app.clone().oneshot(request).await.unwrap();
    let body = common::json_body(response).await;
    assert_eq!(body["changes"][0]["seq"], 1);
    assert_eq!(body["changes"][0]["payload"]["changeId"], "change-1");

    let request = common::signed_request(
        &state,
        "GET",
        "/v1/relay/space-1/heads",
        b"",
        "device-a",
        seed,
    );
    let body = common::json_body(app.oneshot(request).await.unwrap()).await;
    assert_eq!(body["seq"], 1);
    assert_eq!(body["stateHash"], "hash-1");
}

#[sqlx::test(migrations = "./migrations")]
async fn duplicate_change_id_does_not_advance_head(pool: sqlx::PgPool) {
    let seed = [8u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;
    let app = common::test_app_with_state(state.clone());
    let change = common::change_body("space-1", "device-a", "change-1", "hash-1", 1);
    for _ in 0..2 {
        let request = common::signed_json_request(
            &state,
            "POST",
            "/v1/relay/space-1/changes",
            &change,
            "device-a",
            seed,
        );
        app.clone().oneshot(request).await.unwrap();
    }
    let head: i64 = sqlx::query_scalar("SELECT head_seq FROM spaces WHERE space_id = 'space-1'")
        .fetch_one(&pool)
        .await
        .unwrap();
    assert_eq!(head, 1);
}

#[sqlx::test(migrations = "./migrations")]
async fn sender_must_match_authenticated_device(pool: sqlx::PgPool) {
    let seed = [8u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;
    let change = common::change_body("space-1", "device-b", "change-1", "hash-1", 1);
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/relay/space-1/changes",
        &change,
        "device-a",
        seed,
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);
}

#[sqlx::test(migrations = "./migrations")]
async fn push_over_quota_returns_507_without_advancing(pool: sqlx::PgPool) {
    let seed = [8u8; 32];
    let state = common::test_state(pool.clone());
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &seed, true).await;
    let app = common::test_app_with_state(state.clone());

    let first = common::change_body("space-1", "device-a", "change-1", "hash-1", 1);
    let size = serde_json::to_vec(&first).unwrap().len() as i64;
    sqlx::query("UPDATE spaces SET quota_bytes = $1 WHERE space_id = 'space-1'")
        .bind(size)
        .execute(&pool)
        .await
        .unwrap();

    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/relay/space-1/changes",
        &first,
        "device-a",
        seed,
    );
    let response = app.clone().oneshot(request).await.unwrap();
    assert_eq!(response.status(), StatusCode::OK);

    let second = common::change_body("space-1", "device-a", "change-2", "hash-2", 2);
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/relay/space-1/changes",
        &second,
        "device-a",
        seed,
    );
    let response = app.oneshot(request).await.unwrap();
    assert_eq!(response.status(), StatusCode::INSUFFICIENT_STORAGE);

    let (head, used): (i64, i64) =
        sqlx::query_as("SELECT head_seq, used_bytes FROM spaces WHERE space_id = 'space-1'")
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_eq!(head, 1);
    assert_eq!(used, size);
}
