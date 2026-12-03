import 'dart:convert';
import 'dart:typed_data';

import 'package:sodium/sodium.dart';

/// Cryptography for the sync protocol: KDF, AEAD, Ed25519 and sealed boxes.
class SyncCrypto {
  SyncCrypto(this.sodium);

  static const manifestContext = 'psmmanif';
  static const entityContext = 'psmentty';
  static const recoveryContext = 'psmrecov';

  static const changeSetDomain = 'psm/v1/change-set';
  static const manifestDomain = 'psm/v1/manifest';
  static const recoveryDomain = 'psm/v1/recovery-bundle';
  static const keyEnvelopeDomain = 'psm/v1/key-envelope';

  static String entityDomain(String type) => 'psm/v1/entity:$type';

  static const _keyBytes = 32;
  static const _contextBytes = 8;

  final Sodium sodium;

  /// Derives a subkey with `crypto_kdf_derive_from_key`.
  List<int> deriveSubkey({
    required List<int> masterKey,
    required String context,
    int subkeyId = 1,
    int length = 32,
  }) {
    _requireLength(masterKey, _keyBytes, 'masterKey');
    if (utf8.encode(context).length != _contextBytes) {
      throw SyncCryptoException(
        'context must be $_contextBytes bytes, got ${utf8.encode(context).length}',
      );
    }
    final master = SecureKey.fromList(sodium, _bytes(masterKey));
    try {
      final subkey = sodium.crypto.kdf.deriveFromKey(
        masterKey: master,
        context: context,
        subkeyId: BigInt.from(subkeyId),
        subkeyLen: length,
      );
      try {
        return subkey.extractBytes();
      } finally {
        subkey.dispose();
      }
    } on SyncCryptoException {
      rethrow;
    } catch (error) {
      throw SyncCryptoException('Key derivation failed', error);
    } finally {
      master.dispose();
    }
  }

  /// Encrypts [plaintext] with XChaCha20-Poly1305, prefixing the random nonce.
  Uint8List seal({
    required List<int> key,
    required List<int> plaintext,
    required String domain,
  }) {
    _requireLength(key, _keyBytes, 'key');
    final aead = sodium.crypto.aeadXChaCha20Poly1305IETF;
    final nonce = sodium.randombytes.buf(aead.nonceBytes);
    final secureKey = SecureKey.fromList(sodium, _bytes(key));
    try {
      final ciphertext = aead.encrypt(
        message: _bytes(plaintext),
        nonce: nonce,
        key: secureKey,
        additionalData: _bytes(utf8.encode(domain)),
      );
      return Uint8List.fromList([...nonce, ...ciphertext]);
    } catch (error) {
      throw SyncCryptoException('Encryption failed', error);
    } finally {
      secureKey.dispose();
    }
  }

  /// Decrypts a nonce-prefixed payload from [seal].
  Uint8List open({
    required List<int> key,
    required List<int> sealed,
    required String domain,
  }) {
    _requireLength(key, _keyBytes, 'key');
    final aead = sodium.crypto.aeadXChaCha20Poly1305IETF;
    if (sealed.length < aead.nonceBytes + aead.aBytes) {
      throw SyncCryptoException('Sealed payload is too short');
    }
    final nonce = Uint8List.fromList(sealed.sublist(0, aead.nonceBytes));
    final ciphertext = Uint8List.fromList(sealed.sublist(aead.nonceBytes));
    final secureKey = SecureKey.fromList(sodium, _bytes(key));
    try {
      return aead.decrypt(
        cipherText: ciphertext,
        nonce: nonce,
        key: secureKey,
        additionalData: _bytes(utf8.encode(domain)),
      );
    } catch (error) {
      throw SyncCryptoException('Decryption failed', error);
    } finally {
      secureKey.dispose();
    }
  }

  /// Returns the Ed25519 public key for a 32-byte [seed].
  List<int> signPublicKey(List<int> seed) {
    _requireLength(seed, _keyBytes, 'seed');
    final seedKey = SecureKey.fromList(sodium, _bytes(seed));
    try {
      final pair = sodium.crypto.sign.seedKeyPair(seedKey);
      pair.dispose();
      return pair.publicKey;
    } catch (error) {
      throw SyncCryptoException('Signing key derivation failed', error);
    } finally {
      seedKey.dispose();
    }
  }

