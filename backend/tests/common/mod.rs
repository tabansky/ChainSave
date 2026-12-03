//! Shared integration-test helpers. Grows as the backend gains routes.

#![allow(dead_code)]

use std::sync::Arc;

use axum::Router;
use backend::config::Config;
use backend::state::AppState;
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
