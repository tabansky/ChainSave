import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat.dart';
import '../models/item.dart';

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

  AppState copyWith({List<Chat>? chats, Map<String, List<Item>>? items}) =>
      AppState(chats: chats ?? this.chats, items: items ?? this.items);
}

class AppStore extends Notifier<AppState> {
  int _nextId = 0;

  @override
  AppState build() => _seedState();

  Chat createChat(String name) {
    final chat = Chat(id: 'chat-${_nextId++}', name: name.trim());
    state = state.copyWith(chats: [...state.chats, chat]);
    return chat;
  }

  void renameChat(String chatId, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(
      chats: [
        for (final chat in state.chats)
          if (chat.id == chatId && !chat.isSaved)
            Chat(id: chat.id, name: trimmed, isSaved: chat.isSaved)
          else
            chat,
      ],
    );
  }

  void deleteChat(String chatId) {
    final chat = state.chatById(chatId);
    if (chat == null || chat.isSaved) return;
    state = state.copyWith(
      chats: state.chats.where((chat) => chat.id != chatId).toList(),
      items: {...state.items}..remove(chatId),
    );
  }

  void addItem({
    required String chatId,
    String? text,
    String? url,
    String? title,
    String? description,
    String? domain,
    List<String> tags = const [],
    List<Attachment> attachments = const [],
  }) {
    final trimmed = text?.trim();
    final item = Item(
      id: 'item-${_nextId++}',
      chatId: chatId,
      createdAt: DateTime.now(),
      text: trimmed == null || trimmed.isEmpty ? null : trimmed,
      url: url,
      title: title,
      description: description,
      domain: domain,
      tags: tags,
      attachments: attachments,
    );
    state = state.copyWith(
      items: {
        ...state.items,
        chatId: [item, ...state.itemsFor(chatId)],
      },
    );
  }

  void deleteItem(String chatId, String itemId) {
    state = state.copyWith(
      items: {
        ...state.items,
        chatId: state
            .itemsFor(chatId)
            .where((item) => item.id != itemId)
            .toList(),
      },
    );
  }
}

final appStoreProvider = NotifierProvider<AppStore, AppState>(AppStore.new);

/// Saved first, then user chats by last activity.
final sortedChatsProvider = Provider<List<Chat>>((ref) {
  final state = ref.watch(appStoreProvider);
  DateTime lastActivity(Chat chat) {
    final items = state.itemsFor(chat.id);
    return items.isEmpty
        ? DateTime.fromMillisecondsSinceEpoch(0)
        : items.first.createdAt;
  }

  final chats = [...state.chats];
  chats.sort((a, b) {
    if (a.isSaved != b.isSaved) return a.isSaved ? -1 : 1;
    return lastActivity(b).compareTo(lastActivity(a));
  });
  return chats;
});

AppState _seedState() {
  final now = DateTime.now();
  final chats = [
    const Chat(id: 'saved', name: 'Saved', isSaved: true),
    const Chat(id: 'dev', name: 'Development'),
    const Chat(id: 'learning', name: 'Learning'),
    const Chat(id: 'ideas', name: 'Ideas'),
    const Chat(id: 'shopping', name: 'Shopping'),
  ];

  final items = <String, List<Item>>{
    'saved': [
      Item(
        id: 's3',
        chatId: 'saved',
        createdAt: now.subtract(const Duration(minutes: 40)),
        text: 'Quick note: try saving a link straight from the browser.',
        tags: const ['tips'],
      ),
      Item(
        id: 's2',
        chatId: 'saved',
        createdAt: now.subtract(const Duration(hours: 3)),
        url: 'https://flutter.dev',
        title: 'Flutter',
        description: 'Build apps for any screen.',
        domain: 'flutter.dev',
        tags: const ['flutter'],
      ),
      Item(
        id: 's1',
        chatId: 'saved',
        createdAt: now.subtract(const Duration(days: 1, hours: 2)),
        text: 'Welcome to Favourites — your private inbox.',
      ),
    ],
    'dev': [
      Item(
        id: 'd4',
        chatId: 'dev',
        createdAt: now.subtract(const Duration(hours: 1)),
        text: 'SQLite + Drift for the local core. Encrypt with sqlite3mc.',
        tags: const ['db', 'security'],
      ),
      Item(
        id: 'd3',
        chatId: 'dev',
        createdAt: now.subtract(const Duration(hours: 5)),
        url: 'https://riverpod.dev',
        title: 'Riverpod',
        description: 'A reactive caching and data-binding framework.',
        domain: 'riverpod.dev',
        tags: const ['flutter', 'state'],
      ),
      Item(
        id: 'd2',
        chatId: 'dev',
        createdAt: now.subtract(const Duration(days: 1)),
        text: 'Flutter architecture notes: keep feature logic out of widgets.',
        tags: const ['architecture'],
      ),
      Item(
        id: 'd1',
        chatId: 'dev',
        createdAt: now.subtract(const Duration(days: 2)),
        tags: const ['docs'],
        attachments: const [
          Attachment(
            id: 'a1',
            fileName: 'design-spec.pdf',
            kind: AttachmentKind.file,
            sizeBytes: 1310720,
          ),
        ],
      ),
    ],
    'learning': [
      Item(
        id: 'l2',
        chatId: 'learning',
        createdAt: now.subtract(const Duration(hours: 8)),
        text: 'English: 20 new words this week.',
        tags: const ['english'],
      ),
      Item(
        id: 'l1',
        chatId: 'learning',
        createdAt: now.subtract(const Duration(days: 3)),
        url: 'https://doc.rust-lang.org/book/',
        title: 'The Rust Programming Language',
        domain: 'doc.rust-lang.org',
        tags: const ['rust', 'books'],
      ),
    ],
    'ideas': [
      Item(
        id: 'i1',
        chatId: 'ideas',
        createdAt: now.subtract(const Duration(days: 1, hours: 4)),
        text: 'Offline-first capture: share → pick chat → save in two taps.',
        tags: const ['product'],
      ),
    ],
    'shopping': [
      Item(
        id: 'sh2',
        chatId: 'shopping',
        createdAt: now.subtract(const Duration(days: 2, hours: 6)),
        text: 'Mechanical keyboard, low profile, brown switches.',
        tags: const ['gear'],
      ),
      Item(
        id: 'sh1',
        chatId: 'shopping',
        createdAt: now.subtract(const Duration(days: 4)),
        url: 'https://example.com/lamp',
        title: 'Desk lamp',
        domain: 'example.com',
        tags: const ['home'],
      ),
    ],
  };

  return AppState(chats: chats, items: items);
}
