import 'package:favourites/core/i18n/en.dart';
import 'package:favourites/core/store/app_store.dart';
import 'package:favourites/core/store/providers.dart';
import 'package:favourites/core/sync/sync_controller.dart';
import 'package:favourites/features/chats/chat_list_panel.dart';
import 'package:favourites/features/chats/widgets/sync_status_chip.dart';
import 'package:favourites/shared/utils/sync_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSyncController extends SyncController {
  _FakeSyncController(this.kind);
  final SyncStatusKind kind;

  @override
  Future<SyncStatus> build() async => SyncStatus(kind: kind);
}

class _TestAppStore extends AppStore {
  @override
  Future<AppState> build() async => const AppState(chats: [], items: {});

  @override
  Future<void> reload() async {}
}

Widget chip(SyncStatusKind kind) => ProviderScope(
  key: ValueKey(kind),
  overrides: [
    syncStatusProvider.overrideWith(() => _FakeSyncController(kind)),
  ],
  child: const MaterialApp(
    home: Scaffold(body: SyncStatusChip()),
  ),
);

void main() {
  testWidgets('renders every status label', (tester) async {
    for (final kind in SyncStatusKind.values) {
      await tester.pumpWidget(chip(kind));
      await tester.pumpAndSettle();
      final label = syncStatusLabel(const EnStrings(), kind);
      expect(find.text(label), findsOneWidget);
      expect(find.byTooltip(label), findsOneWidget);
    }
  });

  testWidgets('chat list header shows the chip instead of the static text', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith(_TestAppStore.new),
          syncStatusProvider.overrideWith(
            () => _FakeSyncController(SyncStatusKind.synced),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: ChatListPanel())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SyncStatusChip), findsOneWidget);
    expect(find.text('Synced'), findsOneWidget);
    expect(find.text(const EnStrings().localOnly), findsNothing);
  });
}
