//! In-memory fixed-window rate limiting for pairing endpoints.

use std::collections::HashMap;
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::time::{Duration, Instant};

use crate::error::AppError;

#[derive(Debug, Clone)]
struct Window {
    start: Instant,
    count: u32,
}

/// Fixed-window counter keyed by an arbitrary string.
#[derive(Debug, Clone)]
pub struct RateLimiter {
    windows: Arc<Mutex<HashMap<String, Window>>>,
    limit: u32,
    window: Duration,
}

impl RateLimiter {
    /// Builds a limiter whose [`RateLimiter::check`] uses `limit` per `window`.
    pub fn new(limit: u32, window: Duration) -> Self {
        Self {
            windows: Arc::new(Mutex::new(HashMap::new())),
            limit,
            window,
        }
    }

    /// Records one event for `key` and rejects it once the limit is reached.
    ///
    /// # Errors
    ///
    /// Returns [`AppError::too_many_requests`] when `key` is at the limit.
    pub fn check(&self, key: &str) -> Result<(), AppError> {
        if self.record(key, self.limit, self.window) {
            Ok(())
        } else {
            Err(AppError::too_many_requests())
        }
    }

    /// Records an event and returns `false` when `key` is already at `limit`.
    ///
    /// A window starts on the first event and resets after `window`.
    pub fn record(&self, key: &str, limit: u32, window: Duration) -> bool {
        let mut windows = self.lock();
        let now = Instant::now();
        prune(&mut windows, now, window);
        let entry = windows.entry(key.to_owned()).or_insert(Window {
            start: now,
            count: 0,
        });
        if now.saturating_duration_since(entry.start) >= window {
            entry.start = now;
            entry.count = 0;
        }
        if entry.count >= limit {
            return false;
        }
        entry.count = entry.count.saturating_add(1);
        true
    }

    /// Reports whether `key` is at `limit` in the current window.
    pub fn is_limited(&self, key: &str, limit: u32, window: Duration) -> bool {
        let now = Instant::now();
        let mut windows = self.lock();
        prune(&mut windows, now, window);
        windows.get(key).is_some_and(|entry| entry.count >= limit)
    }

    /// Clears the counter for `key`.
    pub fn reset(&self, key: &str) {
        self.lock().remove(key);
    }

    fn lock(&self) -> MutexGuard<'_, HashMap<String, Window>> {
        self.windows.lock().unwrap_or_else(PoisonError::into_inner)
    }
}

/// Drops every window that ended at least `window` ago.
fn prune(windows: &mut HashMap<String, Window>, now: Instant, window: Duration) {
    windows.retain(|_, entry| now.saturating_duration_since(entry.start) < window);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn check_stops_at_the_limit_and_reset_reopens_it() {
        let limiter = RateLimiter::new(2, Duration::from_secs(60));

        assert!(limiter.check("key").is_ok());
        assert!(limiter.check("key").is_ok());
        assert!(limiter.check("key").is_err());

        limiter.reset("key");
        assert!(limiter.check("key").is_ok());
    }

    #[test]
    fn expired_windows_are_pruned_from_the_map() {
        let window = Duration::from_millis(10);
        let limiter = RateLimiter::new(1, window);

        assert!(limiter.check("stale-a").is_ok());
        assert!(limiter.check("stale-b").is_ok());
        std::thread::sleep(Duration::from_millis(20));

        assert!(limiter.check("fresh").is_ok());
        let windows = limiter.lock();
        assert_eq!(windows.len(), 1);
        assert!(windows.contains_key("fresh"));
    }

    #[test]
    fn record_and_is_limited_share_one_window() {
        let limiter = RateLimiter::new(1, Duration::from_secs(60));
        let window = Duration::from_secs(60);

        assert!(limiter.record("key", 2, window));
        assert!(!limiter.is_limited("key", 2, window));
        assert!(limiter.record("key", 2, window));
        assert!(limiter.is_limited("key", 2, window));
        assert!(!limiter.record("key", 2, window));
    }
}
