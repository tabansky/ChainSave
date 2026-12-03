//! Runtime configuration, read from the environment once at startup.

use anyhow::{Result, anyhow};

/// Service configuration. Defaults match the wire contract in the design spec.
#[derive(Debug, Clone)]
pub struct Config {
    pub bind_addr: String,
    pub request_skew_seconds: i64,
    pub nonce_ttl_seconds: i64,
    pub change_max_bytes: usize,
    pub space_quota_bytes: i64,
    pub pairing_code_ttl_seconds: i64,
    pub pairing_session_ttl_seconds: i64,
    pub snapshot_chunk_bytes: usize,
    pub snapshot_max_bytes: i64,
    pub pairing_create_limit: u32,
    pub pairing_join_failed_limit: u32,
    pub pairing_rate_window_seconds: i64,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            bind_addr: "0.0.0.0:8080".to_string(),
            request_skew_seconds: 300,
            nonce_ttl_seconds: 600,
            change_max_bytes: 16_777_216,
            space_quota_bytes: 1_073_741_824,
            pairing_code_ttl_seconds: 600,
            pairing_session_ttl_seconds: 3600,
            snapshot_chunk_bytes: 1_048_576,
            snapshot_max_bytes: 536_870_912,
            pairing_create_limit: 30,
            pairing_join_failed_limit: 20,
            pairing_rate_window_seconds: 60,
        }
    }
}

impl Config {
    /// Reads every setting from the environment, falling back to [`Config::default`].
    ///
    /// # Errors
    ///
    /// Returns an error when a present variable cannot be parsed as its type.
    pub fn from_env() -> Result<Self> {
        let defaults = Self::default();
        Ok(Self {
            bind_addr: parse_env("BIND_ADDR", defaults.bind_addr)?,
            request_skew_seconds: parse_env("REQUEST_SKEW_SECONDS", defaults.request_skew_seconds)?,
            nonce_ttl_seconds: parse_env("NONCE_TTL_SECONDS", defaults.nonce_ttl_seconds)?,
            change_max_bytes: parse_env("CHANGE_MAX_BYTES", defaults.change_max_bytes)?,
            space_quota_bytes: parse_env("SPACE_QUOTA_BYTES", defaults.space_quota_bytes)?,
            pairing_code_ttl_seconds: parse_env(
                "PAIRING_CODE_TTL_SECONDS",
                defaults.pairing_code_ttl_seconds,
            )?,
            pairing_session_ttl_seconds: parse_env(
                "PAIRING_SESSION_TTL_SECONDS",
                defaults.pairing_session_ttl_seconds,
            )?,
            snapshot_chunk_bytes: parse_env("SNAPSHOT_CHUNK_BYTES", defaults.snapshot_chunk_bytes)?,
            snapshot_max_bytes: parse_env("SNAPSHOT_MAX_BYTES", defaults.snapshot_max_bytes)?,
            pairing_create_limit: parse_env("PAIRING_CREATE_LIMIT", defaults.pairing_create_limit)?,
            pairing_join_failed_limit: parse_env(
                "PAIRING_JOIN_FAILED_LIMIT",
                defaults.pairing_join_failed_limit,
            )?,
            pairing_rate_window_seconds: parse_env(
                "PAIRING_RATE_WINDOW_SECONDS",
                defaults.pairing_rate_window_seconds,
            )?,
        })
    }
}

fn parse_env<T>(key: &str, default: T) -> Result<T>
where
    T: std::str::FromStr,
    T::Err: std::fmt::Display,
{
    match std::env::var(key) {
        Ok(raw) => raw.parse().map_err(|err| anyhow!("{key}: {err}")),
        Err(std::env::VarError::NotPresent) => Ok(default),
        Err(err) => Err(anyhow!("{key}: {err}")),
    }
}
