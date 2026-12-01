import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/store/app_store.dart';
import '../../shared/widgets/empty_state.dart';
import 'chat_list_panel.dart';
import 'chat_view_panel.dart';

/// Telegram-like master/detail: two panes on wide screens, list → chat on narrow.
class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key, this.chatId});

  final String? chatId;

  static const wideBreakpoint = 900.0;

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  static const _minSidebarWidth = 240.0;
  static const _maxSidebarWidth = 440.0;

  double _sidebarWidth = 320;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(appStoreProvider);
    if (async.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (async.hasError) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Cannot open the local database.\n'
              'Check that the OS keyring is unlocked.\n\n${async.error}',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final data = async.requireValue;
    final chatId = widget.chatId;
    final chat = chatId == null ? null : data.chatById(chatId);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (chat != null) context.go('/');
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= ChatsScreen.wideBreakpoint;

              if (wide) {
                return Row(
                  children: [
                    SizedBox(
                      key: const Key('sidebar-panel'),
                      width: _sidebarWidth,
                      child: ChatListPanel(selectedChatId: chat?.id),
                    ),
                    _SidebarDivider(
                      onDrag: (delta) => setState(() {
                        _sidebarWidth = (_sidebarWidth + delta).clamp(
                          _minSidebarWidth,
                          _maxSidebarWidth,
                        );
                      }),
                    ),
                    Expanded(
                      child: chat == null
                          ? const EmptyState(
                              icon: Icons.forum_outlined,
                              title: 'Pick a chat',
                              message: 'Your saved items stay on this device.',
                            )
                          : ChatViewPanel(chat: chat),
                    ),
                  ],
                );
              }

              if (chat == null) {
                return ChatListPanel(selectedChatId: null);
              }
              return ChatViewPanel(chat: chat, showBack: true);
            },
          ),
        ),
      ),
    );
  }
}

class _SidebarDivider extends StatelessWidget {
  const _SidebarDivider({required this.onDrag});

  final ValueChanged<double> onDrag;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        key: const Key('sidebar-divider'),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) => onDrag(details.delta.dx),
        child: SizedBox(
          width: 7,
          child: Center(
            child: Container(
              width: 1,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
      ),
    );
  }
}
