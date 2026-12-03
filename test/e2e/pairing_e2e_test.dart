import 'dart:io';

import 'package:chainsave/core/crypto/key_manager.dart';
import 'package:chainsave/core/db/app_database.dart';
import 'package:chainsave/core/pairing/pairing_client.dart';
import 'package:chainsave/core/pairing/pairing_controller.dart';
import 'package:chainsave/core/pairing/pairing_crypto.dart';
import 'package:chainsave/core/pairing/pairing_state.dart';
import 'package:chainsave/core/pairing/snapshot_codec.dart';
import 'package:chainsave/core/repositories/chat_repository.dart';
import 'package:chainsave/core/repositories/item_repository.dart';
import 'package:chainsave/core/store/app_store.dart';
import 'package:chainsave/core/store/providers.dart';
import 'package:chainsave/core/sync/control_plane_client.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/relay_client.dart';
import 'package:chainsave/core/sync/signed_http.dart';
import 'package:chainsave/core/sync/sync_controller.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:chainsave/core/sync/sync_engine.dart';
import 'package:chainsave/core/time/hlc.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../helpers/test_database.dart';

class _TestAppStore extends AppStore {
  int reloads = 0;

  @override
  Future<AppState> build() async => const AppState(chats: [], items: {});

  @override
  Future<void> reload() async => reloads++;
}

class _Client {
  _Client({
    required this.db,
    required this.identityRepository,
    required this.clock,
    required this.sync,
    required this.controller,
    required this.appStore,
    this.identity,
    this.savedChatId,
  });

  final AppDatabase db;
  final SyncIdentity identityRepository;
  final HlcClock clock;
  final SyncController sync;
  final PairingController controller;
  final _TestAppStore appStore;
  final IdentityState? identity;
  final String? savedChatId;
}

Future<ProviderContainer> _container({
  required AppDatabase db,
  required KeyManager keyManager,
  required SyncCrypto crypto,
}) async {
  final container = ProviderContainer.test(
    overrides: [
      databaseProvider.overrideWith((ref) async => db),
      keyManagerProvider.overrideWithValue(keyManager),
      syncCryptoProvider.overrideWith((ref) async => crypto),
      hlcClockProvider.overrideWith(
        (ref) async => HlcClock(deviceId: await keyManager.deviceId()),
      ),
      appStoreProvider.overrideWith(() => _TestAppStore()),
    ],
  );
  addTearDown(container.dispose);
  await container.read(syncStatusProvider.future);
  return container;
}

PairingController _pairingController({
  required PairingRole role,
  required AppDatabase db,
  required KeyManager keyManager,
  required SyncIdentity identityRepository,
  required SyncCrypto crypto,
  required HlcClock clock,
  required SyncController sync,
  Future<void> Function()? reloadAppStore,
}) => PairingController(
  role: role,
  db: db,
  keyManager: keyManager,
  identityRepository: identityRepository,
  pairingClientFactory: (baseUrl, identity) => HttpPairingClient(
    http: SignedHttp(baseUrl: baseUrl, identity: identity, crypto: crypto),
  ),
  pairingCrypto: PairingCrypto(crypto),
  crypto: crypto,
  snapshotCodec: SnapshotCodec(crypto),
  syncEngine: SyncEngine(db: db, crypto: crypto, clock: clock),
  syncController: sync,
  controlPlaneFactory: (baseUrl, identity, crypto) => ControlPlaneClient(
    http: SignedHttp(baseUrl: baseUrl, identity: identity, crypto: crypto),
    identity: identity,
  ),
  relayClientFactory: (baseUrl, identity, crypto) =>
      HttpRelayClient(baseUrl: baseUrl, identity: identity, crypto: crypto),
  pollInterval: const Duration(milliseconds: 100),
  reloadAppStore: reloadAppStore,
);

