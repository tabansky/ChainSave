import 'dart:io';

import 'package:drift/drift.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/db/open_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/storage/stored_blob.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';

const _key = '000102030405060708090a0b0c0d0e0f'
    '101112131415161718191a1b1c1d1e1f';

StoredBlob _blob() => StoredBlob(
      id: 'blob-chat',
      fileName: 'note.txt',
      path: 'blob-chat.bin',
      sizeBytes: 1,
      sha256: 'd' * 64,
      key: Uint8List.fromList(List.filled(32, 4)),
    );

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

  test('chat create enqueues the chat', () async {
    final chat = await repo.create('Dev');
    expect(await _dirtyTypes(db), contains('chat:${chat.id}'));
  });

  test('chat delete enqueues chat, item and attachment', () async {
    final chat = await repo.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      text: 'x',
      attachments: [_blob()],
    );
    final attachment = (await db.select(db.attachments).getSingle()).id;
    await db.delete(db.syncDirty).go();
    await repo.delete(chat.id);
    expect(
      await _dirtyTypes(db),
      containsAll([
        'chat:${chat.id}',
        'item:${item.id}',
        'attachment:$attachment',
      ]),
    );
  });

  test('chat delete bumps hlc on the chat and its children', () async {
    final chat = await repo.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      text: 'x',
      attachments: [_blob()],
    );
    final attachment = (await db.select(db.attachments).getSingle()).id;
    final chatHlc = (await (db.select(
      db.chats,
    )..where((t) => t.id.equals(chat.id))).getSingle()).hlc;
    final itemHlc = (await (db.select(
      db.items,
    )..where((t) => t.id.equals(item.id))).getSingle()).hlc;
    final attachmentHlc = (await (db.select(
      db.attachments,
    )..where((t) => t.id.equals(attachment))).getSingle()).hlc;

    await repo.delete(chat.id);

    expect(
      (await (db.select(
        db.chats,
      )..where((t) => t.id.equals(chat.id))).getSingle()).hlc,
      isNot(chatHlc),
    );
    expect(
      (await (db.select(
        db.items,
      )..where((t) => t.id.equals(item.id))).getSingle()).hlc,
      isNot(itemHlc),
    );
    expect(
      (await (db.select(
        db.attachments,
      )..where((t) => t.id.equals(attachment))).getSingle()).hlc,
      isNot(attachmentHlc),
    );
  });

  test('chat delete never lowers a peer tombstone stamp', () async {
    final chat = await repo.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      text: 'x',
      attachments: [_blob()],
    );
    final attachment = (await db.select(db.attachments).getSingle()).id;
    final peerHlc = Hlc(DateTime.now().millisecondsSinceEpoch + 600000, 0, 'peer').text;
    final peerUpdatedAt = DateTime.now().millisecondsSinceEpoch + 600000;
    await (db.update(db.chats)..where((t) => t.id.equals(chat.id))).write(
      ChatsCompanion(hlc: Value(peerHlc), updatedAt: Value(peerUpdatedAt)),
    );
    await (db.update(db.items)..where((t) => t.id.equals(item.id))).write(
      ItemsCompanion(hlc: Value(peerHlc), updatedAt: Value(peerUpdatedAt)),
    );
    await (db.update(db.attachments)..where((t) => t.id.equals(attachment)))
        .write(AttachmentsCompanion(hlc: Value(peerHlc)));

    await repo.delete(chat.id);

    final chatRow = await (db.select(
      db.chats,
    )..where((t) => t.id.equals(chat.id))).getSingle();
    final itemRow = await (db.select(
      db.items,
    )..where((t) => t.id.equals(item.id))).getSingle();
    final attachmentRow = await (db.select(
      db.attachments,
    )..where((t) => t.id.equals(attachment))).getSingle();
    expect(chatRow.deleted, isTrue);
    expect(chatRow.hlc, peerHlc);
    expect(chatRow.updatedAt, peerUpdatedAt);
    expect(itemRow.deleted, isTrue);
    expect(itemRow.hlc, peerHlc);
    expect(itemRow.updatedAt, peerUpdatedAt);
    expect(attachmentRow.deleted, isTrue);
    expect(attachmentRow.hlc, peerHlc);
  });
}
