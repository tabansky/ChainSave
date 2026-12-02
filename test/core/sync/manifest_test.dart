import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/storage/stored_blob.dart';
import 'package:favourites/core/sync/manifest.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_database.dart';

void main() {
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  late AppDatabase db;
  late ChatRepository chats;
  late ItemRepository items;

  setUp(() async {
    db = await createTestDatabase();
    final clock = HlcClock(deviceId: 'test-device');
    chats = ChatRepository(db, clock);
    items = ItemRepository(db, clock);
  });

  test('empty manifest matches the spec state hash vector', () {
    const manifest = SyncManifest(
      spaceId: 'space',
      epoch: 3,
      schemaVersion: 1,
      entities: [],
      blobs: [],
    );
    expect(
      manifest.stateHash(key),
      '8195d665ab321168a157e2a956b54afd93012a3888c432a97996f54daefbfc57',
    );
  });

  test('builds entity and blob entries from the local database', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      text: 'Flutter',
      tags: ['zeta', 'alpha'],
      attachments: [
        StoredBlob(
          id: 'blob-1',
          fileName: 'photo.png',
          path: 'blob-1.bin',
          sizeBytes: 3,
          sha256: 'ab' * 32,
          key: Uint8List.fromList(List.filled(32, 1)),
        ),
      ],
    );

    final manifest = await buildSyncManifest(
      db,
      spaceId: 'space',
      spaceHashKey: key,
    );

    expect(
      manifest.entities.map((e) => e.type),
      containsAll(['chat', 'item', 'attachment']),
    );
    expect(manifest.entities.any((e) => e.id == item.id), isTrue);
    expect(manifest.blobs.single.id, 'blob-1');
    expect(manifest.blobs.single.size, 3);
    expect(manifest.blobs.single.hash, 'ab' * 32);
    expect(manifest.stateHash(key), matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(
      (await buildSyncManifest(
        db,
        spaceId: 'space',
        spaceHashKey: key,
      )).stateHash(key),
      manifest.stateHash(key),
    );
  });

  test('tombstones stay in the manifest', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      text: 'temporary',
      attachments: [
        StoredBlob(
          id: 'blob-2',
          fileName: 'a.pdf',
          path: 'blob-2.bin',
          sizeBytes: 1,
          sha256: 'cd' * 32,
          key: Uint8List.fromList(List.filled(32, 2)),
        ),
      ],
    );
    await items.delete(item.id);

    final manifest = await buildSyncManifest(
      db,
      spaceId: 'space',
      spaceHashKey: key,
    );

    expect(
      manifest.entities.singleWhere((e) => e.id == item.id).deleted,
      isTrue,
    );
    expect(
      manifest.entities.singleWhere((e) => e.type == 'attachment').deleted,
      isTrue,
    );
  });

  test('entities and blobs are sorted deterministically', () async {
    final one = await chats.create('One');
    final two = await chats.create('Two');
    await items.add(chatId: one.id, text: 'x');
    await items.add(chatId: two.id, text: 'y');

    final manifest = await buildSyncManifest(
      db,
      spaceId: 'space',
      spaceHashKey: key,
    );

    final keys = [
      for (final entity in manifest.entities)
        '${entity.type}\u0000${entity.id}',
    ];
    expect(keys, [...keys]..sort());
    expect(
      manifest.blobs.map((b) => b.id),
      [...manifest.blobs.map((b) => b.id)]..sort(),
    );
  });

  test('a tag rename changes the item version hash', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(
      chatId: chat.id,
      text: 'Flutter',
      tags: ['alpha'],
    );
    final before = await buildSyncManifest(
      db,
      spaceId: 'space',
      spaceHashKey: key,
    );

    await (db.update(db.itemTags)..where((t) => t.itemId.equals(item.id)))
        .write(const ItemTagsCompanion(tagName: Value('Alpha')));

    final after = await buildSyncManifest(
      db,
      spaceId: 'space',
      spaceHashKey: key,
    );

    String hashOf(SyncManifest manifest) =>
        manifest.entities.singleWhere((e) => e.id == item.id).versionHash;

    expect(hashOf(after), isNot(hashOf(before)));
    expect(after.stateHash(key), isNot(before.stateHash(key)));
  });
}
