use std::net::SocketAddr;
use std::sync::Arc;
use std::time::Duration;

use anyhow::Context;
use backend::app;
use backend::config::Config;
use backend::rate_limit::RateLimiter;
use backend::state::AppState;
use sqlx::postgres::PgPoolOptions;
use tokio::net::TcpListener;
use tracing_subscriber::EnvFilter;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("info")),
        )
        .init();

    let config = Config::from_env()?;
    let database_url = std::env::var("DATABASE_URL").context("DATABASE_URL must be set")?;
    let pool = PgPoolOptions::new()
        .max_connections(10)
        .connect(&database_url)
        .await
        .context("connect to PostgreSQL")?;

    sqlx::migrate!("./migrations")
        .run(&pool)
        .await
        .context("run migrations")?;

    let listener = TcpListener::bind(&config.bind_addr)
        .await
        .with_context(|| format!("bind {}", config.bind_addr))?;
    tracing::info!(addr = %config.bind_addr, "listening");

    let rate_limiter = RateLimiter::new(
        config.pairing_create_limit,
        Duration::from_secs(u64::try_from(config.pairing_rate_window_seconds).unwrap_or_default()),
    );
    let state = AppState {
        pool,
        config: Arc::new(config),
        rate_limiter,
    };
    spawn_cleanup_loop(state.pool.clone());
    axum::serve(
        listener,
        app(state).into_make_service_with_connect_info::<SocketAddr>(),
    )
    .await
    .context("serve")
}

/// Sweeps expired nonces, sessions, and provisional devices every 5 minutes.
fn spawn_cleanup_loop(pool: sqlx::PgPool) {
    tokio::spawn(async move {
        let mut interval = tokio::time::interval(Duration::from_secs(5 * 60));
        interval.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);
        loop {
            interval.tick().await;
            match backend::cleanup::cleanup_once(&pool).await {
                Ok(stats) => tracing::debug!(?stats, "cleanup sweep"),
                Err(err) => tracing::error!(?err, "cleanup sweep failed"),
            }
        }
    });
}
