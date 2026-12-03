//! Shared integration-test helpers. Grows as the backend gains routes.

#![allow(dead_code)]

use std::sync::Arc;

use axum::Router;
use axum::body::Body;
use axum::http::{HeaderMap, Request, Uri};
use backend::canonical::canonical_json;
use backend::certs::{DeviceCert, cert_payload};
use backend::config::Config;
use backend::rate_limit::RateLimiter;
use backend::state::AppState;
use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use ed25519_dalek::{Signer, SigningKey};
use serde_json::json;
use sha2::{Digest, Sha256};
use sqlx::PgPool;
use uuid::Uuid;

pub fn test_state_with_config(pool: PgPool, config: Config) -> AppState {
    let rate_limiter = RateLimiter::new(
        config.pairing_create_limit,
        std::time::Duration::from_secs(
            u64::try_from(config.pairing_rate_window_seconds).unwrap_or_default(),
        ),
    );
    AppState {
        pool,
        config: Arc::new(config),
        rate_limiter,
    }
}

pub fn test_state(pool: PgPool) -> AppState {
    test_state_with_config(pool, Config::default())
}

/// Builds state whose failed-join limiter trips after `limit` unknown codes.
pub fn test_state_with_join_limit(pool: PgPool, limit: u32) -> AppState {
    test_state_with_config(
        pool,
        Config {
            pairing_join_failed_limit: limit,
            ..Config::default()
        },
    )
}

pub fn test_app_with_state(state: AppState) -> Router {
    backend::app(state)
}

pub fn test_app(pool: PgPool) -> Router {
    test_app_with_state(test_state(pool))
}

pub fn pubkey(seed: [u8; 32]) -> Vec<u8> {
    SigningKey::from_bytes(&seed)
        .verifying_key()
        .to_bytes()
        .to_vec()
}

/// Target device id shared by pairing fixtures.
pub const TARGET_DEVICE_ID: &str = "0198b6a0-0000-7000-8000-000000000001";

pub fn b64(bytes: &[u8]) -> String {
    STANDARD.encode(bytes)
}

pub fn hex(bytes: &[u8]) -> String {
    hex::encode(bytes)
}

/// Builds an unsigned JSON request ready for `Router::oneshot`.
pub fn json_request(method: &str, uri: &str, body: &serde_json::Value) -> Request<Body> {
    Request::builder()
        .method(method)
        .uri(uri)
        .header("content-type", "application/json")
        .body(Body::from(
            serde_json::to_vec(body).expect("json body serializes"),
        ))
        .expect("valid request")
}

/// Builds the `POST /v1/spaces` body binding a space to an owner key and cert.
pub fn space_body(
    space_id: &str,
    owner_seed: [u8; 32],
    cert: serde_json::Value,
) -> serde_json::Value {
    json!({
        "spaceId": space_id,
        "ownerSignPub": hex::encode(pubkey(owner_seed)),
        "cert": cert,
    })
}

/// Builds a client-format cert signed by `issuer_seed` over its canonical payload.
pub fn make_cert(
    space_id: &str,
    device_id: &str,
    issuer_id: Option<&str>,
    issuer_seed: [u8; 32],
    admin: bool,
) -> serde_json::Value {
    make_cert_with_keys(
        space_id,
        device_id,
        issuer_id,
        issuer_seed,
        admin,
        issuer_seed,
    )
}

/// Like [`make_cert`], but the device key pair comes from `device_seed`.
pub fn make_cert_with_keys(
    space_id: &str,
    device_id: &str,
    issuer_id: Option<&str>,
    issuer_seed: [u8; 32],
    admin: bool,
    device_seed: [u8; 32],
) -> serde_json::Value {
    let key = SigningKey::from_bytes(&issuer_seed);
    let sign_pub = SigningKey::from_bytes(&device_seed)
        .verifying_key()
        .to_bytes()
        .to_vec();
    let cert = DeviceCert {
        space_id: space_id.to_owned(),
        device_id: device_id.to_owned(),
        admin,
        issued_at: 0,
        issuer_device_id: issuer_id.map(str::to_owned),
        sign_pub: sign_pub.clone(),
        wrap_pub: sign_pub,
        signature: Vec::new(),
    };
    let mut value = cert_payload(&cert);
    let payload = canonical_json(&value).expect("cert payload is canonical");
    let signature = key.sign(payload.as_bytes());
    value["signature"] = json!(b64(&signature.to_bytes()));
    value
}

