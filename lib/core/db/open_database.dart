import 'dart:io';

import 'package:drift/native.dart';

import 'app_database.dart';

class DatabaseUnreadableException implements Exception {
  DatabaseUnreadableException(this.path, this.cause);
  final String path;
  final Object cause;
  @override
  String toString() => 'Cannot open encrypted database at $path: $cause';
}

Future<AppDatabase> openEncryptedDatabase({
  required File file,
  required String keyHex,
}) async {
  final db = AppDatabase(
    NativeDatabase.createInBackground(
      file,
      setup: (raw) {
        if (raw.select('PRAGMA cipher;').isEmpty) {
          throw StateError('SQLite3MultipleCiphers is not active');
        }
        raw.execute('PRAGMA key = "x\'$keyHex\'";');
      },
    ),
  );
  try {
    await db.customSelect('SELECT count(*) FROM sqlite_master').getSingle();
  } on SqliteException catch (e) {
    await db.close();
    throw DatabaseUnreadableException(file.path, e);
  } catch (e) {
    await db.close();
    throw DatabaseUnreadableException(file.path, e);
  }
  return db;
}
