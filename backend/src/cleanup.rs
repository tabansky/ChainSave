//! Expired nonce, session, and provisional-device cleanup.

use sqlx::PgPool;
use uuid::Uuid;

use crate::error::AppError;

/// Counts removed by one [`cleanup_once`] sweep.
#[derive(Debug, Default, Clone, Copy, PartialEq, Eq)]
pub struct CleanupStats {
    /// Expired pairing sessions deleted.
    pub expired_sessions: u64,
    /// Provisional target devices deleted along with their sessions.
    pub removed_devices: u64,
    /// Expired authentication nonces deleted.
    pub removed_nonces: u64,
}

type ExpiredSession = (
    Uuid,
    String,
    Option<String>,
    Option<String>,
    Option<serde_json::Value>,
);

/// Deletes expired nonces, sessions, and provisional target devices.
///
/// Completed sessions are deleted only once expired; their devices survive the
/// sweep because they are no longer provisional.
///
/// # Errors
///
/// Returns [`AppError::internal`] on database failure.
pub async fn cleanup_once(pool: &PgPool) -> Result<CleanupStats, AppError> {
    let mut stats = CleanupStats::default();
    let mut tx = pool.begin().await.map_err(|_| AppError::internal())?;

    stats.removed_nonces = sqlx::query("DELETE FROM request_nonces WHERE expires_at <= now()")
        .execute(&mut *tx)
        .await
        .map_err(|_| AppError::internal())?
        .rows_affected();

    let sessions: Vec<ExpiredSession> = sqlx::query_as(
        "SELECT pairing_id, state, space_id, target_device_id, target_cert \
         FROM pairing_sessions WHERE expires_at <= now() FOR UPDATE SKIP LOCKED",
    )
    .fetch_all(&mut *tx)
    .await
    .map_err(|_| AppError::internal())?;

    for (pairing_id, state_name, space_id, target_device_id, target_cert) in &sessions {
        // Only an authorized session owns a provisional device; `target_device_id`
        // alone can name a device that was already registered by someone else.
        if state_name != "complete"
            && target_cert.is_some()
            && let (Some(space_id), Some(device_id)) = (space_id, target_device_id)
        {
            // Bind the row to this session: a newer session may have
            // re-registered the same device id and must keep its rows.
            let removed = sqlx::query(
                "DELETE FROM devices \
                 WHERE space_id = $1 AND device_id = $2 AND provisional_session_id = $3",
            )
            .bind(space_id)
            .bind(device_id)
            .bind(pairing_id)
            .execute(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?
            .rows_affected();
            stats.removed_devices += removed;
            if removed == 1 {
                sqlx::query("DELETE FROM key_envelopes WHERE space_id = $1 AND device_id = $2")
                    .bind(space_id)
                    .bind(device_id)
                    .execute(&mut *tx)
                    .await
                    .map_err(|_| AppError::internal())?;
                sqlx::query("DELETE FROM device_cursors WHERE space_id = $1 AND device_id = $2")
                    .bind(space_id)
                    .bind(device_id)
                    .execute(&mut *tx)
                    .await
                    .map_err(|_| AppError::internal())?;
            }
        }

        // Snapshot chunks cascade from the session row.
        sqlx::query("DELETE FROM pairing_sessions WHERE pairing_id = $1")
            .bind(pairing_id)
            .execute(&mut *tx)
            .await
            .map_err(|_| AppError::internal())?;
        stats.expired_sessions += 1;
    }

    tx.commit().await.map_err(|_| AppError::internal())?;
    Ok(stats)
}
