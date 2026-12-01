import 'dart:io';

import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/db/open_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';

const _key = '000102030405060708090a0b0c0d0e0f'
    '101112131415161718191a1b1c1d1e1f';

void main() {
  late Directory tempDir;
  late AppDatabase db;
  late ChatRepository repo;

  // SQLite3MultipleCiphers refuses PRAGMA key on in-memory databases, so every
  // test uses an encrypted file.
  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('fav_chat_repo_');
    db = await openEncryptedDatabase(
      file: File('${tempDir.path}/app.db'),
      keyHex: _key,
    );
    repo = ChatRepository(db, HlcClock(deviceId: 'test-device'));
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
}
