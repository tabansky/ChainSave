import 'package:favourites/core/crypto/key_manager.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/i18n/app_strings.dart';
import 'package:favourites/core/i18n/en.dart';
import 'package:favourites/core/store/app_store.dart';
import 'package:favourites/core/store/providers.dart';
import 'package:favourites/core/sync/identity.dart';
import 'package:favourites/core/sync/sync_crypto.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:favourites/features/settings/sync_section.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';

class _TestAppStore extends AppStore {
  @override
  Future<AppState> build() async => const AppState(chats: [], items: {});
}

Future<({AppDatabase db, MemorySecretStore store})> pumpSection(
  WidgetTester tester, {
  bool enabled = false,
}) async {
  final db = await createTestDatabase();
  final store = MemorySecretStore();
  final keyManager = KeyManager(store: store);
  final crypto = SyncCrypto(await SodiumInit.init());
  final identity = SyncIdentity(db: db, keyManager: keyManager, crypto: crypto);
  if (enabled) {
    await identity.beginEnable();
    await identity.confirmEnable();
  }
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
  return (db: db, store: store);
}

void main() {
  testWidgets('enable shows the recovery secret once and gates confirm', (
    tester,
  ) async {
    final scope = await pumpSection(tester);
    await tester.tap(find.text('Enable sync'));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^[0-9a-f]{64}$')), findsOneWidget);
    final confirm = find.widgetWithText(
      FilledButton,
      'I saved my recovery secret',
    );
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(await scope.store.read('favourites.sync.pending_enable'), isNull);
    expect(find.textContaining(RegExp(r'^[0-9a-f]{64}$')), findsNothing);
  });

  testWidgets('cancel abort leaves no identity', (tester) async {
    final scope = await pumpSection(tester);
    await tester.tap(find.text('Enable sync'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await scope.store.read('favourites.sync.space_hash_key'), isNull);
    expect(await scope.store.read('favourites.sync.pending_enable'), isNull);
  });

  testWidgets('invalid relay URL shows a localized error', (tester) async {
    await pumpSection(tester, enabled: true);
    await tester.enterText(find.byType(TextField), 'http://example.com');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text(const EnStrings().relayUrlInvalid), findsOneWidget);
  });

  testWidgets('valid loopback URL persists', (tester) async {
    final scope = await pumpSection(tester, enabled: true);
    await tester.enterText(find.byType(TextField), 'http://127.0.0.1:8080');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final row = await scope.db.select(scope.db.spaceConfigs).getSingle();
    expect(row.primaryRelayUrl, 'http://127.0.0.1:8080');
  });
}
