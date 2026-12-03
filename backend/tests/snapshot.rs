mod common;

use tower::ServiceExt;

#[sqlx::test(migrations = "./migrations")]
async fn chunks_upload_finalize_and_download(pool: sqlx::PgPool) {
    let fixture = common::paired_session_until_authorized(&pool, 0).await;
    let app = common::test_app_with_state(fixture.state.clone());
    for (index, bytes) in [(0usize, vec![1u8; 1024]), (1usize, vec![2u8; 10])] {
        let request = common::signed_bytes_request(
            &fixture.state,
            "PUT",
            &format!(
                "/v1/pairing/sessions/{}/snapshot/chunks/{index}",
                fixture.pairing_id
            ),
            &bytes,
            "device-a",
            fixture.source_seed,
        );
        assert_eq!(
            app.clone().oneshot(request).await.unwrap().status(),
            axum::http::StatusCode::OK
        );
    }
    let finalize = serde_json::json!({
        "chunkCount": 2, "plaintextDigest": "aa".repeat(32),
        "snapshot": {"seq": 0, "epoch": 0, "schemaVersion": 1, "stateHash": "bb"}
    });
    let request = common::signed_json_request(
        &fixture.state,
        "POST",
        &format!(
            "/v1/pairing/sessions/{}/snapshot/finalize",
            fixture.pairing_id
        ),
        &finalize,
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        axum::http::StatusCode::OK
    );

    let request = common::signed_request(
        &fixture.state,
        "GET",
        &format!("/v1/pairing/sessions/{}/snapshot", fixture.pairing_id),
        b"",
        common::TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    let body = common::json_body(app.clone().oneshot(request).await.unwrap()).await;
    assert_eq!(body["chunkCount"], 2);
    assert_eq!(body["snapshot"]["stateHash"], "bb");

    let request = common::signed_request(
        &fixture.state,
        "GET",
        &format!(
            "/v1/pairing/sessions/{}/snapshot/chunks/1",
            fixture.pairing_id
        ),
        b"",
        common::TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    let response = app.oneshot(request).await.unwrap();
    assert_eq!(common::bytes_body(response).await, vec![2u8; 10]);
}

#[sqlx::test(migrations = "./migrations")]
async fn chunk_order_state_and_limits_are_enforced(pool: sqlx::PgPool) {
    common::assert_snapshot_guards(&pool).await;
}
