import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../crypto/key_manager.dart';
import '../db/app_database.dart';
import '../db/open_database.dart';

final keyManagerProvider = Provider<KeyManager>(
  (ref) => KeyManager(store: SecureStorageSecretStore()),
);

final databaseProvider = FutureProvider<AppDatabase>((ref) async {
  final keyManager = ref.watch(keyManagerProvider);
  final dir = await getApplicationSupportDirectory();
  final db = await openEncryptedDatabase(
    file: File('${dir.path}/favourites.db'),
    keyHex: await keyManager.localDbKeyHex(),
  );
  ref.onDispose(() {
    db.close();
  });
  return db;
});
