import 'package:favourites/core/crypto/key_manager.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStore implements SecretStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _ThrowingStorage extends FlutterSecureStorage {
  const _ThrowingStorage();

  Never _fail() =>
      throw PlatformException(code: 'unavailable', message: 'boom');

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => _fail();

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => _fail();

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => _fail();
}

void main() {
  test('creates one 32-byte hex key and reuses it', () async {
    final manager = KeyManager(store: _MemoryStore());
    final first = await manager.localDbKeyHex();
    final second = await manager.localDbKeyHex();
    expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(second, first);
  });

  test('device id is stable and valid UUIDv7', () async {
    final manager = KeyManager(store: _MemoryStore());
    final first = await manager.deviceId();
    expect(first, await manager.deviceId());
    expect(first, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-7')));
  });

  test('rejects a malformed key already in the keyring', () async {
    final store = _MemoryStore();
    store.values['favourites.local_db_key'] = 'abc';
    final manager = KeyManager(store: store);
    expect(manager.localDbKeyHex(), throwsStateError);
  });

  test('bytes and strings round-trip through the keyring', () async {
    final manager = KeyManager(store: _MemoryStore());
    await manager.writeBytes('k', [0, 1, 255]);
    expect(await manager.readBytes('k'), [0, 1, 255]);
    await manager.writeString('s', 'hello');
    expect(await manager.readString('s'), 'hello');
    await manager.deleteKey('k');
    expect(await manager.readBytes('k'), isNull);
  });

  test('ensureBytes creates one stable key of the requested length', () async {
    final manager = KeyManager(store: _MemoryStore());
    final first = await manager.ensureBytes('k', 32);
    final second = await manager.ensureBytes('k', 32);
    expect(first, hasLength(32));
    expect(second, first);
    await expectLater(manager.ensureBytes('k', 16), throwsStateError);
  });

  test('rejects malformed hex already in the keyring', () async {
    final store = _MemoryStore();
    store.values['k'] = 'abc';
    await expectLater(KeyManager(store: store).readBytes('k'), throwsStateError);
  });

  group('SecureStorageSecretStore maps PlatformException', () {
    final store = SecureStorageSecretStore(const _ThrowingStorage());

    Matcher throwsKeyringUnavailable() => throwsA(
          isA<KeyringUnavailableException>().having(
            (e) => e.message,
            'message',
            'boom',
          ),
        );

    test(
      'read',
      () => expectLater(store.read('k'), throwsKeyringUnavailable()),
    );
    test(
      'write',
      () => expectLater(store.write('k', 'v'), throwsKeyringUnavailable()),
    );
    test(
      'delete',
      () => expectLater(store.delete('k'), throwsKeyringUnavailable()),
    );
  });
}
