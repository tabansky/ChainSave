//! Space creation and public space lookup.

use axum::Json;
use axum::extract::rejection::JsonRejection;
use axum::extract::{Path, State};
use serde::Deserialize;
use serde_json::{Value, json};
use sqlx::{Postgres, Transaction};

use crate::certs::{CertError, DeviceCert, verify_cert_chain};
use crate::error::AppError;
use crate::state::AppState;

/// `POST /v1/spaces` body.
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CreateSpace {
    space_id: String,
    owner_sign_pub: String,
    cert: Value,
}

/// Creates a space from an owner-signed root certificate, idempotently.
///
/// # Errors
///
/// Returns [`AppError::bad_request`] when the JSON body is malformed, has the
/// wrong content type, or the owner key or certificate is malformed or not an
/// owner-signed admin root certificate, [`AppError::conflict`] when the space
/// or device already exists with different keys, and [`AppError::internal`] on
/// database failure.
pub async fn create_space(
    State(state): State<AppState>,
    payload: Result<Json<CreateSpace>, JsonRejection>,
) -> Result<Json<Value>, AppError> {
    let Json(body) = payload?;
    let owner_sign_pub = hex::decode(&body.owner_sign_pub).map_err(|_| AppError::bad_request())?;
    if owner_sign_pub.len() != 32 {
        return Err(AppError::bad_request());
    }
    let cert = DeviceCert::from_json(&body.cert).map_err(|_| AppError::bad_request())?;
    if cert.space_id != body.space_id
        || cert.issuer_device_id.is_some()
        || !cert.admin
        || cert.device_id.is_empty()
    {
        return Err(AppError::bad_request());
    }
    verify_cert_chain(&state.pool, &body.space_id, &owner_sign_pub, &cert)
        .await
        .map_err(|err| match err {
            CertError::Database(_) => AppError::internal(),
            _ => AppError::bad_request(),
        })?;

    let mut tx = state.pool.begin().await.map_err(|_| AppError::internal())?;
    let inserted = sqlx::query(
        "INSERT INTO spaces (space_id, owner_sign_pub, quota_bytes) VALUES ($1, $2, $3) \
         ON CONFLICT (space_id) DO NOTHING",
    )
    .bind(&body.space_id)
    .bind(&owner_sign_pub)
    .bind(state.config.space_quota_bytes)
    .execute(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;

    if inserted.rows_affected() == 0 {
        ensure_matching_keys(&mut tx, &body.space_id, &owner_sign_pub, &cert).await?;
    } else {
        insert_device(&mut tx, &body.space_id, &cert, &body.cert).await?;
        sqlx::query("INSERT INTO device_cursors (space_id, device_id) VALUES ($1, $2)")
            .bind(&body.space_id)
            .bind(&cert.device_id)
            .execute(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;
    }
    tx.commit().await.map_err(|_| AppError::internal())?;

    Ok(Json(json!({ "spaceId": body.space_id })))
}

/// Returns the public fields of a space.
///
/// # Errors
///
/// Returns [`AppError::not_found`] when the space does not exist and
/// [`AppError::internal`] on database failure.
pub async fn get_space(
    State(state): State<AppState>,
    Path(space_id): Path<String>,
) -> Result<Json<Value>, AppError> {
    let row: Option<(Vec<u8>, i64, i64, i32)> = sqlx::query_as(
        "SELECT owner_sign_pub, epoch, head_seq, head_schema_version \
         FROM spaces WHERE space_id = $1",
    )
    .bind(&space_id)
    .fetch_optional(&state.pool)
    .await
    .map_err(|_| AppError::internal())?;
    let (owner_sign_pub, epoch, head_seq, schema_version) = row.ok_or_else(AppError::not_found)?;

    Ok(Json(json!({
        "spaceId": space_id,
        "ownerSignPub": hex::encode(owner_sign_pub),
        "epoch": epoch,
        "headSeq": head_seq,
        "schemaVersion": schema_version,
    })))
}

async fn ensure_matching_keys(
    tx: &mut Transaction<'_, Postgres>,
    space_id: &str,
    owner_sign_pub: &[u8],
    cert: &DeviceCert,
) -> Result<(), AppError> {
    let owner: Vec<u8> =
        sqlx::query_scalar("SELECT owner_sign_pub FROM spaces WHERE space_id = $1")
            .bind(space_id)
            .fetch_one(&mut **tx)
            .await
            .map_err(|_| AppError::internal())?;
    if owner != owner_sign_pub {
        return Err(AppError::conflict());
    }

    let keys: Option<(Vec<u8>, Vec<u8>)> = sqlx::query_as(
        "SELECT sign_pub, wrap_pub FROM devices WHERE space_id = $1 AND device_id = $2",
    )
    .bind(space_id)
    .bind(&cert.device_id)
    .fetch_optional(&mut **tx)
    .await
    .map_err(|_| AppError::internal())?;
    match keys {
        Some((sign_pub, wrap_pub)) if sign_pub == cert.sign_pub && wrap_pub == cert.wrap_pub => {
            Ok(())
        }
        _ => Err(AppError::conflict()),
    }
}

async fn insert_device(
    tx: &mut Transaction<'_, Postgres>,
    space_id: &str,
    cert: &DeviceCert,
    cert_json: &Value,
) -> Result<(), AppError> {
    sqlx::query(
        "INSERT INTO devices (space_id, device_id, sign_pub, wrap_pub, cert) \
         VALUES ($1, $2, $3, $4, $5)",
    )
    .bind(space_id)
    .bind(&cert.device_id)
    .bind(&cert.sign_pub)
    .bind(&cert.wrap_pub)
    .bind(cert_json)
    .execute(&mut **tx)
    .await
    .map_err(|err| match err {
        sqlx::Error::Database(db) if db.is_unique_violation() => AppError::conflict(),
        _ => AppError::internal(),
    })?;
    Ok(())
}
