import 'dart:io';

import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/db/open_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';

const _key = '000102030405060708090a0b0c0d0e0f'
    '101112131415161718191a1b1c1d1e1f';

Future<Set<String>> _dirtyTypes(AppDatabase db) async {
  final rows = await db.select(db.syncDirty).get();
  return rows.map((d) => '${d.entityType}:${d.entityId}').toSet();
}

void main() {
  late Directory tempDir;
  late AppDatabase db;
  late ChatRepository repo;
  late ItemRepository items;

  // SQLite3MultipleCiphers refuses PRAGMA key on in-memory databases, so every
  // test uses an encrypted file.
  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('fav_chat_repo_');
    db = await openEncryptedDatabase(
      file: File('${tempDir.path}/app.db'),
      keyHex: _key,
    );
    final clock = HlcClock(deviceId: 'test-device');
    repo = ChatRepository(db, clock);
    items = ItemRepository(db, clock);
  });

  tearDown(() async {
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test('creates, renames and tombstones a chat', () async {
    final chat = await repo.create('Development');
    expect((await repo.all()).map((c) => c.name), contains('Development'));
    await repo.rename(chat.id, 'Dev');
    expect((await repo.all()).map((c) => c.name), contains('Dev'));
    await repo.delete(chat.id);
    expect((await repo.all()).map((c) => c.id), isNot(contains(chat.id)));
  });

  test('chat create, rename and delete enqueue every affected entity', () async {
    final chat = await repo.create('Dev');
    final item = await items.add(chatId: chat.id, text: 'x');
    await db.delete(db.syncDirty).go();
    await repo.rename(chat.id, 'Dev 2');
    expect(await _dirtyTypes(db), contains('chat:${chat.id}'));
    await db.delete(db.syncDirty).go();
    await repo.delete(chat.id);
    expect(
      await _dirtyTypes(db),
      containsAll(['chat:${chat.id}', 'item:${item.id}']),
    );
  });
}
