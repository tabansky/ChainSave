import 'dart:io';

import 'package:drift/drift.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/db/open_database.dart';
import 'package:flutter_test/flutter_test.dart';

const _key = '000102030405060708090a0b0c0d0e0f'
    '101112131415161718191a1b1c1d1e1f';

void main() {
  late Directory tempDir;

  setUp(() => tempDir = Directory.systemTemp.createTempSync('fav_db_'));
  tearDown(() => tempDir.deleteSync(recursive: true));

  // SQLite3MultipleCiphers refuses PRAGMA key on in-memory databases, so every
  // test uses an encrypted file.
  Future<AppDatabase> open([String keyHex = _key]) => openEncryptedDatabase(
        file: File('${tempDir.path}/app.db'),
        keyHex: keyHex,
      );

  test('first open seeds spaceId and Saved chat', () async {
    final db = await open();
    final space = await db.select(db.spaceConfigs).getSingle();
    expect(space.spaceId, isNotEmpty);
    final saved = await (db.select(db.chats)
          ..where((t) => t.isSaved.equals(true)))
        .getSingle();
    expect(saved.name, 'Saved');
    expect(saved.createdAt, 0);
    await db.close();
  });

  test('reopening does not reseed', () async {
    final first = await open();
    final spaceId = (await first.select(first.spaceConfigs).getSingle()).spaceId;
    await first.close();

    final second = await open();
    expect((await second.select(second.spaceConfigs).getSingle()).spaceId,
        spaceId);
    expect(await second.select(second.chats).get(), hasLength(1));
    await second.close();
  });

  test('items_fts is created and searchable', () async {
    final db = await open();
    await db.customStatement(
      "INSERT INTO items_fts(item_id, search_text) VALUES ('i1', 'Flutter Café')",
    );
    final rows = await db
        .customSelect("SELECT item_id FROM items_fts WHERE items_fts MATCH 'cafe'")
        .get();
    expect(rows.single.read<String>('item_id'), 'i1');
    await db.close();
  });

  test('foreign keys reject an orphan item', () async {
    final db = await open();
    await expectLater(
      db.customStatement(
        "INSERT INTO items (id, chat_id, text, search_text, hlc, field_hlc, "
        "deleted, created_at, updated_at) VALUES "
        "('i1', 'missing', NULL, '', '0000000000001-000000-d', '{}', 0, 0, 0)",
      ),
      throwsA(predicate((e) => '$e'.contains('FOREIGN KEY constraint failed'))),
    );
    await db.close();
  });

  test('space_configs only allows the seed row', () async {
    final db = await open();
    await expectLater(
      db.into(db.spaceConfigs).insert(
            SpaceConfigsCompanion.insert(id: const Value(2), spaceId: 'other'),
          ),
      throwsA(predicate((e) => '$e'.contains('CHECK constraint failed'))),
    );
    await db.close();
  });

  test('schema exposes recovery bundles and key envelopes', () async {
    final db = await open();
    expect(db.schemaVersion, 4);

    await db.into(db.recoveryBundles).insert(
          RecoveryBundlesCompanion.insert(
            spaceId: 'space-1',
            ciphertext: Uint8List.fromList([1, 2, 3]),
            updatedAt: 42,
          ),
        );
    final bundle = await db.select(db.recoveryBundles).getSingle();
    expect(bundle.spaceId, 'space-1');
    expect(bundle.version, 1);
    expect(bundle.ciphertext, Uint8List.fromList([1, 2, 3]));
    expect(bundle.updatedAt, 42);

    await db.into(db.keyEnvelopes).insert(
          KeyEnvelopesCompanion.insert(
            spaceId: 'space-1',
            epoch: 0,
            deviceId: 'device-a',
            envelope: Uint8List.fromList([4, 5]),
          ),
        );
    await db.into(db.keyEnvelopes).insert(
          KeyEnvelopesCompanion.insert(
            spaceId: 'space-1',
            epoch: 1,
            deviceId: 'device-a',
            envelope: Uint8List.fromList([6]),
          ),
        );
    expect(await db.select(db.keyEnvelopes).get(), hasLength(2));
    await db.close();
  });

  test('schema v4 exposes settings and link previews', () async {
    final db = await open();
    expect(db.schemaVersion, 4);
    await db.into(db.appSettingRows).insert(
          AppSettingRowsCompanion.insert(key: 'language', value: 'ru'),
        );
    expect((await db.select(db.appSettingRows).getSingle()).value, 'ru');

    final saved = await (db.select(db.chats)
          ..where((t) => t.isSaved.equals(true)))
        .getSingle();
    await db.into(db.items).insert(ItemsCompanion.insert(
          id: 'i1',
          chatId: saved.id,
          hlc: '0000000000001-000000-d',
          createdAt: 0,
          updatedAt: 0,
        ));
    await db.into(db.linkPreviews).insert(
          LinkPreviewsCompanion.insert(itemId: 'i1', fetchedAt: 42),
        );
    expect((await db.select(db.linkPreviews).getSingle()).itemId, 'i1');
    await db.close();
  });

  test('spec indexes exist', () async {
    final db = await open();
    final rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    expect(rows.map((r) => r.read<String>('name')), containsAll(const [
      'idx_items_chat_created',
      'idx_attachments_item',
      'idx_item_tags_normalized',
      'idx_chats_name_normalized',
      'idx_blobs_path',
      'idx_blobs_pinned',
      'idx_sync_dirty_type',
    ]));
    await db.close();
  });

  test('wrong key does not overwrite the file', () async {
    final file = File('${tempDir.path}/app.db');
    final good = await openEncryptedDatabase(file: file, keyHex: _key);
    await good.customStatement("INSERT INTO chats (id, name, name_normalized, is_saved, hlc, field_hlc, deleted, created_at, updated_at) VALUES ('x', 'X', 'x', 0, '0000000000001-000000-d', '{}', 0, 0, 0)");
    await good.close();
    expect(
      String.fromCharCodes(file.readAsBytesSync().take(16)),
      isNot('SQLite format 3\u0000'),
    );

    await expectLater(
      openEncryptedDatabase(file: file, keyHex: 'ff' * 32),
      throwsA(isA<DatabaseUnreadableException>()),
    );
    expect(file.existsSync(), isTrue);
    final reopened = await openEncryptedDatabase(file: file, keyHex: _key);
    final chats = await reopened.select(reopened.chats).get();
    expect(chats.any((c) => c.id == 'x'), isTrue);
    await reopened.close();
  });
}
