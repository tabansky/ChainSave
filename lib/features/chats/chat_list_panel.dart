import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/store/app_store.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/name_dialog.dart';
import 'widgets/chat_tile.dart';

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
    final name = await showNameDialog(
      context,
      title: 'New chat',
      confirmLabel: 'Create',
    );
    if (name == null || !mounted) return;
    final chat = await ref.read(appStoreProvider.notifier).createChat(name);
    if (mounted) context.go('/?chat=${chat.id}');
  }

  @override
  Widget build(BuildContext context) {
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
                        'Favourites',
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
                      tooltip: 'New chat',
                      icon: const Icon(Icons.add, size: 22),
                    ),
                    IconButton(
                      onPressed: () => ref
                          .read(themeModeProvider.notifier)
                          .toggle(Theme.of(context).brightness),
                      tooltip: theme.brightness == Brightness.dark
                          ? 'Switch to light theme'
                          : 'Switch to dark theme',
                      icon: Icon(
                        theme.brightness == Brightness.dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        size: 20,
                      ),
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
                        'Local only · private on this device',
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
                  decoration: const InputDecoration(
                    hintText: 'Search chats',
                    prefixIcon: Icon(Icons.search, size: 20),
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
                    title: query.isEmpty ? 'No chats yet' : 'No chats found',
                    message: query.isEmpty
                        ? 'Create a chat to start saving.'
                        : 'Try a different name.',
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
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
