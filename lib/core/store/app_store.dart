import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capture/attachment_picker.dart';
import '../models/chat.dart';
import '../models/item.dart';
import '../platform/file_opener.dart';
import '../preview/link_preview.dart';
import '../preview/link_preview_repository.dart';
import '../repositories/chat_repository.dart';
import '../repositories/item_repository.dart';
import '../settings/settings_controller.dart';
import '../storage/blob_store.dart';
import 'providers.dart';

class AppState {
  const AppState({required this.chats, required this.items});

  final List<Chat> chats;

  /// Items per chat, newest first.
  final Map<String, List<Item>> items;

  Chat? chatById(String id) {
    for (final chat in chats) {
      if (chat.id == id) return chat;
    }
    return null;
  }

  List<Item> itemsFor(String chatId) => items[chatId] ?? const [];

  List<Chat> sortedChats() {
    DateTime lastActivity(Chat chat) {
      final list = itemsFor(chat.id);
      return list.isEmpty
          ? DateTime.fromMillisecondsSinceEpoch(0)
          : list.first.createdAt;
    }

    final copy = [...chats];
    copy.sort((a, b) {
      if (a.isSaved != b.isSaved) return a.isSaved ? -1 : 1;
      return lastActivity(b).compareTo(lastActivity(a));
    });
    return copy;
  }
}

class AppStore extends AsyncNotifier<AppState> {
  late ChatRepository _chats;
  late ItemRepository _items;
  late LinkPreviewRepository _previews;
  late LinkPreviewService _previewService;
  late BlobStore _blobStore;
  late FileOpener _opener;

  final _previewInFlight = <String>{};

  @override
  Future<AppState> build() async {
    final db = await ref.watch(databaseProvider.future);
    final clock = await ref.watch(hlcClockProvider.future);
    _chats = ChatRepository(db, clock);
    _items = ItemRepository(db, clock);
    _previews = LinkPreviewRepository(db);
    _previewService = ref.watch(linkPreviewServiceProvider);
    _blobStore = await ref.watch(blobStoreProvider.future);
    _opener = ref.watch(fileOpenerProvider);
    await _blobStore.cleanupTemp();
    await gcBlobs(sweepOrphanFiles: true);
    return _load();
  }

  Future<AppState> _load() async {
    final chats = await _chats.all();
    final items = <String, List<Item>>{};
    for (final chat in chats) {
      items[chat.id] = await _items.all(chat.id);
    }
    return AppState(chats: chats, items: items);
  }

  Future<void> _refresh() async => state = AsyncData(await _load());

  /// Reloads the app state after the sync engine applies remote changes.
  Future<void> reload() => _refresh();

  Future<Chat> createChat(String name) async {
    final chat = await _chats.create(name);
    await _refresh();
    return chat;
  }

  Future<void> renameChat(String id, String name) async {
    await _chats.rename(id, name);
    await _refresh();
  }

  Future<void> deleteChat(String id) async {
    for (final item in state.value?.itemsFor(id) ?? const <Item>[]) {
      await _previews.delete(item.id);
    }
    await _chats.delete(id);
    await gcBlobs();
    await _refresh();
  }

  Future<Item> addItem({
    required String chatId,
    String? text,
    Uri? url,
    List<String> tags = const [],
    List<PickedAttachment> attachments = const [],
  }) async {
    final stored = <StoredBlob>[];
    late Item item;
    try {
      for (final picked in List.of(attachments)) {
        stored.add(
          await _blobStore.importFile(
            source: File(picked.path),
            fileName: picked.fileName,
          ),
        );
      }
      item = await _items.add(
        chatId: chatId,
        text: text,
        url: url,
        tags: tags,
        attachments: stored,
      );
    } catch (_) {
      for (final blob in stored) {
        await _blobStore.deleteFile(blob);
      }
      rethrow;
    }
    await _refresh();
    if (url != null) unawaited(refreshLinkPreview(item.id));
    return item;
  }

  Future<void> deleteItem(String itemId) async {
    await _previews.delete(itemId);
    await _items.delete(itemId);
    await gcBlobs();
    await _refresh();
  }

  Item? _currentItem(String itemId) {
    final app = state.value;
    if (app == null) return null;
    for (final list in app.items.values) {
      for (final item in list) {
        if (item.id == itemId) return item;
      }
    }
    return null;
  }

  /// Fetches Open Graph metadata and caches it. Returns whether it applied.
  Future<bool> refreshLinkPreview(String itemId) async {
    if (!_previewInFlight.add(itemId)) return false;
    try {
      final settings = await ref.read(settingsProvider.future);
      if (!settings.linkPreviews) return false;
      final item = _currentItem(itemId);
      final url = item?.url;
      if (url == null) return false;
      final metadata = await _previewService.fetch(Uri.parse(url));
      if (metadata == null) return false;
      // The item may have been deleted while the fetch was in flight.
      if (!await _items.isLive(itemId)) return false;
      if (metadata.title.isNotEmpty || metadata.description != null) {
        await _items.applyLinkPreview(
          itemId,
          title: metadata.title.isEmpty ? null : metadata.title,
          description: metadata.description,
        );
      }
      await _previews.upsert(
        itemId,
        image: metadata.imageBytes,
        mimeType: metadata.imageMimeType,
        fetchedAt: DateTime.now().millisecondsSinceEpoch,
      );
      await _refresh();
      return true;
    } catch (_) {
      return false;
    } finally {
      _previewInFlight.remove(itemId);
    }
  }

  Future<void> openBlob(String blobId, {String? fileName}) async {
    final row = await _items.blobById(blobId);
    if (row == null) throw BlobMissingException(blobId);
    final file = await _blobStore.decryptToTemp(
      StoredBlob(
        id: row.id,
        fileName: fileName ?? '',
        path: row.path,
        sizeBytes: row.sizeBytes,
        sha256: row.sha256,
        key: row.key,
      ),
    );
    // Deleting immediately would race the OS opener, so bound its lifetime.
    Timer(_blobStore.tempTtl, () async {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Already gone or the directory was removed.
      }
    });
    await _opener.open(file);
  }

  Future<void> gcBlobs({bool sweepOrphanFiles = false}) async {
    final snapshot = await _items.gcSnapshot();
    final referenced = snapshot.referenced;
    for (final row in snapshot.blobs) {
      if (referenced.contains(row.id)) continue;
      await _blobStore.deleteById(row.id);
      await _items.deleteBlobRow(row.id);
    }
    if (!sweepOrphanFiles) return;
    // Only on startup: an import renames its ciphertext into place before the
    // DB commit, so a delete-triggered sweep could race and remove it.
    final known = snapshot.blobs.map((row) => row.id).toSet();
    for (final id in await _blobStore.blobIdsOnDisk()) {
      if (!known.contains(id)) await _blobStore.deleteById(id);
    }
  }

  Future<List<Item>> searchItems(String chatId, String query) =>
      _items.search(chatId, query);
}

final appStoreProvider = AsyncNotifierProvider<AppStore, AppState>(
  AppStore.new,
);