  /// Signs [message] with the Ed25519 key derived from [seed].
  Uint8List sign({required List<int> seed, required List<int> message}) {
    _requireLength(seed, _keyBytes, 'seed');
    final seedKey = SecureKey.fromList(sodium, _bytes(seed));
    try {
      final pair = sodium.crypto.sign.seedKeyPair(seedKey);
      try {
        return sodium.crypto.sign.detached(
          message: _bytes(message),
          secretKey: pair.secretKey,
        );
      } finally {
        pair.dispose();
      }
    } catch (error) {
      throw SyncCryptoException('Signing failed', error);
    } finally {
      seedKey.dispose();
    }
  }

  /// Verifies a detached Ed25519 signature, returning false for bad input.
  bool verify({
    required List<int> publicKey,
    required List<int> message,
    required List<int> signature,
  }) {
    if (publicKey.length != _keyBytes ||
        signature.length != sodium.crypto.sign.bytes) {
      return false;
    }
    try {
      return sodium.crypto.sign.verifyDetached(
        message: _bytes(message),
        signature: _bytes(signature),
        publicKey: _bytes(publicKey),
      );
    } on SodiumException {
      return false;
    }
  }

  /// Generates an X25519 key pair for sealed key envelopes.
  ({List<int> publicKey, List<int> secretKey}) generateWrapKeyPair() {
    final pair = sodium.crypto.box.keyPair();
    try {
      return (
        publicKey: pair.publicKey,
        secretKey: pair.secretKey.extractBytes(),
      );
    } finally {
      pair.dispose();
    }
  }

  /// Encrypts [message] to [publicKey] with `crypto_box_seal`.
  Uint8List sealTo({required List<int> publicKey, required List<int> message}) {
    _requireLength(publicKey, _keyBytes, 'publicKey');
    try {
      return sodium.crypto.box.seal(
        message: _bytes(message),
        publicKey: _bytes(publicKey),
      );
    } catch (error) {
      throw SyncCryptoException('Sealing failed', error);
    }
  }

  /// Opens a message sealed with [sealTo].
  Uint8List openSealed({
    required List<int> publicKey,
    required List<int> secretKey,
    required List<int> ciphertext,
  }) {
    _requireLength(publicKey, _keyBytes, 'publicKey');
    _requireLength(secretKey, _keyBytes, 'secretKey');
    final secureKey = SecureKey.fromList(sodium, _bytes(secretKey));
    try {
      return sodium.crypto.box.sealOpen(
        cipherText: _bytes(ciphertext),
        publicKey: _bytes(publicKey),
        secretKey: secureKey,
      );
    } catch (error) {
      throw SyncCryptoException('Sealed box open failed', error);
    } finally {
      secureKey.dispose();
    }
  }

  /// Encrypts [message] to [publicKey] with `crypto_box_easy`.
  Uint8List boxEasy({
    required List<int> message,
    required List<int> nonce,
    required List<int> publicKey,
    required List<int> secretKey,
  }) {
    _requireLength(publicKey, _keyBytes, 'publicKey');
    _requireLength(secretKey, _keyBytes, 'secretKey');
    final secureKey = SecureKey.fromList(sodium, _bytes(secretKey));
    try {
      return sodium.crypto.box.easy(
        message: _bytes(message),
        nonce: _bytes(nonce),
        publicKey: _bytes(publicKey),
        secretKey: secureKey,
      );
    } catch (error) {
      throw SyncCryptoException('Box encryption failed', error);
    } finally {
      secureKey.dispose();
    }
  }

  /// Opens a message encrypted with [boxEasy].
  Uint8List boxOpenEasy({
    required List<int> cipherText,
    required List<int> nonce,
    required List<int> publicKey,
    required List<int> secretKey,
  }) {
    _requireLength(publicKey, _keyBytes, 'publicKey');
    _requireLength(secretKey, _keyBytes, 'secretKey');
    final secureKey = SecureKey.fromList(sodium, _bytes(secretKey));
    try {
      return sodium.crypto.box.openEasy(
        cipherText: _bytes(cipherText),
        nonce: _bytes(nonce),
        publicKey: _bytes(publicKey),
        secretKey: secureKey,
      );
    } catch (error) {
      throw SyncCryptoException('Box decryption failed', error);
    } finally {
      secureKey.dispose();
    }
  }

  static Uint8List _bytes(List<int> value) =>
      value is Uint8List ? value : Uint8List.fromList(value);

  static void _requireLength(List<int> value, int length, String name) {
    if (value.length != length) {
      throw SyncCryptoException(
        '$name must be $length bytes, got ${value.length}',
      );
    }
  }
}

class SyncCryptoException implements Exception {
  SyncCryptoException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => 'SyncCryptoException: $message';
}
