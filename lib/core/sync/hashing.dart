import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'canonical_json.dart';

/// HMAC-SHA256 with the domain separation from spec §7.8.
String entityVersionHash({
  required List<int> spaceHashKey,
  required String type,
  required Map<String, Object?> payload,
}) => _hmac(spaceHashKey, 'psm/v1/entity:$type\n', canonicalJson(payload));

String manifestStateHash({
  required List<int> spaceHashKey,
  required Map<String, Object?> state,
}) => _hmac(spaceHashKey, 'psm/v1/manifest\n', canonicalJson(state));

String _hmac(List<int> key, String domain, String body) {
  if (key.length != 32) {
    throw ArgumentError.value(key, 'spaceHashKey', 'must be 32 bytes');
  }
  return Hmac(
    sha256,
    key,
  ).convert([...utf8.encode(domain), ...utf8.encode(body)]).toString();
}
