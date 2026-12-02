import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureStorageSecretStore implements SecretStore {
  SecureStorageSecretStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } on PlatformException catch (e) {
      throw KeyringUnavailableException(e.message);
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on PlatformException catch (e) {
      throw KeyringUnavailableException(e.message);
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } on PlatformException catch (e) {
      throw KeyringUnavailableException(e.message);
    }
  }
}

class KeyringUnavailableException implements Exception {
  KeyringUnavailableException(this.message);
  final String? message;
  @override
  String toString() => 'OS keyring is unavailable: ${message ?? 'unknown'}';
}

class KeyManager {
  KeyManager({required SecretStore store, Uuid? uuid})
      // ignore: prefer_initializing_formals
      : _store = store,
        _uuid = uuid ?? const Uuid();

  static const _dbKey = 'favourites.local_db_key';
  static const _deviceKey = 'favourites.device_id';

  final SecretStore _store;
  final Uuid _uuid;

  Future<String> localDbKeyHex() async {
    final existing = await _store.read(_dbKey);
    if (existing != null) {
      if (existing.length != 64) {
        throw StateError('Invalid LocalDbKey in the OS keyring');
      }
      return existing;
    }
    final random = Random.secure();
    final key = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await _store.write(_dbKey, key);
    return key;
  }

  Future<String> deviceId() async {
    final existing = await _store.read(_deviceKey);
    if (existing != null) return existing;
    final id = _uuid.v7();
    await _store.write(_deviceKey, id);
    return id;
  }

  Future<List<int>?> readBytes(String key) async {
    final hex = await _store.read(key);
    return hex == null ? null : _decodeHex(hex);
  }

  Future<void> writeBytes(String key, List<int> value) =>
      _store.write(key, _encodeHex(value));

  Future<String?> readString(String key) => _store.read(key);

  Future<void> writeString(String key, String value) =>
      _store.write(key, value);

  Future<void> deleteKey(String key) => _store.delete(key);

  Future<List<int>> ensureBytes(String key, int length) async {
    final existing = await readBytes(key);
    if (existing != null) {
      if (existing.length != length) {
        throw StateError('Invalid key length in the OS keyring');
      }
      return existing;
    }
    final random = Random.secure();
    final value = List.generate(length, (_) => random.nextInt(256));
    await writeBytes(key, value);
    return value;
  }

  static String _encodeHex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static List<int> _decodeHex(String hex) {
    if (hex.length.isOdd) {
      throw StateError('Malformed hex in the OS keyring');
    }
    return [
      for (var i = 0; i < hex.length; i += 2)
        _parseByte(hex.substring(i, i + 2)),
    ];
  }

  static int _parseByte(String hex) {
    final byte = int.tryParse(hex, radix: 16);
    if (byte == null || byte < 0 || byte > 0xff) {
      throw StateError('Malformed hex in the OS keyring');
    }
    return byte;
  }
}