Future<_Client> _source(SyncCrypto crypto, String backendUrl) async {
  final db = await createTestDatabase();
  final keyManager = KeyManager(store: MemorySecretStore());
  final identityRepository = SyncIdentity(
    db: db,
    keyManager: keyManager,
    crypto: crypto,
  );
  final container = await _container(
    db: db,
    keyManager: keyManager,
    crypto: crypto,
  );
  final clock = await container.read(hlcClockProvider.future);
  final sync = container.read(syncStatusProvider.notifier);
  final appStore = container.read(appStoreProvider.notifier) as _TestAppStore;

  final artifacts = await sync.beginEnable();
  await sync.confirmEnable();
  final identity = (await identityRepository.load())!;
  await ControlPlaneClient(
    http: SignedHttp(
      baseUrl: Uri.parse(backendUrl),
      identity: identity,
      crypto: crypto,
    ),
    identity: identity,
  ).ensureOwnerRegistration(
    spaceId: identity.spaceId,
    ownerSignPub: identity.ownerSignPub,
    cert: artifacts.cert,
    envelope: artifacts.keyEnvelope,
    recoveryBundle: artifacts.recoveryBundleCiphertext,
  );

  final saved = await (db.select(
    db.chats,
  )..where((table) => table.isSaved.equals(true))).getSingle();
  await ItemRepository(db, clock).add(
    chatId: saved.id,
    text: 'Pairing bootstrap alpha',
    tags: ['pairing', 'alpha'],
  );
  final research = await ChatRepository(db, clock).create('Research');
  await ItemRepository(
    db,
    clock,
  ).add(chatId: research.id, text: 'Pre-pairing research note', tags: ['beta']);

  await (db.update(db.spaceConfigs)..where((table) => table.id.equals(1)))
      .write(SpaceConfigsCompanion(primaryRelayUrl: Value(backendUrl)));

  return _Client(
    db: db,
    identityRepository: identityRepository,
    clock: clock,
    sync: sync,
    controller: _pairingController(
      role: PairingRole.source,
      db: db,
      keyManager: keyManager,
      identityRepository: identityRepository,
      crypto: crypto,
      clock: clock,
      sync: sync,
    ),
    identity: identity,
    savedChatId: saved.id,
    appStore: appStore,
  );
}

Future<_Client> _target(
  SyncCrypto crypto, {
  bool withExistingIdentity = false,
}) async {
  final db = await createTestDatabase();
  final keyManager = KeyManager(store: MemorySecretStore());
  final identityRepository = SyncIdentity(
    db: db,
    keyManager: keyManager,
    crypto: crypto,
  );
  final container = await _container(
    db: db,
    keyManager: keyManager,
    crypto: crypto,
  );
  final clock = await container.read(hlcClockProvider.future);
  final sync = container.read(syncStatusProvider.notifier);
  final appStore = container.read(appStoreProvider.notifier) as _TestAppStore;
  if (withExistingIdentity) {
    await sync.beginEnable();
    await sync.confirmEnable();
  }

  return _Client(
    db: db,
    identityRepository: identityRepository,
    clock: clock,
    sync: sync,
    controller: _pairingController(
      role: PairingRole.target,
      db: db,
      keyManager: keyManager,
      identityRepository: identityRepository,
      crypto: crypto,
      clock: clock,
      sync: sync,
      reloadAppStore: appStore.reload,
    ),
    appStore: appStore,
  );
}

