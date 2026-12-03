//! In-memory fixed-window rate limiting for pairing endpoints.

use std::collections::HashMap;
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::time::{Duration, Instant};

#[derive(Debug, Clone)]
struct Window {
    start: Instant,
    count: u32,
}

/// Fixed-window counter keyed by an arbitrary string.
#[derive(Debug, Clone, Default)]
pub struct RateLimiter {
    windows: Arc<Mutex<HashMap<String, Window>>>,
}

impl RateLimiter {
    pub fn new() -> Self {
        Self::default()
    }

    /// Records an event and returns `false` when `key` is already at `limit`.
    ///
    /// A window starts on the first event and resets after `window`.
    pub fn record(&self, key: &str, limit: u32, window: Duration) -> bool {
        let mut windows = self.lock();
        let now = Instant::now();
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
        let expired = windows
            .get(key)
            .is_some_and(|entry| now.saturating_duration_since(entry.start) >= window);
        if expired {
            windows.remove(key);
            return false;
        }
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn record_stops_at_the_limit_and_reset_reopens_it() {
        let limiter = RateLimiter::new();
        let window = Duration::from_secs(60);

        assert!(limiter.record("key", 2, window));
        assert!(limiter.record("key", 2, window));
        assert!(!limiter.record("key", 2, window));
        assert!(limiter.is_limited("key", 2, window));

        limiter.reset("key");
        assert!(!limiter.is_limited("key", 2, window));
        assert!(limiter.record("key", 2, window));
    }
}