pub async fn insert_space(pool: &PgPool, space_id: &str, owner_pub: &[u8]) {
    sqlx::query("INSERT INTO spaces (space_id, owner_sign_pub, quota_bytes) VALUES ($1, $2, $3)")
        .bind(space_id)
        .bind(owner_pub)
        .bind(Config::default().space_quota_bytes)
        .execute(pool)
        .await
        .expect("insert space");
}

pub async fn insert_device_with_cert(
    pool: &PgPool,
    space_id: &str,
    device_id: &str,
    sign_pub: &[u8],
    cert: &serde_json::Value,
) {
    sqlx::query(
        "INSERT INTO devices (space_id, device_id, sign_pub, wrap_pub, cert) \
         VALUES ($1, $2, $3, $4, $5)",
    )
    .bind(space_id)
    .bind(device_id)
    .bind(sign_pub)
    .bind(sign_pub)
    .bind(cert)
    .execute(pool)
    .await
    .expect("insert device");
}

/// Seeds a space (owned by `seed`) and a device with a self-signed root cert.
///
/// Re-seeding the same device replaces its keys, and the device cursor row is
/// created once at 0.
pub async fn seed_device(
    pool: &PgPool,
    space_id: &str,
    device_id: &str,
    seed: &[u8; 32],
    admin: bool,
) {
    sqlx::query(
        "INSERT INTO spaces (space_id, owner_sign_pub, quota_bytes) VALUES ($1, $2, $3) \
         ON CONFLICT (space_id) DO NOTHING",
    )
    .bind(space_id)
    .bind(pubkey(*seed))
    .bind(Config::default().space_quota_bytes)
    .execute(pool)
    .await
    .expect("insert space");
    let cert = make_cert(space_id, device_id, None, *seed, admin);
    sqlx::query(
        "INSERT INTO devices (space_id, device_id, sign_pub, wrap_pub, cert) \
         VALUES ($1, $2, $3, $4, $5) \
         ON CONFLICT (space_id, device_id) DO UPDATE SET \
         sign_pub = EXCLUDED.sign_pub, wrap_pub = EXCLUDED.wrap_pub, cert = EXCLUDED.cert",
    )
    .bind(space_id)
    .bind(device_id)
    .bind(pubkey(*seed))
    .bind(pubkey(*seed))
    .bind(cert)
    .execute(pool)
    .await
    .expect("upsert device");
    sqlx::query(
        "INSERT INTO device_cursors (space_id, device_id) VALUES ($1, $2) \
         ON CONFLICT (space_id, device_id) DO NOTHING",
    )
    .bind(space_id)
    .bind(device_id)
    .execute(pool)
    .await
    .expect("insert device cursor");
}

/// Seeds a space owned by `seed` with an admin `device-a` holding a root cert.
pub async fn seed_space(pool: &PgPool, space_id: &str, seed: [u8; 32]) {
    seed_device(pool, space_id, "device-a", &seed, true).await;
}

pub fn now_ms() -> i64 {
    chrono::Utc::now().timestamp_millis()
}