Future<void> _waitFor(
  bool Function() ready, {
  required String label,
  required PairingController source,
  required PairingController target,
}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!ready()) {
    for (final controller in [source, target]) {
      if (controller.state.phase == PairingPhase.failed) {
        fail('$label failed: ${controller.state.error}');
      }
    }
    if (DateTime.now().isAfter(deadline)) {
      fail(
        'Timed out waiting for $label '
        '(source: ${source.state.phase}, target: ${target.state.phase})',
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

void main() {
  final backendUrl = Platform.environment['BACKEND_URL'];
  late SyncCrypto crypto;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    crypto = SyncCrypto(await SodiumInit.init());
  });

  test(
    'two clients pair and the target receives the space',
    () async {
      final url = backendUrl!;
      final source = await _source(crypto, url);
      final target = await _target(crypto, withExistingIdentity: true);
      addTearDown(source.controller.dispose);
      addTearDown(target.controller.dispose);

      expect(await target.identityRepository.load(), isNotNull);

      final code = await target.controller.startTarget(serverUrl: url);
      await source.controller.startSource(serverUrl: url, code: code);

      await _waitFor(
        () =>
            source.controller.state.sas != null &&
            target.controller.state.sas != null,
        label: 'both sides to show a SAS',
        source: source.controller,
        target: target.controller,
      );
      expect(source.controller.state.sas, target.controller.state.sas);

      await source.controller.confirmSas();
      await target.controller.confirmSas();
      await _waitFor(
        () =>
            source.controller.state.phase == PairingPhase.complete &&
            target.controller.state.phase == PairingPhase.complete,
        label: 'both sides to complete',
        source: source.controller,
        target: target.controller,
      );

      final joined = await target.identityRepository.load();
      expect(joined, isNotNull);
      expect(joined!.spaceId, source.identity!.spaceId);
      expect(target.appStore.reloads, greaterThan(0));

      final sourceChats = await source.db.select(source.db.chats).get();
      final targetChats = await target.db.select(target.db.chats).get();
      expect(
        {for (final chat in targetChats) chat.id: chat.name},
        {for (final chat in sourceChats) chat.id: chat.name},
      );
      expect(
        targetChats.any((chat) => chat.name == 'Saved' && chat.isSaved),
        isTrue,
      );

      final sourceItems = await source.db.select(source.db.items).get();
      final targetItems = await target.db.select(target.db.items).get();
      expect(
        {
          for (final item in targetItems)
            item.id: [item.chatId, item.itemText, item.createdAt, item.deleted],
        },
        {
          for (final item in sourceItems)
            item.id: [item.chatId, item.itemText, item.createdAt, item.deleted],
        },
      );

      final sourceTags = await source.db.select(source.db.itemTags).get();
      final targetTags = await target.db.select(target.db.itemTags).get();
      expect(
        {
          for (final tag in targetTags)
            '${tag.itemId}/${tag.tagNormalized}': tag.tagName,
        },
        {
          for (final tag in sourceTags)
            '${tag.itemId}/${tag.tagNormalized}': tag.tagName,
        },
      );

      final sourceRepo = ItemRepository(source.db, source.clock);
      final targetRepo = ItemRepository(target.db, target.clock);
      final savedChatId = source.savedChatId!;
      final sourceHits = await sourceRepo.search(savedChatId, 'bootstrap');
      final targetHits = await targetRepo.search(savedChatId, 'bootstrap');
      expect(sourceHits, isNotEmpty);
      expect(
        {for (final item in targetHits) item.id},
        {for (final item in sourceHits) item.id},
      );

      final freshId = (await ItemRepository(source.db, source.clock).add(
        chatId: savedChatId,
        text: 'Post pairing delta',
        tags: ['fresh'],
      )).id;
      await source.sync.syncNow();
      await target.sync.syncNow();

      final fresh = await (target.db.select(
        target.db.items,
      )..where((table) => table.id.equals(freshId))).getSingle();
      expect(fresh.itemText, 'Post pairing delta');
      expect(fresh.deleted, isFalse);
      final freshTags = await (target.db.select(
        target.db.itemTags,
      )..where((table) => table.itemId.equals(freshId))).get();
      expect(freshTags.map((tag) => tag.tagNormalized), contains('fresh'));
      final freshHits = await targetRepo.search(savedChatId, 'delta');
      expect(freshHits.map((item) => item.id), contains(freshId));

      // target -> source: the source must trust the newly paired device.
      final backId = (await ItemRepository(target.db, target.clock).add(
        chatId: savedChatId,
        text: 'Target pairing delta',
        tags: ['back'],
      )).id;
      await target.sync.syncNow();
      await source.sync.syncNow();

      final back = await (source.db.select(
        source.db.items,
      )..where((table) => table.id.equals(backId))).getSingle();
      expect(back.itemText, 'Target pairing delta');
      expect(back.deleted, isFalse);
      final backTags = await (source.db.select(
        source.db.itemTags,
      )..where((table) => table.itemId.equals(backId))).get();
      expect(backTags.map((tag) => tag.tagNormalized), contains('back'));

      // Drain any run scheduled by the end of pairing before teardown.
      await source.sync.syncNow();
    },
    skip: backendUrl == null ? 'Set BACKEND_URL to run the e2e test' : null,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
