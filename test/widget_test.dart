import 'dart:convert';
import 'dart:io';

import 'package:favourites/app/app.dart';
import 'package:favourites/core/capture/attachment_picker.dart';
import 'package:favourites/core/crypto/key_manager.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/models/item.dart';
import 'package:favourites/core/platform/file_opener.dart';
import 'package:favourites/core/platform/url_opener.dart';
import 'package:favourites/core/preview/link_preview.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/settings/settings_repository.dart';
import 'package:favourites/core/settings/storage_limits.dart';
import 'package:favourites/core/storage/blob_store.dart';
import 'package:favourites/core/store/providers.dart';
import 'package:favourites/core/sync/sync_controller.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:favourites/features/chats/chat_list_panel.dart';
import 'package:favourites/features/chats/chat_view_panel.dart';
import 'package:favourites/features/chats/chats_screen.dart';
import 'package:favourites/features/chats/widgets/item_card.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import 'helpers/test_database.dart';

class _FakeSyncController extends SyncController {
  @override
  Future<SyncStatus> build() async =>
      const SyncStatus(kind: SyncStatusKind.localOnly);
}

class _FakeAttachmentPicker implements AttachmentPicker {
  _FakeAttachmentPicker(this.path);
  final String path;
  @override
  Future<List<PickedAttachment>> pickFiles() async => [
    PickedAttachment(
      fileName: 'photo.png',
      sizeBytes: 3,
      kind: AttachmentKind.image,
      path: path,
    ),
  ];
}

class _FakeFileOpener implements FileOpener {
  File? opened;
  @override
  Future<void> open(File file) async {
    opened = file;
  }
}

class _FakeLinkPreviewService implements LinkPreviewService {
  @override
  Future<LinkMetadata?> fetch(Uri url) async => null;
}

class _FakeUrlOpener implements UrlOpener {
  final opened = <Uri>[];
  @override
  Future<void> open(Uri url) async {
    opened.add(url);
  }
}

