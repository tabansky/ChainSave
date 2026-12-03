import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;

import '../sync/sync_crypto.dart';

/// Pairing handshake primitives: authenticated probes, session key and SAS.
class PairingCrypto {
  PairingCrypto(this.crypto);

  static const probeDomain = 'psm/v1/pairing-probe';
  static const sessionDomain = 'psm/v1/pairing-session';
  static const sasDomain = 'psm/v1/pairing-sas';

  final SyncCrypto crypto;

  /// Generates an X25519 key pair for the pairing handshake.
  ({List<int> publicKey, List<int> secretKey}) generateEphemeral() =>
      crypto.generateWrapKeyPair();

  /// Builds a probe binding [pairingId] and [role], prefixed with its nonce.
  Uint8List makeProbe({
    required String pairingId,
    required String role,
    required List<int> ownSecret,
    required List<int> peerPublic,
    List<int>? nonce,
  }) {
    final n = nonce == null
        ? crypto.sodium.randombytes.buf(crypto.sodium.crypto.box.nonceBytes)
        : _bytes(nonce);
    final cipherText = crypto.boxEasy(
      message: utf8.encode(_plaintext(pairingId, role)),
      nonce: n,
      publicKey: peerPublic,
      secretKey: ownSecret,
    );
    return Uint8List.fromList([...n, ...cipherText]);
  }

  /// Opens a peer probe, requiring it to name [pairingId] and the role
  /// opposite [role] (the role of the side that created the probe).
  Uint8List openProbe({
    required String pairingId,
    required String role,
    required List<int> ownSecret,
    required List<int> peerPublic,
    required List<int> probe,
  }) {
    try {
      final nonceBytes = crypto.sodium.crypto.box.nonceBytes;
      if (probe.length < nonceBytes) {
        throw const PairingCryptoException('Probe is too short');
      }
      final plaintext = crypto.boxOpenEasy(
        cipherText: probe.sublist(nonceBytes),
        nonce: probe.sublist(0, nonceBytes),
        publicKey: peerPublic,
        secretKey: ownSecret,
      );
      final expected = _plaintext(pairingId, _peerRole(role));
      if (!_constantTimeEquals(plaintext, utf8.encode(expected))) {
        throw const PairingCryptoException('Probe does not match the pairing');
      }
      return plaintext;
    } on PairingCryptoException {
      rethrow;
    } catch (error) {
      throw PairingCryptoException('Probe validation failed', error);
    }
  }

  /// Derives the 32-byte session key from both probes.
  List<int> sessionKey({
    required String pairingId,
    required List<int> sourceProbe,
    required List<int> targetProbe,
  }) => _digest(sessionDomain, pairingId, sourceProbe, targetProbe);

  /// Derives a six-digit short authentication string from both probes.
  String sas({
    required String pairingId,
    required List<int> sourceProbe,
    required List<int> targetProbe,
  }) {
    final digest = _digest(sasDomain, pairingId, sourceProbe, targetProbe);
    final value =
        ((digest[0] << 24) |
            (digest[1] << 16) |
            (digest[2] << 8) |
            digest[3]) %
        1000000;
    final digits = value.toString().padLeft(6, '0');
    return '${digits.substring(0, 3)} ${digits.substring(3)}';
  }

  static String _plaintext(String pairingId, String role) =>
      '$probeDomain\n$role\n$pairingId';

  static String _peerRole(String role) => switch (role) {
    'source' => 'target',
    'target' => 'source',
    _ => throw PairingCryptoException('Unknown pairing role: $role'),
  };

  static List<int> _digest(
    String domain,
    String pairingId,
    List<int> sourceProbe,
    List<int> targetProbe,
  ) => sha256
      .convert([
        ...utf8.encode('$domain\n$pairingId'),
        ...sourceProbe,
        ...targetProbe,
      ])
      .bytes;

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static Uint8List _bytes(List<int> value) =>
      value is Uint8List ? value : Uint8List.fromList(value);
}

class PairingCryptoException implements Exception {
  const PairingCryptoException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => 'PairingCryptoException: $message';
}
