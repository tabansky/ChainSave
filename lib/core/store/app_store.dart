import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat.dart';
import '../models/item.dart';
import '../repositories/chat_repository.dart';
import '../repositories/item_repository.dart';
import '../time/hlc.dart';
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

  @override
  Future<AppState> build() async {
    final db = await ref.watch(databaseProvider.future);
    final clock = HlcClock(
      deviceId: await ref.watch(keyManagerProvider).deviceId(),
    );
    _chats = ChatRepository(db, clock);
    _items = ItemRepository(db, clock);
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
    await _chats.delete(id);
    await _refresh();
  }

  Future<void> addItem({
    required String chatId,
    String? text,
    Uri? url,
    List<String> tags = const [],
  }) async {
    await _items.add(chatId: chatId, text: text, url: url, tags: tags);
    await _refresh();
  }

  Future<void> deleteItem(String itemId) async {
    await _items.delete(itemId);
    await _refresh();
  }

  Future<List<Item>> searchItems(String chatId, String query) =>
      _items.search(chatId, query);
}

final appStoreProvider = AsyncNotifierProvider<AppStore, AppState>(AppStore.new);
