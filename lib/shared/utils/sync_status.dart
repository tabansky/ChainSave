import '../../core/i18n/app_strings.dart';
import '../../core/sync/sync_controller.dart';

String syncStatusLabel(AppStrings strings, SyncStatusKind kind) => switch (kind) {
  SyncStatusKind.localOnly => strings.syncStatusLocalOnly,
  SyncStatusKind.relayUrlRequired => strings.syncStatusRelayUrlRequired,
  SyncStatusKind.syncing => strings.syncStatusSyncing,
  SyncStatusKind.synced => strings.syncStatusSynced,
  SyncStatusKind.offline => strings.syncStatusOffline,
  SyncStatusKind.error => strings.syncStatusError,
  SyncStatusKind.relayFull => strings.syncStatusRelayFull,
  SyncStatusKind.updateRequired => strings.syncStatusUpdateRequired,
  SyncStatusKind.clockSkew => strings.syncStatusClockSkew,
  SyncStatusKind.repairNeeded => strings.syncStatusRepairNeeded,
};
