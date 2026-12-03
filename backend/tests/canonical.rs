use backend::canonical::canonical_json;
use serde_json::json;

#[test]
fn matches_client_vectors() {
    assert_eq!(
        canonical_json(&json!({"b": 2, "a": 1})).unwrap(),
        r#"{"a":1,"b":2}"#
    );
    assert_eq!(
        canonical_json(&json!({"text": "Привет 😀"})).unwrap(),
        r#"{"text":"Привет 😀"}"#
    );
    assert_eq!(
        canonical_json(&json!({"a": null, "b": true, "c": false})).unwrap(),
        r#"{"a":null,"b":true,"c":false}"#
    );
    assert_eq!(
        canonical_json(&json!({"text": "line\n\"quoted\""})).unwrap(),
        r#"{"text":"line\n\"quoted\""}"#
    );
}

#[test]
fn preserves_array_order_and_accepts_safe_integer_bounds() {
    assert_eq!(
        canonical_json(&json!({"z": [3, 1, {"b": 2, "a": 1}]})).unwrap(),
        r#"{"z":[3,1,{"a":1,"b":2}]}"#
    );
    assert_eq!(
        canonical_json(&json!(9007199254740991i64)).unwrap(),
        "9007199254740991"
    );
    assert_eq!(
        canonical_json(&json!(-9007199254740991i64)).unwrap(),
        "-9007199254740991"
    );
}

#[test]
fn rejects_floats_and_out_of_range_integers() {
    assert!(canonical_json(&json!(1.5)).is_err());
    assert!(canonical_json(&json!(9007199254740992i64)).is_err());
    assert!(canonical_json(&json!(-9007199254740992i64)).is_err());
}
