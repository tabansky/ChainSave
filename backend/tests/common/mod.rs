//! Shared integration-test helpers. Grows as the backend gains routes.

#![allow(dead_code)]

use std::sync::Arc;

use axum::Router;
use backend::canonical::canonical_json;
use backend::certs::{DeviceCert, cert_payload};
use backend::config::Config;
use backend::state::AppState;
use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use ed25519_dalek::{Signer, SigningKey};
use serde_json::json;
use sqlx::PgPool;

pub fn test_state(pool: PgPool) -> AppState {
    AppState {
        pool,
        config: Arc::new(Config::default()),
    }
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

pub fn b64(bytes: &[u8]) -> String {
    STANDARD.encode(bytes)
}

/// Builds a client-format cert signed by `issuer_seed` over its canonical payload.
pub fn make_cert(
    space_id: &str,
    device_id: &str,
    issuer_id: Option<&str>,
    issuer_seed: [u8; 32],
    admin: bool,
) -> serde_json::Value {
    let key = SigningKey::from_bytes(&issuer_seed);
    let sign_pub = key.verifying_key().to_bytes().to_vec();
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
