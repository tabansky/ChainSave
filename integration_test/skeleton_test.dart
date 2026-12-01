import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

class _User extends QueryExecutorUser {
  _User();

  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}

const _storage = FlutterSecureStorage();
const _keyName = 'phase0.local_db_key';

Future<String> _keyFromKeyring() async {
  final existing = await _storage.read(key: _keyName);
  if (existing != null) return existing;
  final random = Random.secure();
  final key = List.generate(
    32,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  await _storage.write(key: _keyName, value: key);
  return key;
}

Future<NativeDatabase> _open(File file, String key) async {
  final db = NativeDatabase(
    file,
    enableMigrations: false,
    setup: (raw) => raw.execute('PRAGMA key = "x\'$key\'";'),
  );
  await db.ensureOpen(_User());
  return db;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('keyring key opens a Drift database with sqlite3mc + FTS5',
      (tester) async {
    final key = await _keyFromKeyring();
    final dir = Directory.systemTemp.createTempSync('phase0_drift_');
    final file = File('${dir.path}/app.db');

    final db = await _open(file, key);
    await db.runCustom(
      'CREATE TABLE items(id TEXT PRIMARY KEY, search_text TEXT)',
    );
    await db.runCustom(
      'CREATE VIRTUAL TABLE items_fts USING fts5('
      'item_id UNINDEXED, search_text, '
      "tokenize='unicode61 remove_diacritics 2')",
    );
    await db.runCustom(
      "INSERT INTO items_fts VALUES ('1', 'Flutter architecture')",
    );
    final rows = await db.runSelect(
      "SELECT item_id FROM items_fts WHERE items_fts MATCH 'flutter'",
      const [],
    );
    expect(rows.single['item_id'], '1');
    await db.close();

    final header = file.readAsBytesSync().take(16).toList();
    expect(String.fromCharCodes(header), isNot('SQLite format 3\u0000'));

    final reopened = await _open(file, key);
    final count = await reopened.runSelect(
      'SELECT count(*) AS c FROM items_fts',
      const [],
    );
    expect(count.single['c'], 1);
    await reopened.close();

    await _storage.delete(key: _keyName);
    dir.deleteSync(recursive: true);
  });
}
