import 'dart:io';
import 'dart:typed_data';

import 'package:favourites/core/db/open_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

const _key =
    '000102030405060708090a0b0c0d0e0f'
    '101112131415161718191a1b1c1d1e1f';

void main() {
  test('schema v1 gains blob_meta and backfills existing blobs', () async {
    final dir = Directory.systemTemp.createTempSync('fav_migration_');
    final file = File('${dir.path}/app.db');
    final raw = sqlite3.open(file.path);
    raw.execute('PRAGMA key = "x\'$_key\'";');
    raw.execute('''
      CREATE TABLE blobs (
        id TEXT PRIMARY KEY,
        path TEXT NOT NULL,
        size_bytes INTEGER NOT NULL,
        sha256 TEXT NOT NULL,
        key BLOB NOT NULL,
        pinned INTEGER NOT NULL DEFAULT 0,
        origin_device_id TEXT,
        last_access INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    raw.execute(
      'INSERT INTO blobs '
      '(id, path, size_bytes, sha256, key, pinned, origin_device_id, '
      'last_access, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        'b1',
        'b1.bin',
        4,
        'ab' * 32,
        Uint8List.fromList(List.filled(32, 7)),
        1,
        'device-a',
        0,
        1,
      ],
    );
    raw.execute('''
      CREATE TABLE space_configs (
        id INTEGER NOT NULL CHECK (id = 1) PRIMARY KEY,
        space_id TEXT NOT NULL,
        primary_relay_url TEXT,
        descriptor_epoch INTEGER NOT NULL DEFAULT 0,
        descriptor_json TEXT
      )
    ''');
    raw.execute(
      "INSERT INTO space_configs (id, space_id, descriptor_epoch) "
      "VALUES (1, 'space-v1', 0)",
    );
    raw.execute('PRAGMA user_version = 1;');
    raw.close();

    final db = await openEncryptedDatabase(file: file, keyHex: _key);
    addTearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    final meta = await db.select(db.blobMeta).getSingle();
    expect(meta.id, 'b1');
    expect(meta.sha256, 'ab' * 32);
    expect(meta.sizeBytes, 4);
    expect(meta.originDeviceId, 'device-a');
    expect(meta.key, Uint8List.fromList(List.filled(32, 7)));
    expect(await db.select(db.blobs).get(), hasLength(1));

    final space = await db.select(db.spaceConfigs).getSingle();
    expect(space.spaceId, 'space-v1');
    expect(space.ownerSignPub, isNull);
    final names =
        (await db
                .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'table'",
                )
                .get())
            .map((r) => r.read<String>('name'));
    expect(names, containsAll(['recovery_bundles', 'key_envelopes']));
  });

  test('schema v2 gains owner_sign_pub and identity tables', () async {
    final dir = Directory.systemTemp.createTempSync('fav_migration_');
    final file = File('${dir.path}/app.db');
    final raw = sqlite3.open(file.path);
    raw.execute('PRAGMA key = "x\'$_key\'";');
    raw.execute('''
      CREATE TABLE space_configs (
        id INTEGER NOT NULL CHECK (id = 1) PRIMARY KEY,
        space_id TEXT NOT NULL,
        primary_relay_url TEXT,
        descriptor_epoch INTEGER NOT NULL DEFAULT 0,
        descriptor_json TEXT
      )
    ''');
    raw.execute(
      "INSERT INTO space_configs (id, space_id, descriptor_epoch) "
      "VALUES (1, 'space-v2', 0)",
    );
    raw.execute('PRAGMA user_version = 2;');
    raw.close();

    final db = await openEncryptedDatabase(file: file, keyHex: _key);
    addTearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    final space = await db.select(db.spaceConfigs).getSingle();
    expect(space.spaceId, 'space-v2');
    expect(space.ownerSignPub, isNull);
    final names =
        (await db
                .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'table'",
                )
                .get())
            .map((r) => r.read<String>('name'));
    expect(names, containsAll(['recovery_bundles', 'key_envelopes']));
  });

  test('schema v3 gains settings and link previews', () async {
    final dir = Directory.systemTemp.createTempSync('fav_migration_');
    final file = File('${dir.path}/app.db');
    final raw = sqlite3.open(file.path);
    raw.execute('PRAGMA key = "x\'$_key\'";');
    raw.execute('''
      CREATE TABLE chats (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        name_normalized TEXT NOT NULL,
        is_saved INTEGER NOT NULL DEFAULT 0,
        hlc TEXT NOT NULL,
        field_hlc TEXT NOT NULL DEFAULT '{}',
        deleted INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    raw.execute('''
      CREATE TABLE items (
        id TEXT PRIMARY KEY,
        chat_id TEXT NOT NULL REFERENCES chats(id),
        text TEXT,
        url TEXT,
        title TEXT,
        description TEXT,
        domain TEXT,
        metadata_json TEXT,
        search_text TEXT NOT NULL DEFAULT '',
        hlc TEXT NOT NULL,
        field_hlc TEXT NOT NULL DEFAULT '{}',
        deleted INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    raw.execute('''
      CREATE TABLE attachments (
        id TEXT PRIMARY KEY,
        item_id TEXT NOT NULL REFERENCES items(id),
        kind TEXT NOT NULL,
        file_name TEXT NOT NULL,
        mime_type TEXT,
        size_bytes INTEGER NOT NULL,
        blob_id TEXT NOT NULL,
        width INTEGER,
        height INTEGER,
        duration_ms INTEGER,
        hlc TEXT NOT NULL,
        deleted INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    raw.execute('''
      CREATE TABLE space_configs (
        id INTEGER NOT NULL CHECK (id = 1) PRIMARY KEY,
        space_id TEXT NOT NULL,
        primary_relay_url TEXT,
        descriptor_epoch INTEGER NOT NULL DEFAULT 0,
        descriptor_json TEXT,
        owner_sign_pub TEXT
      )
    ''');
    raw.execute(
      "INSERT INTO space_configs (id, space_id, descriptor_epoch) "
      "VALUES (1, 'space-v3', 0)",
    );
    raw.execute(
      'INSERT INTO chats '
      '(id, name, name_normalized, hlc, created_at, updated_at) '
      "VALUES ('c1', 'Kept chat', 'kept chat', 'hlc-1', 1, 1)",
    );
    raw.execute(
      'INSERT INTO items '
      '(id, chat_id, text, hlc, created_at, updated_at) '
      "VALUES ('i1', 'c1', 'Kept item', 'hlc-2', 2, 2)",
    );
    raw.execute(
      'INSERT INTO attachments '
      '(id, item_id, kind, file_name, size_bytes, blob_id, hlc, created_at) '
      "VALUES ('a1', 'i1', 'file', 'note.txt', 4, 'b1', 'hlc-3', 3)",
    );
    raw.execute('PRAGMA user_version = 3;');
    raw.close();

    final db = await openEncryptedDatabase(file: file, keyHex: _key);
    addTearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    final space = await db.select(db.spaceConfigs).getSingle();
    expect(space.spaceId, 'space-v3');
    final names =
        (await db
                .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'table'",
                )
                .get())
            .map((r) => r.read<String>('name'));
    expect(names, containsAll(['app_settings', 'link_previews']));

    expect((await db.select(db.chats).getSingle()).name, 'Kept chat');
    expect((await db.select(db.items).getSingle()).itemText, 'Kept item');
    expect((await db.select(db.attachments).getSingle()).fileName, 'note.txt');
  });
}
