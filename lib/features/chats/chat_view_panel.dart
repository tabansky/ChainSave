import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/models/chat.dart';
import '../../core/models/item.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/storage/stored_blob.dart';
import '../../core/store/app_store.dart';
import '../../core/store/providers.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/name_dialog.dart';
import 'widgets/composer.dart';
import 'widgets/item_card.dart';

RelativeRect _menuPosition(BuildContext context, Offset globalPosition) {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  return RelativeRect.fromRect(
    Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
    Offset.zero & overlay.size,
  );
}

const _maxContentWidth = 760.0;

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
    final s = AppStrings.of(context);
    final name = await showNameDialog(
      context,
      title: s.renameChat,
      confirmLabel: s.save,
      initialValue: chat.name,
    );
    if (name == null) return;
    ref.read(appStoreProvider.notifier).renameChat(chat.id, name);
  }

  Future<void> _deleteChat(Chat chat) async {
    final s = AppStrings.of(context);
    final confirmed = await confirmDelete(
      context,
      title: s.deleteChatTitle,
      message: s.deleteChatMessage(chat.name),
    );
    if (!confirmed || !mounted) return;
    ref.read(appStoreProvider.notifier).deleteChat(chat.id);
    context.go('/');
  }

  Future<void> _deleteItem(String itemId) async {
    final s = AppStrings.of(context);
    final confirmed = await confirmDelete(
      context,
      title: s.deleteItemTitle,
      message: s.deleteItemMessage,
    );
    if (!confirmed) return;
    ref.read(appStoreProvider.notifier).deleteItem(itemId);
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _copyToClipboard(String text) async {
    final s = AppStrings.of(context);
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) _showSnack(s.copied);
    } catch (_) {
      if (mounted) _showSnack(s.couldNotCopy);
    }
  }

  Future<void> _showItemMenu(Item item, TapDownDetails details) async {
    final s = AppStrings.of(context);
    final previews = ref.read(settingsProvider).value?.linkPreviews ?? true;
    final items = <PopupMenuEntry<String>>[
      if (item.url != null)
        PopupMenuItem(value: 'open', child: Text(s.openLink)),
      if (item.url != null)
        PopupMenuItem(value: 'copy-link', child: Text(s.copyLink)),
      if (item.text != null)
        PopupMenuItem(value: 'copy-text', child: Text(s.copyText)),
      if (item.url != null && previews)
        PopupMenuItem(value: 'refresh', child: Text(s.refreshPreview)),
      PopupMenuItem(value: 'delete', child: Text(s.delete)),
    ];
    final action = await showMenu<String>(
      context: context,
      position: _menuPosition(context, details.globalPosition),
      items: items,
    );
    if (action == null || !mounted) return;

    switch (action) {
      case 'open':
        final target = Uri.tryParse(item.url!);
        if (target == null) {
          _showSnack(s.openLinkFailed);
          return;
        }
        try {
          await ref.read(urlOpenerProvider).open(target);
        } catch (_) {
          if (mounted) _showSnack(s.openLinkFailed);
        }
      case 'copy-link':
        await _copyToClipboard(item.url!);
      case 'copy-text':
        await _copyToClipboard(item.text!);
      case 'refresh':
        final applied = await ref
            .read(appStoreProvider.notifier)
            .refreshLinkPreview(item.id);
        if (!applied && mounted) _showSnack(s.couldNotLoadPreview);
      case 'delete':
        await _deleteItem(item.id);
    }
  }

  Future<void> _openAttachment(Attachment attachment) async {
    try {
      await ref
          .read(appStoreProvider.notifier)
          .openBlob(attachment.blobId, fileName: attachment.fileName);
    } catch (error) {
      if (!mounted) return;
      final s = AppStrings.of(context);
      final message = switch (error) {
        BlobCorruptedException() => s.attachmentCorrupted,
        BlobMissingException() => s.attachmentMissing,
        _ => s.couldNotOpenAttachment,
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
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
    final s = AppStrings.of(context);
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
                  tooltip: s.back,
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
                          ? s.noSavedItems
                          : s.itemsSaved(items.length),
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
                tooltip: s.searchInChat,
                isSelected: _searching,
                icon: const Icon(Icons.search, size: 21),
              ),
              if (!chat.isSaved)
                PopupMenuButton<String>(
                  tooltip: s.chatActions,
                  onSelected: (action) {
                    if (action == 'rename') _rename(chat);
                    if (action == 'delete') _deleteChat(chat);
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(value: 'rename', child: Text(s.rename)),
                    PopupMenuItem(value: 'delete', child: Text(s.delete)),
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
                hintText: s.searchInThisChat,
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                suffixIcon: IconButton(
                  onPressed: () {
                    _search.clear();
                    _results = null;
                    setState(() {});
                  },
                  tooltip: s.clearSearch,
                  icon: const Icon(Icons.close, size: 18),
                ),
              ),
            ),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Keep cards readable on wide windows: cap the content column
              // at 760 and align it to the right like outgoing chat messages.
              final left = constraints.maxWidth > _maxContentWidth + 32
                  ? constraints.maxWidth - _maxContentWidth - 16
                  : 16.0;
              return items.isEmpty
                  ? EmptyState(
                      icon: Icons.inbox_outlined,
                      title: s.nothingSavedYet,
                      message: s.pasteLinkOrNote,
                    )
                  : visibleItems.isEmpty
                  ? EmptyState(
                      icon: Icons.search_off,
                      title: s.noMatches,
                      message: s.tryAnotherWordOrTag,
                    )
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(left, 14, 16, 14),
                      itemCount: visibleItems.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = visibleItems[index];
                        return ItemCard(
                          item: item,
                          onDelete: () => _deleteItem(item.id),
                          onOpen: (attachment) => _openAttachment(attachment),
                          onSecondaryTapDown: (details) =>
                              _showItemMenu(item, details),
                        );
                      },
                    );
            },
          ),
        ),
        Composer(chat: chat),
      ],
    );
  }
}
