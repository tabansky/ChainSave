import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/db/open_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/storage/stored_blob.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';

const _key =
    '000102030405060708090a0b0c0d0e0f'
    '101112131415161718191a1b1c1d1e1f';

Future<Set<String>> _dirtyTypes(AppDatabase db) async {
  final rows = await db.select(db.syncDirty).get();
  return rows.map((d) => '${d.entityType}:${d.entityId}').toSet();
}

Future<Map<String, dynamic>> _fieldHlc(AppDatabase db, String itemId) async {
  final row = await (db.select(
    db.items,
  )..where((t) => t.id.equals(itemId))).getSingle();
  return jsonDecode(row.fieldHlc) as Map<String, dynamic>;
}

void main() {
  late Directory tempDir;
  late AppDatabase db;
  late ChatRepository chats;
  late ItemRepository items;

  // SQLite3MultipleCiphers refuses PRAGMA key on in-memory databases, so every
  // test uses an encrypted file.
  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('fav_item_repo_');
    db = await openEncryptedDatabase(
      file: File('${tempDir.path}/app.db'),
      keyHex: _key,
    );
    final clock = HlcClock(deviceId: 'test-device');
    chats = ChatRepository(db, clock);
    items = ItemRepository(db, clock);
  });

  tearDown(() async {
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test('stores tags and finds the item through FTS', () async {
    final chat = await chats.create('Dev');
    await items.add(
      chatId: chat.id,
      text: 'Flutter architecture',
      tags: ['flutter', 'Architecture'],
    );
    final found = await items.search(chat.id, 'flutter');
    expect(found, hasLength(1));
    expect(found.single.tags, containsAll(['flutter', 'architecture']));
  });

  test('search matches a token prefix', () async {
    final chat = await chats.create('Dev');
    await items.add(chatId: chat.id, text: 'drift database');
    expect(await items.search(chat.id, 'drif'), hasLength(1));
  });

  test('punctuation-only queries return nothing', () async {
    final chat = await chats.create('Dev');
    await items.add(chatId: chat.id, text: 'drift database');
    expect(await items.search(chat.id, '!!! ???'), isEmpty);
  });

  test('delete removes the item from search', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(chatId: chat.id, text: 'temporary note');
    await items.delete(item.id);
    expect(await items.search(chat.id, 'temporary'), isEmpty);
  });

  test('rejects an item with no text, URL or tags', () async {
    final chat = await chats.create('Dev');
    await expectLater(
      items.add(chatId: chat.id, text: '   '),
      throwsArgumentError,
    );
  });

  test('gcSnapshot returns references and blob rows in one call', () async {
    final chat = await chats.create('Dev');
    final referenced = StoredBlob(
      id: 'blob-ref',
      fileName: 'note.txt',
      path: 'blob-ref.bin',
      sizeBytes: 1,
      sha256: 'a' * 64,
      key: Uint8List.fromList(List.filled(32, 1)),
    );
    await items.add(chatId: chat.id, attachments: [referenced]);
    await db
        .into(db.blobs)
        .insert(
          BlobsCompanion.insert(
            id: 'blob-orphan',
            path: 'blob-orphan.bin',
            sizeBytes: 1,
            sha256: 'b' * 64,
            key: Uint8List.fromList(List.filled(32, 2)),
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );

    final snapshot = await items.gcSnapshot();

    expect(snapshot.referenced, {'blob-ref'});
    expect(
      snapshot.blobs.map((blob) => blob.id),
      containsAll(['blob-ref', 'blob-orphan']),
    );
  });

  test('item add and delete enqueue attachments', () async {
    final chat = await chats.create('Dev');
    final blob = StoredBlob(
      id: 'blob-att',
      fileName: 'note.txt',
      path: 'blob-att.bin',
      sizeBytes: 1,
      sha256: 'c' * 64,
      key: Uint8List.fromList(List.filled(32, 3)),
    );
    final item = await items.add(
      chatId: chat.id,
      text: 'x',
      attachments: [blob],
    );
    final attachment = (await db.select(db.attachments).getSingle()).id;
    expect(
      await _dirtyTypes(db),
      containsAll(['item:${item.id}', 'attachment:$attachment']),
    );
    await db.delete(db.syncDirty).go();
    await items.delete(item.id);
    expect(
      await _dirtyTypes(db),
      containsAll(['item:${item.id}', 'attachment:$attachment']),
    );
  });

  test('item add records field HLCs', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      text: 'x',
      url: Uri.parse('https://a.dev'),
    );
    final row = await (db.select(
      db.items,
    )..where((t) => t.id.equals(item.id))).getSingle();
    final fields = jsonDecode(row.fieldHlc) as Map;
    expect(fields.keys, containsAll(['text', 'url', 'domain']));
    expect(fields.values, everyElement(row.hlc));
  });

  test('item delete bumps its hlc', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(chatId: chat.id, text: 'x');
    final before = (await (db.select(
      db.items,
    )..where((t) => t.id.equals(item.id))).getSingle()).hlc;
    await items.delete(item.id);
    final after = (await (db.select(
      db.items,
    )..where((t) => t.id.equals(item.id))).getSingle()).hlc;
    expect(after, isNot(before));
  });

  test('deleting a missing item enqueues nothing', () async {
    await items.delete('missing-item');
    expect(await _dirtyTypes(db), isEmpty);
  });

  test('link preview metadata bumps HLC, FTS and dirty state', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      url: Uri.parse('https://example.org/a'),
    );
    await db.delete(db.syncDirty).go(); // start clean
    final changed = await items.applyLinkPreview(
      item.id,
      title: 'Preview title',
      description: 'Preview description',
    );
    expect(changed, isTrue);
    final row = await (db.select(
      db.items,
    )..where((t) => t.id.equals(item.id))).getSingle();
    expect(row.title, 'Preview title');
    expect(row.description, 'Preview description');
    final dirty = await db.select(db.syncDirty).get();
    expect(dirty.single.entityId, item.id);
    final fts = await db
        .customSelect(
          "SELECT item_id FROM items_fts WHERE items_fts MATCH 'preview'",
        )
        .get();
    expect(fts.single.read<String>('item_id'), item.id);
    final applied = await items.all(chat.id);
    expect(applied.single.imageBytes, isNull);
    await db.close();
  });

  test('unchanged preview metadata does not write', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      url: Uri.parse('https://example.org/a'),
    );
    await items.applyLinkPreview(item.id, title: 'Same');
    await db.delete(db.syncDirty).go();
    final changed = await items.applyLinkPreview(item.id, title: 'Same');
    expect(changed, isFalse);
    expect(await db.select(db.syncDirty).get(), isEmpty);
    await db.close();
  });

  test('title-only preview change leaves the description HLC alone', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      url: Uri.parse('https://example.org/a'),
    );
    await items.applyLinkPreview(
      item.id,
      title: 'First title',
      description: 'First description',
    );
    final before = await _fieldHlc(db, item.id);

    await items.applyLinkPreview(item.id, title: 'Second title');

    final after = await _fieldHlc(db, item.id);
    expect(after['title'], isNot(before['title']));
    expect(after['description'], before['description']);
  });

  test('description-only preview change leaves the title HLC alone', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      url: Uri.parse('https://example.org/a'),
    );
    await items.applyLinkPreview(
      item.id,
      title: 'First title',
      description: 'First description',
    );
    final before = await _fieldHlc(db, item.id);

    await items.applyLinkPreview(item.id, description: 'Second description');

    final after = await _fieldHlc(db, item.id);
    expect(after['description'], isNot(before['description']));
    expect(after['title'], before['title']);
  });

  test('item delete never lowers a peer tombstone stamp', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      text: 'x',
      attachments: [
        StoredBlob(
          id: 'blob-peer',
          fileName: 'note.txt',
          path: 'blob-peer.bin',
          sizeBytes: 1,
          sha256: 'e' * 64,
          key: Uint8List.fromList(List.filled(32, 5)),
        ),
      ],
    );
    final attachment = (await db.select(db.attachments).getSingle()).id;
    final peerHlc = Hlc(
      DateTime.now().millisecondsSinceEpoch + 600000,
      0,
      'peer',
    ).text;
    final peerUpdatedAt = DateTime.now().millisecondsSinceEpoch + 600000;
    await (db.update(db.items)..where((t) => t.id.equals(item.id))).write(
      ItemsCompanion(hlc: Value(peerHlc), updatedAt: Value(peerUpdatedAt)),
    );
    await (db.update(db.attachments)..where((t) => t.id.equals(attachment)))
        .write(AttachmentsCompanion(hlc: Value(peerHlc)));

    await items.delete(item.id);

    final itemRow = await (db.select(
      db.items,
    )..where((t) => t.id.equals(item.id))).getSingle();
    final attachmentRow = await (db.select(
      db.attachments,
    )..where((t) => t.id.equals(attachment))).getSingle();
    expect(itemRow.deleted, isTrue);
    expect(itemRow.hlc, peerHlc);
    expect(itemRow.updatedAt, peerUpdatedAt);
    expect(attachmentRow.deleted, isTrue);
    expect(attachmentRow.hlc, peerHlc);
  });
}
