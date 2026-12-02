import 'dart:io';
import 'dart:typed_data';

import 'package:favourites/core/db/open_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

const _key = '000102030405060708090a0b0c0d0e0f'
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
  });
}