/// Builds the `X-PSM-*` headers for a request signed by `seed`.
pub fn auth_headers(
    _state: &AppState,
    device_id: &str,
    seed: &[u8; 32],
    method: &str,
    uri: &Uri,
    body: &[u8],
    timestamp_ms: i64,
) -> HeaderMap {
    let timestamp = timestamp_ms.to_string();
    let nonce = Uuid::new_v4().simple().to_string();
    let path_and_query = uri.path_and_query().map_or("/", |pq| pq.as_str());
    let hash = hex::encode(Sha256::digest(body));
    let message = format!("{method}\n{path_and_query}\n{hash}\n{timestamp}\n{nonce}");
    let signature = SigningKey::from_bytes(seed).sign(message.as_bytes());

    let mut headers = HeaderMap::new();
    headers.insert("x-psm-device", device_id.parse().expect("valid device id"));
    headers.insert(
        "x-psm-timestamp",
        timestamp.parse().expect("valid timestamp"),
    );
    headers.insert("x-psm-nonce", nonce.parse().expect("valid nonce"));
    headers.insert(
        "x-psm-signature",
        STANDARD
            .encode(signature.to_bytes())
            .parse()
            .expect("valid signature"),
    );
    headers
}

/// Builds a signed JSON request ready for `Router::oneshot`.
pub fn signed_json_request(
    state: &AppState,
    method: &str,
    uri: &str,
    body: &serde_json::Value,
    device_id: &str,
    seed: [u8; 32],
) -> Request<Body> {
    let bytes = serde_json::to_vec(body).expect("json body serializes");
    let uri: Uri = uri.parse().expect("valid uri");
    let headers = auth_headers(state, device_id, &seed, method, &uri, &bytes, now_ms());
    let mut request = Request::builder()
        .method(method)
        .uri(uri)
        .header("content-type", "application/json")
        .body(Body::from(bytes))
        .expect("valid request");
    request.headers_mut().extend(headers);
    request
}

/// Builds a signed request ready for `Router::oneshot`.
pub fn signed_request(
    state: &AppState,
    method: &str,
    uri: &str,
    body: &[u8],
    device_id: &str,
    seed: [u8; 32],
) -> Request<Body> {
    let uri: Uri = uri.parse().expect("valid uri");
    let headers = auth_headers(state, device_id, &seed, method, &uri, body, now_ms());
    let mut request = Request::builder()
        .method(method)
        .uri(uri)
        .body(Body::from(body.to_vec()))
        .expect("valid request");
    *request.headers_mut() = headers;
    request
}

/// Builds a signed `application/octet-stream` request ready for `Router::oneshot`.
pub fn signed_bytes_request(
    state: &AppState,
    method: &str,
    uri: &str,
    body: &[u8],
    device_id: &str,
    seed: [u8; 32],
) -> Request<Body> {
    let uri: Uri = uri.parse().expect("valid uri");
    let headers = auth_headers(state, device_id, &seed, method, &uri, body, now_ms());
    let mut request = Request::builder()
        .method(method)
        .uri(uri)
        .header("content-type", "application/octet-stream")
        .body(Body::from(body.to_vec()))
        .expect("valid request");
    request.headers_mut().extend(headers);
    request
}

/// Builds a client-shaped change-set body bound to `epoch` and `schema_version`.
pub fn change_body(
    space_id: &str,
    sender: &str,
    change_id: &str,
    state_hash: &str,
    seq: i64,
    epoch: i64,
    schema_version: i64,
) -> serde_json::Value {
    json!({
        "spaceId": space_id,
        "senderDeviceId": sender,
        "changeId": change_id,
        "baseStateHash": format!("hash-{}", seq.saturating_sub(1)),
        "newStateHash": state_hash,
        "createdAt": 1_760_000_000_000i64 + seq,
        "entities": [],
        "manifestDelta": "",
        "blobs": [],
        "signature": "",
        "schemaVersion": schema_version,
        "epoch": epoch,
    })
}

