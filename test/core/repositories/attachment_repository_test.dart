import 'dart:io';
import 'dart:typed_data';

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
const _sha256 =
    '00000000000000000000000000000000'
    '00000000000000000000000000000000';

void main() {
  late Directory dir;
  late AppDatabase db;
  late ChatRepository chats;
  late ItemRepository items;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('fav_att_');
    db = await openEncryptedDatabase(
      file: File('${dir.path}/app.db'),
      keyHex: _key,
    );
    final clock = HlcClock(deviceId: 'test-device');
    chats = ChatRepository(db, clock);
    items = ItemRepository(db, clock);
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test('stores blob and attachment rows in one item write', () async {
    final chat = await chats.create('Dev');
    final blob = StoredBlob(
      id: 'b1',
      fileName: 'photo.png',
      path: 'b1.bin',
      sizeBytes: 4,
      sha256: _sha256,
      key: Uint8List.fromList(List.filled(32, 1)),
    );
    final item = await items.add(
      chatId: chat.id,
      text: 'screenshot',
      attachments: [blob],
    );
    expect(item.attachments.single.fileName, 'photo.png');
    expect(item.attachments.single.blobId, 'b1');
    expect((await items.allBlobs()).single.id, 'b1');
    expect(await items.referencedBlobIds(), {'b1'});
    final meta = await db.select(db.blobMeta).getSingle();
    expect(meta.id, 'b1');
    expect(meta.sha256, _sha256);
    expect(meta.sizeBytes, 4);
    expect(meta.key, blob.key);
  });

  test('deleting the item tombstones its attachments', () async {
    final chat = await chats.create('Dev');
    final blob = StoredBlob(
      id: 'b2',
      fileName: 'a.pdf',
      path: 'b2.bin',
      sizeBytes: 1,
      sha256: _sha256,
      key: Uint8List.fromList(List.filled(32, 1)),
    );
    final item = await items.add(
      chatId: chat.id,
      text: 'x',
      attachments: [blob],
    );
    await items.delete(item.id);
    expect(await items.referencedBlobIds(), isEmpty);
  });

  test(
    'an attachment-only item is saved and searchable by file name',
    () async {
      final chat = await chats.create('Dev');
      final blob = StoredBlob(
        id: 'b3',
        fileName: 'budget.xlsx',
        path: 'b3.bin',
        sizeBytes: 8,
        sha256: _sha256,
        key: Uint8List.fromList(List.filled(32, 1)),
      );
      final item = await items.add(chatId: chat.id, attachments: [blob]);
      expect(item.text, isNull);
      expect(await items.search(chat.id, 'budget'), hasLength(1));
    },
  );
}
