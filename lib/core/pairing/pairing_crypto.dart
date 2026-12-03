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

  static const _keyBytes = 32;

  final SyncCrypto crypto;

  /// Generates an X25519 key pair for the pairing handshake.
  ({List<int> publicKey, List<int> secretKey}) generateEphemeral() =>
      crypto.generateWrapKeyPair();

  /// Builds a probe binding [pairingId], [role] and this side's [seed] and
  /// device keys, prefixed with its nonce.
  Uint8List makeProbe({
    required String pairingId,
    required String role,
    required List<int> seed,
    required List<int> deviceSignPub,
    required List<int> deviceWrapPub,
    required List<int> ownSecret,
    required List<int> peerPublic,
    List<int>? nonce,
  }) {
    _requireKey(seed, 'seed');
    _requireKey(deviceSignPub, 'deviceSignPub');
    _requireKey(deviceWrapPub, 'deviceWrapPub');
    final n = nonce == null
        ? crypto.sodium.randombytes.buf(crypto.sodium.crypto.box.nonceBytes)
        : _bytes(nonce);
    final cipherText = crypto.boxEasy(
      message: utf8.encode(
        _plaintext(pairingId, role, seed, deviceSignPub, deviceWrapPub),
      ),
      nonce: n,
      publicKey: peerPublic,
      secretKey: ownSecret,
    );
    return Uint8List.fromList([...n, ...cipherText]);
  }

  /// Opens a peer probe, requiring it to name [pairingId] and the role
  /// opposite [role] (the role of the side that created the probe).
  ({List<int> seed, List<int> deviceSignPub, List<int> deviceWrapPub})
  openProbe({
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
      final lines = utf8.decode(plaintext).split('\n');
      if (lines.length != 6 || lines[0] != probeDomain) {
        throw const PairingCryptoException('Probe does not match the pairing');
      }
      if (lines[1] != _peerRole(role) || lines[2] != pairingId) {
        throw const PairingCryptoException('Probe does not match the pairing');
      }
      final seed = _requireKey(_decodeHex(lines[3]), 'seed');
      final deviceSignPub = _requireKey(_decodeHex(lines[4]), 'deviceSignPub');
      final deviceWrapPub = _requireKey(_decodeHex(lines[5]), 'deviceWrapPub');
      return (
        seed: seed,
        deviceSignPub: deviceSignPub,
        deviceWrapPub: deviceWrapPub,
      );
    } on PairingCryptoException {
      rethrow;
    } catch (error) {
      throw PairingCryptoException('Probe validation failed', error);
    }
  }

  /// Derives the 32-byte session key from both random seeds.
  List<int> sessionKey({
    required String pairingId,
    required List<int> sourceSeed,
    required List<int> targetSeed,
  }) => _digest(sessionDomain, pairingId, sourceSeed, targetSeed);

  /// Derives a six-digit short authentication string from both seeds.
  String sas({
    required String pairingId,
    required List<int> sourceSeed,
    required List<int> targetSeed,
  }) {
    final digest = _digest(sasDomain, pairingId, sourceSeed, targetSeed);
    final value =
        ((digest[0] << 24) | (digest[1] << 16) | (digest[2] << 8) | digest[3]) %
        1000000;
    final digits = value.toString().padLeft(6, '0');
    return '${digits.substring(0, 3)} ${digits.substring(3)}';
  }

  static String _plaintext(
    String pairingId,
    String role,
    List<int> seed,
    List<int> deviceSignPub,
    List<int> deviceWrapPub,
  ) =>
      '$probeDomain\n$role\n$pairingId\n${_hex(seed)}\n'
      '${_hex(deviceSignPub)}\n${_hex(deviceWrapPub)}';

  static String _peerRole(String role) => switch (role) {
    'source' => 'target',
    'target' => 'source',
    _ => throw PairingCryptoException('Unknown pairing role: $role'),
  };

  static List<int> _digest(
    String domain,
    String pairingId,
    List<int> sourceSeed,
    List<int> targetSeed,
  ) => sha256.convert([
    ...utf8.encode('$domain\n$pairingId'),
    ...sourceSeed,
    ...targetSeed,
  ]).bytes;

  static List<int> _requireKey(List<int> value, String name) {
    if (value.length != _keyBytes) {
      throw PairingCryptoException('$name must be $_keyBytes bytes');
    }
    return value;
  }

  static String _hex(List<int> bytes) =>
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  static List<int> _decodeHex(String hex) {
    if (hex.length.isOdd) {
      throw const PairingCryptoException('Probe key is not valid hex');
    }
    final out = Uint8List(hex.length ~/ 2);
    for (var index = 0; index < hex.length; index += 2) {
      final byte = int.tryParse(hex.substring(index, index + 2), radix: 16);
      if (byte == null) {
        throw const PairingCryptoException('Probe key is not valid hex');
      }
      out[index ~/ 2] = byte;
    }
    return out;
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
