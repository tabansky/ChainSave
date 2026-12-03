//! Device certificates: parsing, canonical payload, and issuer-chain checks.

use base64::Engine as _;
use base64::engine::general_purpose::STANDARD;
use chrono::{DateTime, Utc};
use ed25519_dalek::{Signature, VerifyingKey};
use serde_json::{Value, json};
use sqlx::PgPool;

use crate::canonical::{CanonicalError, canonical_json};

/// Maximum number of issuer hops accepted while walking a certificate chain.
pub const MAX_CHAIN_DEPTH: usize = 8;

/// Why a device certificate or its chain is invalid.
#[derive(Debug, thiserror::Error)]
pub enum CertError {
    /// A required field is missing or has the wrong type.
    #[error("malformed device certificate")]
    Malformed,
    /// A public key is not 32 bytes.
    #[error("public key must be 32 bytes")]
    InvalidKeyLength,
    /// A signature is not 64 bytes.
    #[error("signature must be 64 bytes")]
    InvalidSignatureLength,
    /// The certificate belongs to a space other than the one being verified.
    #[error("certificate belongs to a different space")]
    SpaceMismatch,
    /// The issuer named by the certificate has no device row in the space.
    #[error("issuer device not found")]
    IssuerNotFound,
    /// The issuer device was revoked.
    #[error("issuer device is revoked")]
    IssuerRevoked,
    /// The issuer device is not an admin.
    #[error("issuer device is not an admin")]
    IssuerNotAdmin,
    /// The chain is longer than [`MAX_CHAIN_DEPTH`] hops.
    #[error("certificate chain is too deep")]
    ChainTooDeep,
    /// An Ed25519 signature did not verify.
    #[error("certificate signature is invalid")]
    BadSignature,
    /// The certificate payload could not be canonicalized.
    #[error(transparent)]
    Canonical(#[from] CanonicalError),
    /// Loading the issuer chain from PostgreSQL failed.
    #[error(transparent)]
    Database(#[from] sqlx::Error),
}

/// A signed statement binding a device key pair to a space and an issuer.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DeviceCert {
    /// Space the device belongs to.
    pub space_id: String,
    /// Device the certificate is issued to.
    pub device_id: String,
    /// Whether the device may issue certificates and manage the space.
    pub admin: bool,
    /// Issue time in milliseconds since the Unix epoch.
    pub issued_at: i64,
    /// Issuing device, or `None` for the owner-signed root certificate.
    pub issuer_device_id: Option<String>,
    /// Ed25519 signing public key.
    pub sign_pub: Vec<u8>,
    /// X25519 wrapping public key.
    pub wrap_pub: Vec<u8>,
    /// Ed25519 signature over the canonical payload.
    pub signature: Vec<u8>,
}

impl DeviceCert {
    /// Parses the client's camelCase JSON representation.
    ///
    /// `signPub` and `wrapPub` are hex; `signature` is standard padded base64.
    ///
    /// # Errors
    ///
    /// Returns [`CertError::Malformed`] for missing or mistyped fields and
    /// [`CertError::InvalidKeyLength`] / [`CertError::InvalidSignatureLength`]
    /// for decoded values of the wrong byte length.
    pub fn from_json(value: &Value) -> Result<Self, CertError> {
        let object = value.as_object().ok_or(CertError::Malformed)?;
        let field = |name: &str| {
            object
                .get(name)
                .and_then(Value::as_str)
                .ok_or(CertError::Malformed)
        };

        let admin = object
            .get("admin")
            .and_then(Value::as_bool)
            .ok_or(CertError::Malformed)?;
        let issued_at = object
            .get("issuedAt")
            .and_then(Value::as_i64)
            .ok_or(CertError::Malformed)?;
        let issuer_device_id = match object.get("issuerDeviceId") {
            Some(Value::Null) => None,
            Some(Value::String(issuer)) => Some(issuer.clone()),
            _ => return Err(CertError::Malformed),
        };

        let sign_pub = decode_hex(field("signPub")?)?;
        let wrap_pub = decode_hex(field("wrapPub")?)?;
        let signature = STANDARD
            .decode(field("signature")?)
            .map_err(|_| CertError::Malformed)?;

        if sign_pub.len() != 32 || wrap_pub.len() != 32 {
            return Err(CertError::InvalidKeyLength);
        }
        if signature.len() != 64 {
            return Err(CertError::InvalidSignatureLength);
        }

        Ok(Self {
            space_id: field("spaceId")?.to_owned(),
            device_id: field("deviceId")?.to_owned(),
            admin,
            issued_at,
            issuer_device_id,
            sign_pub,
            wrap_pub,
            signature,
        })
    }
}

/// Builds the signed portion of a certificate, excluding `signature`.
pub fn cert_payload(cert: &DeviceCert) -> Value {
    json!({
        "spaceId": cert.space_id,
        "deviceId": cert.device_id,
        "admin": cert.admin,
        "issuedAt": cert.issued_at,
        "issuerDeviceId": cert.issuer_device_id,
        "signPub": hex::encode(&cert.sign_pub),
        "wrapPub": hex::encode(&cert.wrap_pub),
    })
}

/// Verifies `cert` and every issuer up to the owner-signed root.
///
/// Each intermediate issuer must exist in `space_id`, be a non-revoked admin,
/// and its stored `sign_pub` must have signed the child certificate.
///
/// # Errors
///
/// Returns a [`CertError`] when the certificate is malformed, belongs to
/// another space, has an invalid signature, has a missing/revoked/non-admin
/// issuer, or the chain is deeper than [`MAX_CHAIN_DEPTH`].
pub async fn verify_cert_chain(
    pool: &PgPool,
    space_id: &str,
    owner_sign_pub: &[u8],
    cert: &DeviceCert,
) -> Result<(), CertError> {
    if cert.space_id != space_id {
        return Err(CertError::SpaceMismatch);
    }
    let owner_key = verifying_key(owner_sign_pub)?;

    let mut current = cert.clone();
    let mut depth = 0;
    loop {
        validate_lengths(&current)?;
        let payload = canonical_json(&cert_payload(&current))?;
        let sig = signature(&current.signature)?;

        let Some(issuer_id) = current.issuer_device_id.clone() else {
            return owner_key
                .verify_strict(payload.as_bytes(), &sig)
                .map_err(|_| CertError::BadSignature);
        };

        if depth >= MAX_CHAIN_DEPTH {
            return Err(CertError::ChainTooDeep);
        }
        depth += 1;

        let (sign_pub, cert_json, revoked_at) =
            fetch_issuer_row(pool, space_id, &issuer_id).await?;
        if revoked_at.is_some() {
            return Err(CertError::IssuerRevoked);
        }
        let issuer_cert = DeviceCert::from_json(&cert_json)?;
        if issuer_cert.space_id != space_id {
            return Err(CertError::SpaceMismatch);
        }
        if issuer_cert.device_id != issuer_id {
            return Err(CertError::Malformed);
        }
        if !issuer_cert.admin {
            return Err(CertError::IssuerNotAdmin);
        }
        let issuer_key = verifying_key(&sign_pub)?;
        issuer_key
            .verify_strict(payload.as_bytes(), &sig)
            .map_err(|_| CertError::BadSignature)?;

        current = issuer_cert;
    }
}

fn decode_hex(value: &str) -> Result<Vec<u8>, CertError> {
    hex::decode(value).map_err(|_| CertError::Malformed)
}

fn validate_lengths(cert: &DeviceCert) -> Result<(), CertError> {
    if cert.sign_pub.len() != 32 || cert.wrap_pub.len() != 32 {
        return Err(CertError::InvalidKeyLength);
    }
    if cert.signature.len() != 64 {
        return Err(CertError::InvalidSignatureLength);
    }
    Ok(())
}

fn verifying_key(bytes: &[u8]) -> Result<VerifyingKey, CertError> {
    let key: [u8; 32] = bytes.try_into().map_err(|_| CertError::InvalidKeyLength)?;
    VerifyingKey::from_bytes(&key).map_err(|_| CertError::InvalidKeyLength)
}

fn signature(bytes: &[u8]) -> Result<Signature, CertError> {
    let bytes: [u8; 64] = bytes
        .try_into()
        .map_err(|_| CertError::InvalidSignatureLength)?;
    Ok(Signature::from_bytes(&bytes))
}

async fn fetch_issuer_row(
    pool: &PgPool,
    space_id: &str,
    issuer_id: &str,
) -> Result<(Vec<u8>, Value, Option<DateTime<Utc>>), CertError> {
    sqlx::query_as::<_, (Vec<u8>, Value, Option<DateTime<Utc>>)>(
        "SELECT sign_pub, cert, revoked_at FROM devices WHERE space_id = $1 AND device_id = $2",
    )
    .bind(space_id)
    .bind(issuer_id)
    .fetch_optional(pool)
    .await?
    .ok_or(CertError::IssuerNotFound)
}
