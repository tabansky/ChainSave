import 'dart:io';
import 'dart:typed_data';

import 'package:favourites/core/capture/attachment_picker.dart';
import 'package:favourites/core/crypto/key_manager.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/models/item.dart';
import 'package:favourites/core/preview/link_preview.dart';
import 'package:favourites/core/preview/link_preview_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/settings/settings_repository.dart';
import 'package:favourites/core/settings/storage_limits.dart';
import 'package:favourites/core/storage/blob_store.dart';
import 'package:favourites/core/store/app_store.dart';
import 'package:favourites/core/store/providers.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';

class _FakeLinkPreviewService implements LinkPreviewService {
  LinkMetadata? metadata;
  int calls = 0;
  Uri? lastUrl;

  @override
  Future<LinkMetadata?> fetch(Uri url) async {
    calls++;
    lastUrl = url;
    return metadata;
  }
}

void main() {
  late Directory dir;
  late AppDatabase db;
  late BlobStore store;
  late ProviderContainer container;
  late _FakeLinkPreviewService previews;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('fav_store_');
    db = await createTestDatabase();
    await seedWidgetData(db);
    previews = _FakeLinkPreviewService()
      ..metadata = LinkMetadata(
        title: 'T',
        description: 'D',
        imageBytes: Uint8List.fromList([9]),
        imageMimeType: 'image/png',
      );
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
        linkPreviewServiceProvider.overrideWithValue(previews),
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

  String developmentChatId() => container
      .read(appStoreProvider)
      .requireValue
      .chats
      .firstWhere((chat) => chat.name == 'Development')
      .id;

  Item? storedItem(String chatId, String itemId) {
    for (final item
        in container.read(appStoreProvider).requireValue.itemsFor(chatId)) {
      if (item.id == itemId) return item;
    }
    return null;
  }

  Future<void> waitFor(bool Function() condition) async {
    for (var i = 0; i < 200; i++) {
      if (condition()) return;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('condition not met');
  }

  Future<String> addFile(AppStore app, String chatId) async {
    final source = File('${dir.path}/note.txt')..writeAsStringSync('hello');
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

  test(
    'build drops orphan files and temps but keeps referenced blobs',
    () async {
      final blobs = Directory('${dir.path}/blobs')..createSync(recursive: true);
      File('${blobs.path}/orphan.bin').writeAsBytesSync([1]);
      File('${blobs.path}/stale.tmp').writeAsBytesSync([2]);

      final app = await open();
      expect(File('${blobs.path}/orphan.bin').existsSync(), isFalse);
      expect(File('${blobs.path}/stale.tmp').existsSync(), isFalse);

      final chatId = (await container.read(appStoreProvider.future)).chats
          .firstWhere((c) => c.name == 'Development')
          .id;
      await addFile(app, chatId);

      await app.gcBlobs();

      expect(await store.blobIdsOnDisk(), hasLength(1));
      expect(await db.select(db.blobs).get(), hasLength(1));
    },
  );

  test(
    'disk-only blob survives GC unless the orphan sweep is requested',
    () async {
      final app = await open();
      final blobs = Directory('${dir.path}/blobs')..createSync(recursive: true);
      final orphan = File('${blobs.path}/orphan.bin')..writeAsBytesSync([1]);

      await app.gcBlobs();
      expect(orphan.existsSync(), isTrue);

      await app.gcBlobs(sweepOrphanFiles: true);
      expect(orphan.existsSync(), isFalse);
    },
  );

  test('deleting a chat collects its attachment blobs', () async {
    final app = await open();
    final chat = await app.createChat('Temp');
    await addFile(app, chat.id);
    final items = ItemRepository(db, HlcClock(deviceId: 'test-device'));
    expect(await items.referencedBlobIds(), hasLength(1));
    expect(await store.blobIdsOnDisk(), hasLength(1));

    await app.deleteChat(chat.id);

    expect(await items.referencedBlobIds(), isEmpty);
    expect(await store.blobIdsOnDisk(), isEmpty);
    expect(await db.select(db.blobs).get(), isEmpty);
  });

  test('addItem with an unknown chat removes the imported blob', () async {
    final app = await open();
    final source = File('${dir.path}/ghost.txt')..writeAsStringSync('ghost');

    await expectLater(
      app.addItem(
        chatId: 'missing-chat',
        text: 'ghost',
        attachments: [
          PickedAttachment(
            fileName: 'ghost.txt',
            path: source.path,
            sizeBytes: 5,
            kind: AttachmentKind.file,
          ),
        ],
      ),
      throwsA(anything),
    );

    expect(await store.blobIdsOnDisk(), isEmpty);
    expect(await db.select(db.blobs).get(), isEmpty);
  });

  test('addItem fetches metadata and caches the thumbnail', () async {
    final app = await open();
    final chatId = developmentChatId();
    final created = await app.addItem(
      chatId: chatId,
      url: Uri.parse('https://example.org/a'),
    );
    await waitFor(() => storedItem(chatId, created.id)?.imageBytes != null);
    final item = storedItem(chatId, created.id)!;

    expect(item.title, 'T');
    expect(item.description, 'D');
    expect(item.imageBytes, [9]);
    expect(item.imageMimeType, 'image/png');
    expect(previews.calls, 1);
    expect(previews.lastUrl, Uri.parse('https://example.org/a'));
  });

  test(
    'a metadata refresh without an image keeps the cached thumbnail',
    () async {
      final app = await open();
      final chatId = developmentChatId();
      final created = await app.addItem(
        chatId: chatId,
        url: Uri.parse('https://example.org/a'),
      );
      await waitFor(() => storedItem(chatId, created.id)?.imageBytes != null);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      previews.metadata = const LinkMetadata(
        title: 'New title',
        description: 'New description',
      );
      expect(await app.refreshLinkPreview(created.id), isTrue);

      final item = storedItem(chatId, created.id)!;
      expect(item.title, 'New title');
      expect(item.imageBytes, [9]);
      expect(item.imageMimeType, 'image/png');
    },
  );

  test('previews disabled skips fetching and leaves metadata empty', () async {
    await AppSettingsRepository(db).setLinkPreviews(false);
    final app = await open();
    final chatId = developmentChatId();
    final created = await app.addItem(
      chatId: chatId,
      url: Uri.parse('https://example.org/a'),
    );
    await waitFor(() => storedItem(chatId, created.id) != null);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(previews.calls, 0);
    expect(storedItem(chatId, created.id)!.title, isNull);
    expect(storedItem(chatId, created.id)!.imageBytes, isNull);
  });

  test('deleteItem removes the cached thumbnail', () async {
    final app = await open();
    final chatId = developmentChatId();
    final created = await app.addItem(
      chatId: chatId,
      url: Uri.parse('https://example.org/a'),
    );
    await waitFor(() => storedItem(chatId, created.id)?.imageBytes != null);
    final repository = LinkPreviewRepository(db);
    expect(await repository.get(created.id), isNotNull);

    await app.deleteItem(created.id);

    expect(await repository.get(created.id), isNull);
  });
}
