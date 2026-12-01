import 'dart:io';

import 'package:favourites/core/capture/attachment_picker.dart';
import 'package:favourites/core/crypto/key_manager.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/models/item.dart';
import 'package:favourites/core/settings/storage_limits.dart';
import 'package:favourites/core/storage/blob_store.dart';
import 'package:favourites/core/store/app_store.dart';
import 'package:favourites/core/store/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';

void main() {
  late Directory dir;
  late AppDatabase db;
  late BlobStore store;
  late ProviderContainer container;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('fav_store_');
    db = await createTestDatabase();
    await seedWidgetData(db);
    store = BlobStore(
      root: Directory('${dir.path}/blobs'),
      limits: const StorageLimits(),
      sodium: await SodiumInit.init(),
    );
    container = ProviderContainer.test(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        keyManagerProvider.overrideWithValue(
          KeyManager(store: MemorySecretStore()),
        ),
        blobStoreProvider.overrideWith((ref) async => store),
      ],
    );
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<AppStore> open() async {
    await container.read(appStoreProvider.future);
    return container.read(appStoreProvider.notifier);
  }

  Future<String> addFile(AppStore app, String chatId) async {
    final source = File('${dir.path}/note.txt')
      ..writeAsStringSync('hello');
    await app.addItem(
      chatId: chatId,
      text: 'screenshot',
      attachments: [
        PickedAttachment(
          fileName: 'note.txt',
          path: source.path,
          sizeBytes: 5,
          kind: AttachmentKind.file,
        ),
      ],
    );
    final items = (await container.read(appStoreProvider.future))
        .itemsFor(chatId);
    return items.firstWhere((item) => item.attachments.isNotEmpty).id;
  }

  test('deleting an item collects its unreferenced blob', () async {
    final app = await open();
    final chatId = (await container.read(appStoreProvider.future)).chats
        .firstWhere((c) => c.name == 'Development')
        .id;

    final itemId = await addFile(app, chatId);
    expect(await store.blobIdsOnDisk(), hasLength(1));

    await app.deleteItem(itemId);

    expect(await store.blobIdsOnDisk(), isEmpty);
    expect(await db.select(db.blobs).get(), isEmpty);
  });

  test('build drops orphan files and temps but keeps referenced blobs', () async {
    final blobs = Directory('${dir.path}/blobs')..createSync(recursive: true);
    File('${blobs.path}/orphan.bin').writeAsBytesSync([1]);
    File('${blobs.path}/stale.tmp').writeAsBytesSync([2]);

    final app = await open();
    final chatId = (await container.read(appStoreProvider.future)).chats
        .firstWhere((c) => c.name == 'Development')
        .id;
    await addFile(app, chatId);

    await app.gcBlobs();

    expect(File('${blobs.path}/orphan.bin').existsSync(), isFalse);
    expect(File('${blobs.path}/stale.tmp').existsSync(), isFalse);
    expect(await store.blobIdsOnDisk(), hasLength(1));
    expect(await db.select(db.blobs).get(), hasLength(1));
  });
}