/// Inserts a change row and advances the space head, bypassing HTTP auth.
pub async fn push_change(
    pool: &PgPool,
    space_id: &str,
    device_id: &str,
    change_id: &str,
    seq: i64,
) {
    let payload = change_body(
        space_id,
        device_id,
        change_id,
        &format!("hash-{seq}"),
        seq,
        0,
        1,
    );
    let size = i32::try_from(
        serde_json::to_vec(&payload)
            .expect("change serializes")
            .len(),
    )
    .expect("change fits i32");
    let inserted = sqlx::query(
        "INSERT INTO changes \
         (space_id, change_seq, change_id, sender_device_id, epoch, payload, payload_size) \
         VALUES ($1, $2, $3, $4, 0, $5, $6) \
         ON CONFLICT DO NOTHING",
    )
    .bind(space_id)
    .bind(seq)
    .bind(change_id)
    .bind(device_id)
    .bind(&payload)
    .bind(size)
    .execute(pool)
    .await
    .expect("insert change");
    if inserted.rows_affected() == 0 {
        return;
    }
    sqlx::query(
        "UPDATE spaces SET head_seq = GREATEST(head_seq, $2), used_bytes = used_bytes + $3, \
         head_state_hash = CASE WHEN $2 >= head_seq THEN $4 ELSE head_state_hash END, \
         head_schema_version = 1 WHERE space_id = $1",
    )
    .bind(space_id)
    .bind(seq)
    .bind(i64::from(size))
    .bind(format!("hash-{seq}"))
    .execute(pool)
    .await
    .expect("advance space head");
}

/// Seeds a device whose cursor already reflects a snapshot taken at `snapshot_seq`.
pub async fn seed_device_at_snapshot(
    pool: &PgPool,
    space_id: &str,
    device_id: &str,
    seed: &[u8; 32],
    snapshot_seq: i64,
) {
    seed_device(pool, space_id, device_id, seed, true).await;
    sqlx::query(
        "UPDATE device_cursors SET last_pulled_seq = $3, last_ack_seq = $3 \
         WHERE space_id = $1 AND device_id = $2",
    )
    .bind(space_id)
    .bind(device_id)
    .bind(snapshot_seq)
    .execute(pool)
    .await
    .expect("set snapshot cursor");
}

/// Creates a pairing session through the public endpoint and returns its body.
pub async fn create_pairing(
    app: &Router,
    device_id: &str,
    sign_seed: [u8; 32],
    wrap_seed: [u8; 32],
    ephemeral_seed: [u8; 32],
) -> serde_json::Value {
    use tower::ServiceExt;

    let body = json!({
        "deviceId": device_id,
        "deviceSignPub": hex(&pubkey(sign_seed)),
        "deviceWrapPub": hex(&pubkey(wrap_seed)),
        "ephemeralPub": hex(&pubkey(ephemeral_seed)),
        "deviceName": "Target",
        "platform": "test",
    });
    let response = app
        .clone()
        .oneshot(json_request("POST", "/v1/pairing/sessions", &body))
        .await
        .expect("create pairing request");
    assert_eq!(
        response.status(),
        axum::http::StatusCode::CREATED,
        "create pairing status"
    );
    json_body(response).await
}

/// Creates a session, then asserts the code needs admin auth and works once.
pub async fn assert_code_one_time(pool: &PgPool) {
    use tower::ServiceExt;

    let owner_seed = [7u8; 32];
    let state = test_state(pool.clone());
    seed_space(pool, "space-1", owner_seed).await;
    seed_device(pool, "space-1", "device-b", &[8u8; 32], false).await;
    let app = test_app_with_state(state.clone());

    let created = create_pairing(&app, TARGET_DEVICE_ID, [4u8; 32], [5u8; 32], [6u8; 32]).await;
    let code = created["code"].as_str().expect("code").to_string();
    let join_body = |code: &str| json!({ "code": code, "ephemeralPub": hex(&[9u8; 32]) });

    let request = signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join_body("00000-00000"),
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        axum::http::StatusCode::NOT_FOUND,
        "wrong code"
    );

    let request = signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join_body(&code),
        "device-b",
        [8u8; 32],
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        axum::http::StatusCode::FORBIDDEN,
        "non-admin join"
    );

    let normalized = code.replace('-', "").to_lowercase();
    let request = signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join_body(&normalized),
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        axum::http::StatusCode::OK,
        "normalized code join"
    );

    let request = signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join_body(&code),
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.oneshot(request).await.unwrap().status(),
        axum::http::StatusCode::NOT_FOUND,
        "code is one time"
    );
}

