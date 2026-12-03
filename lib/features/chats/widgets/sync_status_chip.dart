import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/store/providers.dart';
import '../../../core/sync/sync_controller.dart';
import '../../../shared/utils/sync_status.dart';

/// Compact sync state shown under the sidebar title.
class SyncStatusChip extends ConsumerWidget {
  const SyncStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final kind =
        ref.watch(syncStatusProvider).value?.kind ?? SyncStatusKind.localOnly;
    final label = syncStatusLabel(s, kind);
    final theme = Theme.of(context);
    final color = switch (kind) {
      SyncStatusKind.localOnly ||
      SyncStatusKind.relayUrlRequired ||
      SyncStatusKind.offline => theme.colorScheme.outline,
      SyncStatusKind.syncing || SyncStatusKind.clockSkew => Colors.amber,
      SyncStatusKind.synced => Colors.green,
      SyncStatusKind.error ||
      SyncStatusKind.relayFull ||
      SyncStatusKind.updateRequired ||
      SyncStatusKind.repairNeeded => theme.colorScheme.error,
    };

    return Tooltip(
      message: label,
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
