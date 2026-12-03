//! Canonical JSON matching the client's `psm/v1` encoding.
//!
//! Object keys are sorted, no whitespace is emitted, strings keep their UTF-8
//! bytes, and only integers that survive an IEEE-754 double round trip are
//! accepted.

use serde_json::{Number, Value};

/// Largest integer magnitude a JSON number may have under `psm/v1`.
pub const MAX_SAFE_INTEGER: i64 = 9_007_199_254_740_991;

/// Why a value cannot be encoded as canonical JSON.
#[derive(Debug, thiserror::Error)]
pub enum CanonicalError {
    /// Floating point numbers are not part of the canonical encoding.
    #[error("canonical json does not allow floating point numbers")]
    FloatNotAllowed,
    /// The integer does not survive an IEEE-754 double round trip.
    #[error("integer is outside the safe JSON range")]
    IntegerOutOfRange,
}

/// Encodes `value` as canonical JSON.
///
/// # Errors
///
/// Returns [`CanonicalError::FloatNotAllowed`] for any non-integer number and
/// [`CanonicalError::IntegerOutOfRange`] for integers outside
/// `±`[`MAX_SAFE_INTEGER`].
pub fn canonical_json(value: &Value) -> Result<String, CanonicalError> {
    let mut out = String::new();
    write_value(&mut out, value)?;
    Ok(out)
}

fn write_value(out: &mut String, value: &Value) -> Result<(), CanonicalError> {
    match value {
        Value::Null => out.push_str("null"),
        Value::Bool(true) => out.push_str("true"),
        Value::Bool(false) => out.push_str("false"),
        Value::Number(number) => out.push_str(&write_number(number)?),
        Value::String(text) => out.push_str(&write_string(text)),
        Value::Array(items) => {
            out.push('[');
            for (index, item) in items.iter().enumerate() {
                if index > 0 {
                    out.push(',');
                }
                write_value(out, item)?;
            }
            out.push(']');
        }
        Value::Object(map) => {
            let mut entries: Vec<_> = map.iter().collect();
            entries.sort_unstable_by(|a, b| a.0.cmp(b.0));
            out.push('{');
            for (index, (key, item)) in entries.into_iter().enumerate() {
                if index > 0 {
                    out.push(',');
                }
                out.push_str(&write_string(key));
                out.push(':');
                write_value(out, item)?;
            }
            out.push('}');
        }
    }
    Ok(())
}

fn write_number(number: &Number) -> Result<String, CanonicalError> {
    if let Some(value) = number.as_i64() {
        return if (-MAX_SAFE_INTEGER..=MAX_SAFE_INTEGER).contains(&value) {
            Ok(value.to_string())
        } else {
            Err(CanonicalError::IntegerOutOfRange)
        };
    }
    if let Some(value) = number.as_u64() {
        return if value <= MAX_SAFE_INTEGER as u64 {
            Ok(value.to_string())
        } else {
            Err(CanonicalError::IntegerOutOfRange)
        };
    }
    Err(CanonicalError::FloatNotAllowed)
}

fn write_string(text: &str) -> String {
    // Serializing a `&str` cannot fail, so the impossible error is dropped.
    serde_json::to_string(text).expect("serializing a JSON string cannot fail")
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn escapes_control_characters_inside_strings() {
        assert_eq!(
            canonical_json(&json!({"text": "tab\there"})).unwrap(),
            r#"{"text":"tab\there"}"#
        );
        assert_eq!(
            canonical_json(&json!({"text": "\u{1}"})).unwrap(),
            r#"{"text":"\u0001"}"#
        );
    }
}
