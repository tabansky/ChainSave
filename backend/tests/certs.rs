mod common;

use backend::certs::{CertError, DeviceCert, verify_cert_chain};
use ed25519_dalek::SigningKey;
use serde_json::json;

fn owner_pub(seed: [u8; 32]) -> Vec<u8> {
    SigningKey::from_bytes(&seed)
        .verifying_key()
        .to_bytes()
        .to_vec()
}

#[sqlx::test(migrations = "./migrations")]
async fn owner_signed_cert_verifies(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let cert = common::make_cert("space-1", "device-a", None, owner_seed, true);
    common::insert_space(&pool, "space-1", &owner_pub(owner_seed)).await;
    let parsed = DeviceCert::from_json(&cert).unwrap();
    verify_cert_chain(&pool, "space-1", &owner_pub(owner_seed), &parsed)
        .await
        .unwrap();
}

#[sqlx::test(migrations = "./migrations")]
async fn three_device_chain_verifies(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let a_seed = [8u8; 32];
    let b_seed = [9u8; 32];
    common::insert_space(&pool, "space-1", &owner_pub(owner_seed)).await;
    let a = common::make_cert("space-1", "device-a", None, owner_seed, true);
    common::insert_device_with_cert(&pool, "space-1", "device-a", &owner_pub(a_seed), &a).await;
    let b = common::make_cert("space-1", "device-b", Some("device-a"), a_seed, true);
    common::insert_device_with_cert(&pool, "space-1", "device-b", &owner_pub(b_seed), &b).await;
    let c = common::make_cert("space-1", "device-c", Some("device-b"), b_seed, true);
    let parsed = DeviceCert::from_json(&c).unwrap();
    verify_cert_chain(&pool, "space-1", &owner_pub(owner_seed), &parsed)
        .await
        .unwrap();
}

#[sqlx::test(migrations = "./migrations")]
async fn revoked_or_non_admin_issuer_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let a_seed = [8u8; 32];
    common::insert_space(&pool, "space-1", &owner_pub(owner_seed)).await;
    let a = common::make_cert("space-1", "device-a", None, owner_seed, false);
    common::insert_device_with_cert(&pool, "space-1", "device-a", &owner_pub(a_seed), &a).await;
    let b = common::make_cert("space-1", "device-b", Some("device-a"), a_seed, true);
    let parsed = DeviceCert::from_json(&b).unwrap();
    assert!(matches!(
        verify_cert_chain(&pool, "space-1", &owner_pub(owner_seed), &parsed).await,
        Err(CertError::IssuerNotAdmin)
    ));
}

#[sqlx::test(migrations = "./migrations")]
async fn revoked_issuer_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let a_seed = [8u8; 32];
    common::insert_space(&pool, "space-1", &owner_pub(owner_seed)).await;
    let a = common::make_cert("space-1", "device-a", None, owner_seed, true);
    common::insert_device_with_cert(&pool, "space-1", "device-a", &owner_pub(a_seed), &a).await;
    sqlx::query("UPDATE devices SET revoked_at = now() WHERE space_id = $1 AND device_id = $2")
        .bind("space-1")
        .bind("device-a")
        .execute(&pool)
        .await
        .unwrap();
    let b = common::make_cert("space-1", "device-b", Some("device-a"), a_seed, true);
    let parsed = DeviceCert::from_json(&b).unwrap();
    assert!(matches!(
        verify_cert_chain(&pool, "space-1", &owner_pub(owner_seed), &parsed).await,
        Err(CertError::IssuerRevoked)
    ));
}

#[sqlx::test(migrations = "./migrations")]
async fn unknown_issuer_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    common::insert_space(&pool, "space-1", &owner_pub(owner_seed)).await;
    let cert = common::make_cert(
        "space-1",
        "device-b",
        Some("device-missing"),
        [8u8; 32],
        true,
    );
    let parsed = DeviceCert::from_json(&cert).unwrap();
    assert!(matches!(
        verify_cert_chain(&pool, "space-1", &owner_pub(owner_seed), &parsed).await,
        Err(CertError::IssuerNotFound)
    ));
}

#[sqlx::test(migrations = "./migrations")]
async fn cert_from_another_space_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    common::insert_space(&pool, "space-1", &owner_pub(owner_seed)).await;
    let cert = common::make_cert("space-2", "device-a", None, owner_seed, true);
    let parsed = DeviceCert::from_json(&cert).unwrap();
    assert!(matches!(
        verify_cert_chain(&pool, "space-1", &owner_pub(owner_seed), &parsed).await,
        Err(CertError::SpaceMismatch)
    ));
}

#[sqlx::test(migrations = "./migrations")]
async fn issuer_cert_from_another_space_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    let a_seed = [8u8; 32];
    common::insert_space(&pool, "space-1", &owner_pub(owner_seed)).await;
    let a = common::make_cert("space-2", "device-a", None, owner_seed, true);
    common::insert_device_with_cert(&pool, "space-1", "device-a", &owner_pub(a_seed), &a).await;
    let b = common::make_cert("space-1", "device-b", Some("device-a"), a_seed, true);
    let parsed = DeviceCert::from_json(&b).unwrap();
    assert!(matches!(
        verify_cert_chain(&pool, "space-1", &owner_pub(owner_seed), &parsed).await,
        Err(CertError::SpaceMismatch)
    ));
}

#[sqlx::test(migrations = "./migrations")]
async fn tampered_signature_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    common::insert_space(&pool, "space-1", &owner_pub(owner_seed)).await;
    let mut cert = common::make_cert("space-1", "device-a", None, owner_seed, true);
    cert["signature"] = json!(common::b64(&[0u8; 64]));
    let parsed = DeviceCert::from_json(&cert).unwrap();
    assert!(matches!(
        verify_cert_chain(&pool, "space-1", &owner_pub(owner_seed), &parsed).await,
        Err(CertError::BadSignature)
    ));
}

#[sqlx::test(migrations = "./migrations")]
async fn chain_deeper_than_eight_links_is_rejected(pool: sqlx::PgPool) {
    let owner_seed = [7u8; 32];
    common::insert_space(&pool, "space-1", &owner_pub(owner_seed)).await;
    let root = common::make_cert("space-1", "device-0", None, owner_seed, true);
    common::insert_device_with_cert(&pool, "space-1", "device-0", &owner_pub(owner_seed), &root)
        .await;

    let mut parent_id = "device-0".to_string();
    let mut parent_seed = owner_seed;
    for i in 1..=9u8 {
        let device_id = format!("device-{i}");
        let seed = [10u8 + i; 32];
        let cert = common::make_cert("space-1", &device_id, Some(&parent_id), parent_seed, true);
        common::insert_device_with_cert(&pool, "space-1", &device_id, &owner_pub(seed), &cert)
            .await;
        parent_id = device_id;
        parent_seed = seed;
    }

    let leaf = common::make_cert(
        "space-1",
        "device-leaf",
        Some(&parent_id),
        parent_seed,
        true,
    );
    let parsed = DeviceCert::from_json(&leaf).unwrap();
    assert!(matches!(
        verify_cert_chain(&pool, "space-1", &owner_pub(owner_seed), &parsed).await,
        Err(CertError::ChainTooDeep)
    ));
}
