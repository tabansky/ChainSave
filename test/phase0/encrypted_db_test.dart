import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

String _hexKey(int byte) =>
    List.filled(32, byte).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  late Directory tempDir;

  setUp(() => tempDir = Directory.systemTemp.createTempSync('phase0_db_'));
  tearDown(() => tempDir.deleteSync(recursive: true));

  test('encrypted DB opens with key, FTS5 works, wrong key fails', () {
    final path = '${tempDir.path}/app.db';
    final key = _hexKey(0x11);

    final db = sqlite3.open(path);
    db.execute('PRAGMA key = "x\'$key\'";');
    db.execute('CREATE TABLE items(id TEXT PRIMARY KEY, search_text TEXT);');
    db.execute("INSERT INTO items VALUES ('1', 'Flutter architecture');");
    db.execute('CREATE VIRTUAL TABLE items_fts USING fts5('
        'item_id UNINDEXED, search_text, '
        "tokenize='unicode61 remove_diacritics 2');");
    db.execute("INSERT INTO items_fts VALUES ('1', 'Flutter architecture');");

    final rows =
        db.select("SELECT item_id FROM items_fts WHERE items_fts MATCH 'flutter';");
    expect(rows.single['item_id'], '1');
    db.close();

    final header = File(path).readAsBytesSync().take(16).toList();
    expect(String.fromCharCodes(header), isNot('SQLite format 3\u0000'),
        reason: 'DB file must not have a plaintext SQLite header');

    final wrong = sqlite3.open(path);
    wrong.execute('PRAGMA key = "x\'${_hexKey(0x22)}\'";');
    expect(() => wrong.select('SELECT count(*) FROM sqlite_master;'),
        throwsA(isA<SqliteException>()));
    wrong.close();

    final reopened = sqlite3.open(path);
    reopened.execute('PRAGMA key = "x\'$key\'";');
    expect(reopened.select('SELECT count(*) AS c FROM items;').single['c'], 1);
    reopened.close();
  });
}