void main() {
  /// Real file IO (blob import/decrypt, GC) never completes inside the
  /// fake-async test zone. Alternate real waits with pumps so the IO can
  /// finish, then settle the frames it triggered.
  Future<void> pumpRealAsync(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await tester.pump(const Duration(milliseconds: 16));
        if (!tester.binding.hasScheduledFrame) break;
      }
    });
    await tester.pumpAndSettle();
  }

  Future<AppDatabase> pumpApp(
    WidgetTester tester, {
    List<Override> overrides = const [],
    Future<void> Function(AppDatabase db)? seed,
    LinkPreviewService? linkPreviewService,
    UrlOpener? urlOpener,
  }) async {
    final db = await createTestDatabase();
    await seedWidgetData(db);
    if (seed != null) await seed(db);
    addTearDown(db.close);
    final dir = Directory.systemTemp.createTempSync('fav_widget_blob_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final blobStore = BlobStore(
      root: Directory('${dir.path}/blobs'),
      tempRoot: Directory('${dir.path}/temps'),
      tempTtl: const Duration(milliseconds: 1),
      limits: const StorageLimits(),
      sodium: await SodiumInit.init(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          keyManagerProvider.overrideWithValue(
            KeyManager(store: MemorySecretStore()),
          ),
          blobStoreProvider.overrideWith((ref) async => blobStore),
          linkPreviewServiceProvider.overrideWithValue(
            linkPreviewService ?? _FakeLinkPreviewService(),
          ),
          urlOpenerProvider.overrideWithValue(urlOpener ?? _FakeUrlOpener()),
          syncStatusProvider.overrideWith(_FakeSyncController.new),
          ...overrides,
        ],
        child: const FavouritesApp(),
      ),
    );
    await pumpRealAsync(tester);
    return db;
  }

  Future<void> seedPreviewCard(AppDatabase db, {bool enabled = true}) async {
    final items = ItemRepository(db, HlcClock(deviceId: 'test-device'));
    final chat = (await db.select(db.chats).get()).firstWhere(
      (chat) => chat.name == 'Development',
    );
    final item = await items.add(
      chatId: chat.id,
      url: Uri.parse('https://example.org/a'),
    );
    await (db.update(db.items)..where((t) => t.id.equals(item.id))).write(
      ItemsCompanion(
        title: const Value('Preview title'),
        description: const Value('Preview description'),
      ),
    );
    await db
        .into(db.linkPreviews)
        .insert(
          LinkPreviewsCompanion.insert(
            itemId: item.id,
            image: Value(
              Uint8List.fromList(
                base64Decode(
                  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4'
                  '2mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
                ),
              ),
            ),
            mimeType: const Value('image/png'),
            fetchedAt: 1,
          ),
        );
    if (!enabled) await AppSettingsRepository(db).setLinkPreviews(false);
  }

  void useWideWindow(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('sidebar lists chats with Saved first', (tester) async {
    await pumpApp(tester);

    for (final name in [
      'Saved',
      'Development',
      'Learning',
      'Ideas',
      'Shopping',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('opening a chat shows its saved items', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    expect(
      find.text('SQLite + Drift for the local core. Encrypt with sqlite3mc.'),
      findsOneWidget,
    );
    expect(find.text('#db'), findsOneWidget);
  });

  testWidgets('composer saves a note', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('composer-input')),
      'Remember to measure before optimizing.',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    expect(find.text('Remember to measure before optimizing.'), findsOneWidget);
  });

  testWidgets('composer saves a tag-only item', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Ideas'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '#reading');
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    expect(find.text('#reading'), findsOneWidget);
  });

  testWidgets('composer disables Save when tags normalize to nothing', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Ideas'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '##');
    await tester.pump();

    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('composer-save')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('pasted URL is saved as a link preview', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Ideas'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('composer-input')),
      'https://example.org/article',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    expect(find.text('example.org'), findsWidgets);
  });

  testWidgets('searching in a chat shows only matching items', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search in chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('chat-search')), 'drift');
    await tester.pumpAndSettle();

    expect(
      find.text('SQLite + Drift for the local core. Encrypt with sqlite3mc.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('chat-search')), 'zzz');
    await tester.pumpAndSettle();

    expect(find.text('No matches'), findsOneWidget);
  });

  testWidgets('deleting a matched item removes it from the filtered list', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('composer-input')), 'Keep me');
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search in chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('chat-search')), 'drift');
    await tester.pumpAndSettle();

    final item = find.text(
      'SQLite + Drift for the local core. Encrypt with sqlite3mc.',
    );
    expect(item, findsOneWidget);

    await tester.tap(find.byTooltip('Delete item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await pumpRealAsync(tester);

    expect(item, findsNothing);
    expect(find.text('Keep me'), findsNothing);
  });

  testWidgets('clearing search returns the full list', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('composer-input')),
      'Second note',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search in chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('chat-search')), 'drift');
    await tester.pumpAndSettle();
    expect(find.text('Second note'), findsNothing);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();

    expect(find.text('Second note'), findsOneWidget);
    expect(
      find.text('SQLite + Drift for the local core. Encrypt with sqlite3mc.'),
      findsOneWidget,
    );
  });

  testWidgets('new chat is created and opened', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byTooltip('New chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Research');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Research'), findsOneWidget);
    expect(find.text('Nothing saved yet'), findsOneWidget);
  });

  testWidgets('wide layout keeps sidebar visible next to the chat', (
    tester,
  ) async {
    useWideWindow(tester);
    await pumpApp(tester);

    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Learning'), findsOneWidget);
    expect(find.text('Development'), findsNWidgets(2));
    expect(find.text('#db'), findsOneWidget);
  });

  testWidgets('wide windows cap and right-align the content column', (
    tester,
  ) async {
    useWideWindow(tester);
    await pumpApp(tester);

    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    final card = find.byType(ItemCard).first;
    expect(tester.getSize(card).width, 760);
    final paneRight = tester.getTopRight(find.byType(ChatViewPanel)).dx;
    expect(tester.getTopRight(card).dx, closeTo(paneRight - 16, 1));
    expect(
      tester.getSize(find.byKey(const Key('composer-input'))).width,
      760,
    );
  });

  testWidgets('opening a chat keeps one page and Esc closes it', (
    tester,
  ) async {
    useWideWindow(tester);
    await pumpApp(tester);

    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    // A pushed page would keep a second (offstage) ChatsScreen in the tree.
    expect(find.byType(ChatsScreen, skipOffstage: false), findsOneWidget);

    await tester.tap(find.byKey(const Key('composer-input')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('Pick a chat'), findsOneWidget);
  });

  testWidgets('narrow layout goes back to the chat list', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Learning'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Shopping'), findsOneWidget);
  });

  testWidgets('sidebar can be resized by dragging the divider', (tester) async {
    useWideWindow(tester);
    await pumpApp(tester);

    expect(tester.getSize(find.byKey(const Key('sidebar-panel'))).width, 320);

    await tester.drag(
      find.byKey(const Key('sidebar-divider')),
      const Offset(80, 0),
    );
    await tester.pump();

    expect(tester.getSize(find.byKey(const Key('sidebar-panel'))).width, 400);
  });

  testWidgets('settings changes theme and survives navigation', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Settings'))).brightness,
      Brightness.dark,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Favourites'))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('language switch updates the shell immediately', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();
    expect(find.text('Настройки'), findsOneWidget);
    expect(find.text('Оформление'), findsOneWidget);
  });

  testWidgets('preview switch persists link_previews=0', (tester) async {
    final db = await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Link previews'));
    await tester.pumpAndSettle();

    expect((await AppSettingsRepository(db).load()).linkPreviews, isFalse);
  });

  testWidgets('shell labels resolve through the localization delegate', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Favourites'), findsOneWidget);
    expect(find.byTooltip('New chat'), findsOneWidget);
    expect(find.text('Search chats'), findsOneWidget);
  });

  testWidgets('attaches a file and opens it', (tester) async {
    final dir = Directory.systemTemp.createTempSync('fav_widget_source_');
    final source = File('${dir.path}/photo.png')..writeAsBytesSync([1, 2, 3]);
    final opener = _FakeFileOpener();
    await pumpApp(
      tester,
      overrides: [
        attachmentPickerProvider.overrideWithValue(
          _FakeAttachmentPicker(source.path),
        ),
        fileOpenerProvider.overrideWithValue(opener),
      ],
    );
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Attach file'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('composer-input')),
      'screenshot',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await pumpRealAsync(tester);

    expect(find.text('photo.png'), findsOneWidget);
    await tester.tap(find.text('photo.png'));
    await pumpRealAsync(tester);
    expect(opener.opened, isNotNull);
    expect(opener.opened!.path, endsWith('.png'));

    addTearDown(() => dir.deleteSync(recursive: true));
  });

  testWidgets('link card renders a thumbnail and opens the browser', (
    tester,
  ) async {
    final opener = _FakeUrlOpener();
    await pumpApp(tester, urlOpener: opener, seed: (db) => seedPreviewCard(db));
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('link-preview-image')), findsOneWidget);

    await tester.tap(find.byKey(const Key('link-preview-card')));
    await tester.pumpAndSettle();

    expect(opener.opened, [Uri.parse('https://example.org/a')]);
  });

  testWidgets('a cached card stays visible when previews are off', (
    tester,
  ) async {
    await pumpApp(tester, seed: (db) => seedPreviewCard(db, enabled: false));
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('link-preview-image')), findsOneWidget);
  });

  testWidgets('right-clicking a chat offers rename and delete', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('Saved chat exposes no context menu', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Saved'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsNothing);
  });

  testWidgets('chat tiles show the click cursor', (tester) async {
    await pumpApp(tester);
    final region = tester.widget<MouseRegion>(
      find.byKey(const Key('chat-tile-cursor')).first,
    );
    expect(region.cursor, SystemMouseCursors.click);
  });

  testWidgets('right-clicking an item offers link and delete actions', (
    tester,
  ) async {
    await pumpApp(
      tester,
      seed: (db) async {
        final items = ItemRepository(db, HlcClock(deviceId: 'test-device'));
        final chat = (await db.select(db.chats).get()).firstWhere(
          (chat) => chat.name == 'Development',
        );
        await items.add(
          chatId: chat.id,
          text: 'A note',
          url: Uri.parse('https://example.org/a'),
        );
      },
    );
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    expect(find.text('Open link'), findsNothing);
    await tester.tap(find.text('A note'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();

    expect(find.text('Open link'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    expect(find.text('Copy text'), findsOneWidget);
    expect(find.text('Refresh preview'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('item menu opens the link and copies it', (tester) async {
    final opener = _FakeUrlOpener();
    final clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpApp(
      tester,
      urlOpener: opener,
      seed: (db) async {
        final items = ItemRepository(db, HlcClock(deviceId: 'test-device'));
        final chat = (await db.select(db.chats).get()).firstWhere(
          (chat) => chat.name == 'Development',
        );
        await items.add(
          chatId: chat.id,
          text: 'A note',
          url: Uri.parse('https://example.org/a'),
        );
      },
    );
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('A note'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy link'));
    await tester.pumpAndSettle();
    expect(clipboard, ['https://example.org/a']);
    expect(find.text('Copied'), findsOneWidget);

    await tester.tap(find.text('A note'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open link'));
    await tester.pumpAndSettle();
    expect(opener.opened, [Uri.parse('https://example.org/a')]);
  });

  testWidgets('chat menu rename updates the tile', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Renamed');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Renamed'), findsOneWidget);
    expect(find.text('Development'), findsNothing);
  });

  testWidgets('chat menu delete confirms and clears the selection', (
    tester,
  ) async {
    useWideWindow(tester);
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    final tile = find.descendant(
      of: find.byType(ChatListPanel),
      matching: find.text('Development'),
    );
    await tester.tap(tile, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await pumpRealAsync(tester);

    expect(find.text('Pick a chat'), findsOneWidget);
    expect(find.text('Development'), findsNothing);
  });

  testWidgets('chat context menu opens at the pointer', (tester) async {
    useWideWindow(tester);
    await pumpApp(tester);
    final tile = find.descendant(
      of: find.byType(ChatListPanel),
      matching: find.text('Development'),
    );
    final point = tester.getCenter(tile);

    await tester.tap(tile, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();

    final menuLeft = tester.getTopLeft(find.text('Rename')).dx;
    expect(menuLeft, lessThan(point.dx + 80));
    expect(menuLeft, greaterThan(point.dx - 40));
  });

  testWidgets('text-only item menu hides link actions and copies the text', (
    tester,
  ) async {
    final clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    const text = 'SQLite + Drift for the local core. Encrypt with sqlite3mc.';
    await tester.tap(find.text(text), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();

    expect(find.text('Open link'), findsNothing);
    expect(find.text('Copy link'), findsNothing);
    expect(find.text('Refresh preview'), findsNothing);
    expect(find.text('Copy text'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    await tester.tap(find.text('Copy text'));
    await tester.pumpAndSettle();
    expect(clipboard, [text]);
  });

  testWidgets('item menu hides refresh when previews are off', (tester) async {
    await pumpApp(tester, seed: (db) => seedPreviewCard(db, enabled: false));
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    final previewTitle = find.text('Preview title');
    await tester.ensureVisible(previewTitle);
    await tester.pumpAndSettle();
    await tester.tap(previewTitle, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();

    expect(find.text('Open link'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    expect(find.text('Refresh preview'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('deleting an item from its menu removes it', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    const text = 'SQLite + Drift for the local core. Encrypt with sqlite3mc.';
    await tester.tap(find.text(text), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await pumpRealAsync(tester);

    expect(find.text(text), findsNothing);
  });

  testWidgets('a malformed item URL does not crash the chat view', (
    tester,
  ) async {
    await pumpApp(
      tester,
      seed: (db) async {
        final items = ItemRepository(db, HlcClock(deviceId: 'test-device'));
        final chat = (await db.select(db.chats).get()).firstWhere(
          (chat) => chat.name == 'Development',
        );
        final item = await items.add(
          chatId: chat.id,
          url: Uri.parse('https://example.org/a'),
        );
        await (db.update(db.items)..where((t) => t.id.equals(item.id))).write(
          const ItemsCompanion(url: Value('http://[::1'), domain: Value(null)),
        );
      },
    );
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('http://[::1'), findsWidgets);

    await tester.tap(find.byKey(const Key('link-preview-card')));
    await tester.pumpAndSettle();
    expect(find.text('Could not open link'), findsOneWidget);
  });

  testWidgets('only exact YouTube hosts get the play badge', (tester) async {
    await pumpApp(
      tester,
      seed: (db) async {
        final items = ItemRepository(db, HlcClock(deviceId: 'test-device'));
        final chat = (await db.select(db.chats).get()).firstWhere(
          (chat) => chat.name == 'Development',
        );
        await items.add(
          chatId: chat.id,
          url: Uri.parse('https://notyoutube.com/watch'),
        );
        final youtube = await items.add(
          chatId: chat.id,
          url: Uri.parse('https://youtube.com/watch'),
        );
        // Both inserts can share a millisecond; force a deterministic order so
        // the tall youtube card is first and stays inside the viewport.
        await (db.update(db.items)..where((t) => t.id.equals(youtube.id)))
            .write(
          ItemsCompanion(
            createdAt: Value(
              DateTime.now().millisecondsSinceEpoch + 1000,
            ),
          ),
        );
      },
    );
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });

  testWidgets('chat tile reports the click cursor to the mouse tracker', (
    tester,
  ) async {
    await pumpApp(tester);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(tester.getCenter(find.text('Development')));
    await tester.pump();

    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.click,
    );
  });
}
