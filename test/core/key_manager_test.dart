import 'package:favourites/core/crypto/key_manager.dart';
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
}
