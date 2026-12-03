import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'identity.dart';
import 'sync_crypto.dart';

const relayDeviceHeader = 'X-PSM-Device';
const relayTimestampHeader = 'X-PSM-Timestamp';
const relayNonceHeader = 'X-PSM-Nonce';
const relaySignatureHeader = 'X-PSM-Signature';

/// Canonical string signed for a relay request. The Rust relay must match it.
String relayAuthMessage({
  required String method,
  required Uri requestUri,
  required List<int> body,
  required int timestamp,
  required String nonce,
}) {
  final pathAndQuery = requestUri.hasQuery
      ? '${requestUri.path}?${requestUri.query}'
      : requestUri.path;
  return '$method\n$pathAndQuery\n${sha256.convert(body)}\n$timestamp\n$nonce';
}

/// Builds the authentication headers for a relay request.
Map<String, String> buildRelayAuthHeaders({
  required IdentityState identity,
  required SyncCrypto crypto,
  required String method,
  required Uri requestUri,
  required List<int> body,
  DateTime? now,
  List<int>? nonceBytes,
}) {
  final timestamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
  final nonce = _hex(nonceBytes ?? crypto.sodium.randombytes.buf(16));
  final message = relayAuthMessage(
    method: method,
    requestUri: requestUri,
    body: body,
    timestamp: timestamp,
    nonce: nonce,
  );
  final signature = crypto.sign(
    seed: identity.deviceSignSeed,
    message: utf8.encode(message),
  );
  return {
    relayDeviceHeader: identity.deviceId,
    relayTimestampHeader: '$timestamp',
    relayNonceHeader: nonce,
    relaySignatureHeader: base64Encode(signature),
  };
}

String _hex(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
