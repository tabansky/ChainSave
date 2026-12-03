mod common;

use tower::ServiceExt;

#[sqlx::test(migrations = "./migrations")]
async fn failed_joins_are_rate_limited(pool: sqlx::PgPool) {
    let state = common::test_state_with_join_limit(pool.clone(), 3);
    common::seed_space(&pool, "space-1", [7u8; 32]).await;
    common::seed_device(&pool, "space-1", "device-a", &[7u8; 32], true).await;
    for _ in 0..3 {
        let body =
            serde_json::json!({"code": "AAAAA-AAAAA", "ephemeralPub": common::hex(&[9u8; 32])});
        let request = common::signed_json_request(
            &state,
            "POST",
            "/v1/pairing/sessions/join",
            &body,
            "device-a",
            [7u8; 32],
        );
        let response = common::test_app_with_state(state.clone())
            .oneshot(request)
            .await
            .unwrap();
        assert_eq!(response.status(), axum::http::StatusCode::NOT_FOUND);
    }
    let body = serde_json::json!({"code": "AAAAA-AAAAA", "ephemeralPub": common::hex(&[9u8; 32])});
    let request = common::signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &body,
        "device-a",
        [7u8; 32],
    );
    let response = common::test_app_with_state(state)
        .oneshot(request)
        .await
        .unwrap();
    assert_eq!(response.status(), axum::http::StatusCode::TOO_MANY_REQUESTS);
    assert_eq!(
        common::json_body(response).await,
        serde_json::json!({"error": "rate_limited"})
    );
}