/// A pairing session driven past the probe exchange.
pub struct PairedSession {
    pub state: AppState,
    pub pairing_id: String,
    pub target_cert: serde_json::Value,
    pub source_seed: [u8; 32],
    pub target_seed: [u8; 32],
}

/// Creates and joins a session, records both probes, and returns it ready to authorize.
pub async fn paired_session_until_probes(pool: &PgPool) -> PairedSession {
    use tower::ServiceExt;

    let owner_seed = [7u8; 32];
    let state = test_state(pool.clone());
    seed_space(pool, "space-1", owner_seed).await;
    sqlx::query("UPDATE spaces SET head_seq = 10 WHERE space_id = 'space-1'")
        .execute(pool)
        .await
        .expect("advance space head");
    let app = test_app_with_state(state.clone());
    let created = create_pairing(&app, TARGET_DEVICE_ID, [4u8; 32], [4u8; 32], [6u8; 32]).await;
    let pairing_id = created["pairingId"]
        .as_str()
        .expect("pairing id")
        .to_owned();

    let join = json!({"code": created["code"], "ephemeralPub": hex(&[9u8; 32])});
    let request = signed_json_request(
        &state,
        "POST",
        "/v1/pairing/sessions/join",
        &join,
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        axum::http::StatusCode::OK,
        "join"
    );

    let probe = json!({"probe": b64(&[1u8; 64])});
    let request = signed_json_request(
        &state,
        "PUT",
        &format!("/v1/pairing/sessions/{pairing_id}/probe/source"),
        &probe,
        "device-a",
        owner_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        axum::http::StatusCode::OK,
        "source probe"
    );
    let request = json_request(
        "PUT",
        &format!("/v1/pairing/sessions/{pairing_id}/probe/target"),
        &probe,
    );
    assert_eq!(
        app.oneshot(request).await.unwrap().status(),
        axum::http::StatusCode::OK,
        "target probe"
    );

    let target_cert = make_cert_with_keys(
        "space-1",
        TARGET_DEVICE_ID,
        Some("device-a"),
        owner_seed,
        true,
        [4u8; 32],
    );
    PairedSession {
        state,
        pairing_id,
        target_cert,
        source_seed: owner_seed,
        target_seed: [4u8; 32],
    }
}

/// Runs [`paired_session_until_probes`], then authorizes the target.
pub async fn paired_session_until_authorized(pool: &PgPool, snapshot_seq: i64) -> PairedSession {
    use tower::ServiceExt;

    let fixture = paired_session_until_probes(pool).await;
    let body = json!({
        "cert": fixture.target_cert.clone(),
        "envelope": b64(&[1u8; 32]),
        "snapshotSeq": snapshot_seq,
    });
    let request = signed_json_request(
        &fixture.state,
        "POST",
        &format!("/v1/pairing/sessions/{}/authorize", fixture.pairing_id),
        &body,
        "device-a",
        fixture.source_seed,
    );
    let response = test_app_with_state(fixture.state.clone())
        .oneshot(request)
        .await
        .expect("authorize request");
    assert_eq!(response.status(), axum::http::StatusCode::OK, "authorize");
    fixture
}

