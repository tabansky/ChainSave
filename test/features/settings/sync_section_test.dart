import 'package:chainsave/core/crypto/key_manager.dart';
import 'package:chainsave/core/i18n/app_strings.dart';
import 'package:chainsave/core/i18n/en.dart';
import 'package:chainsave/core/store/app_store.dart';
import 'package:chainsave/core/store/providers.dart';
import 'package:chainsave/core/sync/change_set.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/relay_client.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:chainsave/core/time/hlc.dart';
import 'package:chainsave/features/settings/sync_section.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';

class _TestAppStore extends AppStore {
  @override
  Future<AppState> build() async => const AppState(chats: [], items: {});

  @override
  Future<void> reload() async {}
}

class _FakeRelayClient implements RelayClient {
  @override
  Future<RelayHead> heads() async =>
      const RelayHead(seq: 0, stateHash: null, epoch: 0, schemaVersion: 1);

  @override
  Future<List<RelayChange>> pull({required int since, int limit = 100}) async =>
      const [];

  @override
  Future<int> push(ChangeSet changeSet) async => 1;

  @override
  Future<void> ack(int seq) async {}
}

Future<void> pumpEnabledSection(WidgetTester tester) async {
  final db = await createTestDatabase();
  final keyManager = KeyManager(store: MemorySecretStore());
  final crypto = SyncCrypto(await SodiumInit.init());
  final identity = SyncIdentity(db: db, keyManager: keyManager, crypto: crypto);
  await identity.beginEnable();
  await identity.confirmEnable();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        keyManagerProvider.overrideWithValue(keyManager),
        syncCryptoProvider.overrideWith((ref) async => crypto),
        hlcClockProvider.overrideWith(
          (ref) async => HlcClock(deviceId: 'device-a'),
        ),
        appStoreProvider.overrideWith(_TestAppStore.new),
        relayClientFactoryProvider.overrideWithValue(
          (baseUrl, identity, crypto) => _FakeRelayClient(),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [AppStringsDelegate()],
        supportedLocales: const [Locale('en'), Locale('ru'), Locale('ro')],
        home: const Scaffold(body: SingleChildScrollView(child: SyncSection())),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the server URL field and device entry points', (
    tester,
  ) async {
    await pumpEnabledSection(tester);
    final s = const EnStrings();
    expect(find.text(s.relayUrl), findsOneWidget);
    expect(find.text(s.devices), findsOneWidget);
    expect(find.text(s.addDevice), findsOneWidget);
    expect(find.text(s.joinSpace), findsOneWidget);
  });

  testWidgets('join a space asks to confirm replacing local data', (
    tester,
  ) async {
    await pumpEnabledSection(tester);
    final s = const EnStrings();
    await tester.tap(find.text(s.joinSpace));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(s.joinSpaceWarning), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, s.joinSpaceConfirm),
      findsOneWidget,
    );
    await tester.tap(find.text(s.cancel));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('server URL label is localized as Server URL', (tester) async {
    await pumpEnabledSection(tester);
    expect(find.text('Server URL'), findsOneWidget);
  });
}
