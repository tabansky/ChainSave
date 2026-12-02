import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/models/chat.dart';
import '../../../core/models/item.dart';
import '../../../shared/utils/time.dart';

class ChatTile extends StatelessWidget {
  const ChatTile({
    super.key,
    required this.chat,
    required this.lastItem,
    required this.itemCount,
    required this.selected,
    required this.onTap,
    this.onSecondaryTapDown,
  });

  final Chat chat;
  final Item? lastItem;
  final int itemCount;
  final bool selected;
  final VoidCallback onTap;
  final void Function(TapDownDetails)? onSecondaryTapDown;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final preview = _preview(lastItem, s);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: MouseRegion(
        key: const Key('chat-tile-cursor'),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onSecondaryTapDown: onSecondaryTapDown,
          child: Material(
            color: selected
                ? scheme.surfaceContainerHighest
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: onTap,
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: chat.isSaved
                          ? scheme.primary.withValues(alpha: 0.14)
                          : scheme.surfaceContainerHighest,
                      child: Icon(
                        chat.isSaved
                            ? Icons.bookmark_outline
                            : Icons.folder_outlined,
                        size: 20,
                        color: chat.isSaved
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  chat.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (lastItem != null)
                                Text(
                                  formatTimestamp(
                                    lastItem!.createdAt,
                                    strings: s,
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _preview(Item? item, AppStrings strings) {
    if (item == null) return strings.noSavedItems;
    if (item.text != null) return item.text!;
    if (item.title != null) return item.title!;
    if (item.url != null) return item.url!;
    if (item.attachments.isNotEmpty) return item.attachments.first.fileName;
    return strings.noSavedItems;
  }
}
