import 'dart:io';

import 'package:drift/native.dart';
import 'package:favourites/core/crypto/key_manager.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';

const _key =
    '000102030405060708090a0b0c0d0e0f'
    '101112131415161718191a1b1c1d1e1f';

class MemorySecretStore implements SecretStore {
  final _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}

/// SQLite3MultipleCiphers refuses PRAGMA key on in-memory databases, so widget
/// tests use a throwaway encrypted file. The database runs in-process because
/// `openEncryptedDatabase`'s background isolate never completes inside the
/// fake-async zone of `testWidgets`.
Future<AppDatabase> createTestDatabase() async {
  final dir = Directory.systemTemp.createTempSync('fav_widget_');
  addTearDown(() => dir.deleteSync(recursive: true));
  final db = AppDatabase(
    NativeDatabase(
      File('${dir.path}/app.db'),
      setup: (raw) => raw.execute('PRAGMA key = "x\'$_key\'";'),
    ),
  );
  await db.customSelect('SELECT 1').getSingle();
  addTearDown(db.close);
  return db;
}

Future<void> seedWidgetData(AppDatabase db) async {
  final clock = HlcClock(deviceId: 'test-device');
  final chats = ChatRepository(db, clock);
  final items = ItemRepository(db, clock);
  final dev = await chats.create('Development');
  await chats.create('Learning');
  await chats.create('Ideas');
  await chats.create('Shopping');
  await items.add(
    chatId: dev.id,
    text: 'SQLite + Drift for the local core. Encrypt with sqlite3mc.',
    tags: ['db'],
  );
}