/// Exercises snapshot chunk ordering, retries, auth, limits, and completion.
pub async fn assert_snapshot_guards(pool: &PgPool) {
    use axum::http::StatusCode;
    use tower::ServiceExt;

    let fixture = paired_session_until_authorized(pool, 10).await;
    let app = test_app_with_state(fixture.state.clone());
    let base = format!("/v1/pairing/sessions/{}/snapshot", fixture.pairing_id);
    let chunk = |index: usize| format!("{base}/chunks/{index}");
    let pairing_uuid = Uuid::parse_str(&fixture.pairing_id).expect("pairing uuid");

    // A manifest is only published once the source finalizes the upload.
    let request = signed_request(
        &fixture.state,
        "GET",
        &base,
        b"",
        TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::CONFLICT,
        "manifest before finalize"
    );

    // Chunks are contiguous and start at zero.
    let request = signed_bytes_request(
        &fixture.state,
        "PUT",
        &chunk(1),
        &[9u8; 1],
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::CONFLICT,
        "chunk gap"
    );

    let first = vec![1u8; 1024];
    for attempt in 0..2 {
        let request = signed_bytes_request(
            &fixture.state,
            "PUT",
            &chunk(0),
            &first,
            "device-a",
            fixture.source_seed,
        );
        assert_eq!(
            app.clone().oneshot(request).await.unwrap().status(),
            StatusCode::OK,
            "upload chunk 0 attempt {attempt}"
        );
    }

    let request = signed_bytes_request(
        &fixture.state,
        "PUT",
        &chunk(0),
        &[2u8; 1024],
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::CONFLICT,
        "conflicting retry"
    );

    let request = signed_bytes_request(
        &fixture.state,
        "PUT",
        &chunk(1),
        &[9u8; 1],
        TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::FORBIDDEN,
        "target cannot upload"
    );

    let oversized = vec![0u8; fixture.state.config.snapshot_chunk_bytes + 4097];
    let request = signed_bytes_request(
        &fixture.state,
        "PUT",
        &chunk(1),
        &oversized,
        "device-a",
        fixture.source_seed,
    );
    let response = app.clone().oneshot(request).await.unwrap();
    assert_eq!(
        response.status(),
        StatusCode::PAYLOAD_TOO_LARGE,
        "oversized chunk"
    );
    assert_eq!(
        json_body(response).await,
        serde_json::json!({ "error": "payload_too_large" }),
        "oversized chunk error body"
    );

    sqlx::query("UPDATE pairing_sessions SET snapshot_bytes = $2 WHERE pairing_id = $1")
        .bind(pairing_uuid)
        .bind(fixture.state.config.snapshot_max_bytes)
        .execute(pool)
        .await
        .expect("fill snapshot quota");
    let request = signed_bytes_request(
        &fixture.state,
        "PUT",
        &chunk(1),
        &[9u8; 1],
        "device-a",
        fixture.source_seed,
    );
    let response = app.clone().oneshot(request).await.unwrap();
    assert_eq!(
        response.status(),
        StatusCode::INSUFFICIENT_STORAGE,
        "snapshot quota"
    );
    assert_eq!(
        json_body(response).await,
        serde_json::json!({ "error": "quota_exceeded" }),
        "snapshot quota error body"
    );
    sqlx::query("UPDATE pairing_sessions SET snapshot_bytes = 1024 WHERE pairing_id = $1")
        .bind(pairing_uuid)
        .execute(pool)
        .await
        .expect("restore snapshot bytes");

    let finalize = |chunk_count: i64, digest: &str, seq: i64, epoch: i64, schema_version: i64| {
        serde_json::json!({
            "chunkCount": chunk_count,
            "plaintextDigest": digest,
            "snapshot": {
                "seq": seq, "epoch": epoch, "schemaVersion": schema_version, "stateHash": "bb"
            }
        })
    };
    let digest = "aa".repeat(32);
    for (body, label) in [
        (finalize(0, &digest, 10, 0, 1), "no chunks"),
        (finalize(2, &digest, 10, 0, 1), "chunk count mismatch"),
        (finalize(1, "aa", 10, 0, 1), "short digest"),
        (finalize(1, &"zz".repeat(32), 10, 0, 1), "non-hex digest"),
        (finalize(1, &digest, 11, 0, 1), "snapshot past head"),
        (finalize(1, &digest, 9, 0, 1), "seq differs from session"),
        (finalize(1, &digest, 10, 1, 1), "epoch mismatch"),
        (finalize(1, &digest, 10, 0, 2), "schema version mismatch"),
    ] {
        let request = signed_json_request(
            &fixture.state,
            "POST",
            &format!("{base}/finalize"),
            &body,
            "device-a",
            fixture.source_seed,
        );
        assert_eq!(
            app.clone().oneshot(request).await.unwrap().status(),
            StatusCode::BAD_REQUEST,
            "{label}"
        );
    }

    let request = signed_json_request(
        &fixture.state,
        "POST",
        &format!("{base}/finalize"),
        &finalize(1, &digest, 10, 0, 1),
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::OK,
        "finalize"
    );

    let request = signed_request(
        &fixture.state,
        "GET",
        &base,
        b"",
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::FORBIDDEN,
        "source cannot read manifest"
    );

    let request = signed_request(
        &fixture.state,
        "GET",
        &base,
        b"",
        TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    let manifest = json_body(app.clone().oneshot(request).await.unwrap()).await;
    assert_eq!(manifest["chunkCount"], 1);
    assert_eq!(manifest["plaintextDigest"], digest);
    assert_eq!(manifest["snapshot"]["seq"], 10);

    let request = signed_request(
        &fixture.state,
        "GET",
        &chunk(0),
        b"",
        TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    let response = app.clone().oneshot(request).await.unwrap();
    assert_eq!(response.status(), StatusCode::OK);
    assert_eq!(bytes_body(response).await, first);

    let request = signed_request(
        &fixture.state,
        "GET",
        &chunk(1),
        b"",
        TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::NOT_FOUND,
        "missing chunk"
    );

    let request = signed_request(
        &fixture.state,
        "GET",
        &chunk(0),
        b"",
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::FORBIDDEN,
        "source cannot download chunks"
    );

    let request = signed_request(
        &fixture.state,
        "POST",
        &format!("{base}/complete"),
        b"",
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::FORBIDDEN,
        "source cannot complete"
    );

    let request = signed_request(
        &fixture.state,
        "POST",
        &format!("{base}/complete"),
        b"",
        TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::NO_CONTENT,
        "complete"
    );

    let request = signed_request(
        &fixture.state,
        "POST",
        &format!("{base}/complete"),
        b"",
        TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::CONFLICT,
        "complete twice"
    );

    let request = signed_bytes_request(
        &fixture.state,
        "PUT",
        &chunk(1),
        &[9u8; 1],
        "device-a",
        fixture.source_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::CONFLICT,
        "upload after complete"
    );

    let request = signed_request(
        &fixture.state,
        "GET",
        &base,
        b"",
        TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::OK,
        "manifest after complete"
    );

    let request = signed_request(
        &fixture.state,
        "GET",
        &chunk(0),
        b"",
        TARGET_DEVICE_ID,
        fixture.target_seed,
    );
    assert_eq!(
        app.clone().oneshot(request).await.unwrap().status(),
        StatusCode::NOT_FOUND,
        "chunks deleted on complete"
    );

    let chunks: i64 =
        sqlx::query_scalar("SELECT count(*) FROM snapshot_chunks WHERE pairing_id = $1")
            .bind(pairing_uuid)
            .fetch_one(pool)
            .await
            .expect("count chunks");
    assert_eq!(chunks, 0, "chunks deleted");
    let state: String =
        sqlx::query_scalar("SELECT state FROM pairing_sessions WHERE pairing_id = $1")
            .bind(pairing_uuid)
            .fetch_one(pool)
            .await
            .expect("session state");
    assert_eq!(state, "complete");
}

/// Reads a response body as JSON.
pub async fn json_body(response: axum::response::Response) -> serde_json::Value {
    use http_body_util::BodyExt;
    let bytes = response
        .into_body()
        .collect()
        .await
        .expect("body collects")
        .to_bytes();
    serde_json::from_slice(&bytes).expect("body is json")
}

/// Reads a response body as raw bytes.
pub async fn bytes_body(response: axum::response::Response) -> Vec<u8> {
    use http_body_util::BodyExt;
    response
        .into_body()
        .collect()
        .await
        .expect("body collects")
        .to_bytes()
        .to_vec()
}
