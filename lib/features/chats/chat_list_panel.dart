import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/models/chat.dart';
import '../../core/store/app_store.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/name_dialog.dart';
import 'widgets/chat_tile.dart';

RelativeRect _menuPosition(BuildContext context, Offset globalPosition) {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  return RelativeRect.fromRect(
    Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
    Offset.zero & overlay.size,
  );
}

class ChatListPanel extends ConsumerStatefulWidget {
  const ChatListPanel({super.key, this.selectedChatId});

  final String? selectedChatId;

  @override
  ConsumerState<ChatListPanel> createState() => _ChatListPanelState();
}

class _ChatListPanelState extends ConsumerState<ChatListPanel> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _createChat() async {
    final s = AppStrings.of(context);
    final name = await showNameDialog(
      context,
      title: s.createChatTitle,
      confirmLabel: s.create,
    );
    if (name == null || !mounted) return;
    final chat = await ref.read(appStoreProvider.notifier).createChat(name);
    if (mounted) context.go('/?chat=${chat.id}');
  }

  Future<void> _showChatMenu(Chat chat, TapDownDetails details) async {
    final s = AppStrings.of(context);
    final action = await showMenu<String>(
      context: context,
      position: _menuPosition(context, details.globalPosition),
      items: [
        PopupMenuItem(value: 'rename', child: Text(s.rename)),
        PopupMenuItem(value: 'delete', child: Text(s.delete)),
      ],
    );
    if (action == null || !mounted) return;

    if (action == 'rename') {
      final name = await showNameDialog(
        context,
        title: s.renameChat,
        confirmLabel: s.save,
        initialValue: chat.name,
      );
      if (name == null || !mounted) return;
      try {
        await ref.read(appStoreProvider.notifier).renameChat(chat.id, name);
      } catch (_) {
        if (mounted) _showSnack(s.couldNotSaveSettings);
      }
    } else if (action == 'delete') {
      final confirmed = await confirmDelete(
        context,
        title: s.deleteChatTitle,
        message: s.deleteChatMessage(chat.name),
      );
      if (!confirmed || !mounted) return;
      try {
        await ref.read(appStoreProvider.notifier).deleteChat(chat.id);
        if (mounted && widget.selectedChatId == chat.id) context.go('/');
      } catch (_) {
        if (mounted) _showSnack(s.couldNotSaveSettings);
      }
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(appStoreProvider).value;
    final query = _search.text.trim().toLowerCase();
    final chats = state?.sortedChats().where((chat) {
      return query.isEmpty || chat.name.toLowerCase().contains(query);
    }).toList();

    return ColoredBox(
      color: scheme.surfaceContainerLow,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.favourites,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _createChat,
                      tooltip: s.newChat,
                      icon: const Icon(Icons.add, size: 22),
                    ),
                    IconButton(
                      onPressed: () => context.push('/settings'),
                      tooltip: s.settings,
                      icon: const Icon(Icons.settings_outlined, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        s.localOnly,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: s.searchChats,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: chats == null
                ? const Center(child: CircularProgressIndicator())
                : chats.isEmpty
                ? EmptyState(
                    icon: Icons.search_off,
                    title: query.isEmpty ? s.noChatsYet : s.noChatsFound,
                    message: query.isEmpty
                        ? s.createChatToStart
                        : s.tryDifferentName,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
                    itemCount: chats.length,
                    itemBuilder: (context, index) {
                      final chat = chats[index];
                      final items = state!.itemsFor(chat.id);
                      return ChatTile(
                        chat: chat,
                        lastItem: items.isEmpty ? null : items.first,
                        itemCount: items.length,
                        selected: chat.id == widget.selectedChatId,
                        onTap: () => context.go('/?chat=${chat.id}'),
                        onSecondaryTapDown: chat.isSaved
                            ? null
                            : (details) => _showChatMenu(chat, details),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
