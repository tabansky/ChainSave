import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/chat.dart';
import '../../core/models/item.dart';
import '../../core/storage/stored_blob.dart';
import '../../core/store/app_store.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/name_dialog.dart';
import 'widgets/composer.dart';
import 'widgets/item_card.dart';

class ChatViewPanel extends ConsumerStatefulWidget {
  const ChatViewPanel({super.key, required this.chat, this.showBack = false});

  final Chat chat;
  final bool showBack;

  @override
  ConsumerState<ChatViewPanel> createState() => _ChatViewPanelState();
}

class _ChatViewPanelState extends ConsumerState<ChatViewPanel> {
  final _search = TextEditingController();
  bool _searching = false;
  List<Item>? _results;

  @override
  void didUpdateWidget(ChatViewPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chat.id != widget.chat.id) {
      _search.clear();
      _searching = false;
      _results = null;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _rename(Chat chat) async {
    final name = await showNameDialog(
      context,
      title: 'Rename chat',
      initialValue: chat.name,
    );
    if (name == null) return;
    ref.read(appStoreProvider.notifier).renameChat(chat.id, name);
  }

  Future<void> _deleteChat(Chat chat) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Delete chat?',
      message: 'All items in "${chat.name}" will be removed.',
    );
    if (!confirmed || !mounted) return;
    ref.read(appStoreProvider.notifier).deleteChat(chat.id);
    context.go('/');
  }

  Future<void> _deleteItem(String itemId) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Delete item?',
      message: 'This saved item will be removed.',
    );
    if (!confirmed) return;
    ref.read(appStoreProvider.notifier).deleteItem(itemId);
  }

  Future<void> _openAttachment(Attachment attachment) async {
    try {
      await ref
          .read(appStoreProvider.notifier)
          .openBlob(attachment.blobId, fileName: attachment.fileName);
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        BlobCorruptedException() => 'Attachment is corrupted',
        BlobMissingException() => 'Attachment file is missing',
        _ => 'Could not open attachment',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  /// Re-runs the active FTS query so writes/deletes cannot leave `_results` stale.
  Future<void> _refreshSearch() async {
    final query = _searching ? _search.text.trim() : '';
    if (query.isEmpty) {
      if (_results != null) setState(() => _results = null);
      return;
    }
    final results = await ref
        .read(appStoreProvider.notifier)
        .searchItems(widget.chat.id, query);
    if (mounted && _searching && query == _search.text.trim()) {
      setState(() => _results = results);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    ref.listen(appStoreProvider, (_, next) {
      if (next.hasValue) _refreshSearch();
    });
    final state = ref.watch(appStoreProvider).value;
    final chat = state?.chatById(widget.chat.id) ?? widget.chat;
    final items = state?.itemsFor(chat.id) ?? const <Item>[];
    final query = _searching ? _search.text.trim().toLowerCase() : '';
    final visibleItems = query.isEmpty ? items : (_results ?? const <Item>[]);

    return Column(
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(widget.showBack ? 4 : 16, 8, 6, 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              if (widget.showBack)
                IconButton(
                  onPressed: () => context.go('/'),
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chat.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      items.isEmpty
                          ? 'No saved items'
                          : '${items.length} saved ${items.length == 1 ? 'item' : 'items'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _searching = !_searching;
                    if (!_searching) _results = null;
                  });
                  _refreshSearch();
                },
                tooltip: 'Search in chat',
                isSelected: _searching,
                icon: const Icon(Icons.search, size: 21),
              ),
              if (!chat.isSaved)
                PopupMenuButton<String>(
                  tooltip: 'Chat actions',
                  onSelected: (action) {
                    if (action == 'rename') _rename(chat);
                    if (action == 'delete') _deleteChat(chat);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
            ],
          ),
        ),
        if (_searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
            child: TextField(
              key: const Key('chat-search'),
              controller: _search,
              autofocus: true,
              onChanged: (_) async {
                setState(() {});
                await _refreshSearch();
              },
              decoration: InputDecoration(
                hintText: 'Search in this chat',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                suffixIcon: IconButton(
                  onPressed: () {
                    _search.clear();
                    _results = null;
                    setState(() {});
                  },
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close, size: 18),
                ),
              ),
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? const EmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'Nothing saved yet',
                  message: 'Paste a link or write a note below.',
                )
              : visibleItems.isEmpty
              ? const EmptyState(
                  icon: Icons.search_off,
                  title: 'No matches',
                  message: 'Try another word or tag.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  itemCount: visibleItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = visibleItems[index];
                    return ItemCard(
                      item: item,
                      onDelete: () => _deleteItem(item.id),
                      onOpen: (attachment) => _openAttachment(attachment),
                    );
                  },
                ),
        ),
        Composer(chat: chat),
      ],
    );
  }
}
