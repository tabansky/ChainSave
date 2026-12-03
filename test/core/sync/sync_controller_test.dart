import 'dart:async';

import 'package:chainsave/core/crypto/key_manager.dart';
import 'package:chainsave/core/db/app_database.dart';
import 'package:chainsave/core/repositories/chat_repository.dart';
import 'package:chainsave/core/repositories/item_repository.dart';
import 'package:chainsave/core/store/app_store.dart';
import 'package:chainsave/core/store/providers.dart';
import 'package:chainsave/core/sync/canonical_json.dart';
import 'package:chainsave/core/sync/change_set.dart';
import 'package:chainsave/core/sync/control_plane_client.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/relay_client.dart';
import 'package:chainsave/core/sync/signed_http.dart';
import 'package:chainsave/core/sync/sync_controller.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:chainsave/core/time/hlc.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';
import '../../support/fake_relay_server.dart';

class _RegistrationCounter {
  int calls = 0;
}

class _FakeControlPlaneClient extends ControlPlaneClient {
  _FakeControlPlaneClient({
    required super.http,
    required super.identity,
    required this.counter,
  });

  final _RegistrationCounter counter;

  @override
  Future<void> ensureOwnerRegistration({
    required String spaceId,
    required List<int> ownerSignPub,
    required DeviceCert cert,
    required List<int> envelope,
    required List<int> recoveryBundle,
  }) async {
    counter.calls++;
  }
}

class _TestAppStore extends AppStore {
  int reloads = 0;

  @override
  Future<AppState> build() async => const AppState(chats: [], items: {});

  @override
  Future<void> reload() async => reloads++;
}

/// Lets a test hold one `heads()` call open so a run stays in flight.
class _HeadsGate {
  Completer<void>? block;
  Completer<void>? entered;
}

class _GatedRelayClient implements RelayClient {
  _GatedRelayClient(this.inner, this.gate);

  final RelayClient inner;
  final _HeadsGate gate;

  @override
  Future<RelayHead> heads() async {
    final block = gate.block;
    if (block != null) {
      gate.block = null;
      gate.entered?.complete();
      await block.future;
    }
    return inner.heads();
  }

  @override
  Future<int> push(ChangeSet changeSet) => inner.push(changeSet);

  @override
  Future<List<RelayChange>> pull({required int since, int limit = 100}) =>
      inner.pull(since: since, limit: limit);

  @override
  Future<void> ack(int seq) => inner.ack(seq);
}

void main() {
  late AppDatabase db;
  late MemorySecretStore store;
  late KeyManager keyManager;
  late SyncCrypto crypto;
  late FakeRelayServer relay;
  late _TestAppStore appStore;
  late _HeadsGate headsGate;
  late _RegistrationCounter registrations;
  late ProviderContainer container;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  setUp(() async {
    db = await createTestDatabase();
    store = MemorySecretStore();
    keyManager = KeyManager(store: store);
    relay = FakeRelayServer(crypto: crypto);
    await relay.start();
    addTearDown(relay.close);
    appStore = _TestAppStore();
    headsGate = _HeadsGate();
    registrations = _RegistrationCounter();
    container = ProviderContainer.test(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        keyManagerProvider.overrideWithValue(keyManager),
        syncCryptoProvider.overrideWith((ref) async => crypto),
        hlcClockProvider.overrideWith(
          (ref) async => HlcClock(deviceId: 'test-device'),
        ),
        relayClientFactoryProvider.overrideWithValue(
          (baseUrl, identity, crypto) => _GatedRelayClient(
            HttpRelayClient(
              baseUrl: baseUrl,
              identity: identity,
              crypto: crypto,
            ),
            headsGate,
          ),
        ),
        controlPlaneClientFactoryProvider.overrideWithValue(
          (baseUrl, identity, crypto) => _FakeControlPlaneClient(
            http: SignedHttp(
              baseUrl: baseUrl,
              identity: identity,
              crypto: crypto,
            ),
            identity: identity,
            counter: registrations,
          ),
        ),
        appStoreProvider.overrideWith(() => appStore),
      ],
    );
  });

  /// Enables sync through the controller and enrolls the device on [relay].
  Future<SyncController> enable() async {
    await container.read(syncStatusProvider.future);
    final controller = container.read(syncStatusProvider.notifier);
    final artifacts = await controller.beginEnable();
    expect(artifacts.recoverySecret, isNotNull);
    await controller.confirmEnable();
    final identity = await SyncIdentity(
      db: db,
      keyManager: keyManager,
      crypto: crypto,
    ).load();
    relay.registerDevice(
      identity!.deviceId,
      crypto.signPublicKey(identity.deviceSignSeed),
    );
    return controller;
  }

  /// Writes a joined (non-owner) identity and enrolls it on [relay].
  Future<void> joinExistingSpace() async {
    final repository = SyncIdentity(
      db: db,
      keyManager: keyManager,
      crypto: crypto,
    );
    final deviceId = await keyManager.deviceId();
    final space = await db.select(db.spaceConfigs).getSingle();
    final signSeed = List<int>.filled(32, 3);
    final cert = createPeerCert(
      spaceId: space.spaceId,
      deviceId: deviceId,
      issuerDeviceId: 'owner-device',
      issuerSeed: List<int>.filled(32, 8),
      signPub: crypto.signPublicKey(signSeed),
      wrapPub: List<int>.filled(32, 4),
    );
    await repository.writeJoinedIdentity(
      spaceId: space.spaceId,
      ownerSignPub: crypto.signPublicKey(List<int>.filled(32, 7)),
      deviceSignSeed: signSeed,
      deviceWrapSecret: List<int>.filled(32, 4),
      spaceHashKey: List<int>.filled(32, 5),
      spaceKeys: {0: List<int>.filled(32, 6)},
      cert: cert,
    );
    relay.registerDevice(deviceId, crypto.signPublicKey(signSeed));
  }

  SyncStatusKind kind() => container.read(syncStatusProvider).requireValue.kind;

  test('backoff caps at 60 seconds', () {
    expect(
      [for (var i = 0; i < 8; i++) syncBackoff(i).inSeconds],
      [2, 4, 8, 16, 32, 60, 60, 60],
    );
  });

  test('enable, set relay URL and sync reach synced', () async {
    final controller = await enable();

    await controller.setRelayUrl(relay.baseUri.toString());
    await controller.syncNow();

    final status = await container.read(syncStatusProvider.future);
    expect(status.kind, SyncStatusKind.synced);
    expect(status.relayUrl, relay.baseUri.toString());
    expect(appStore.reloads, greaterThan(0));
  });

  test('relay URL change marks every entity dirty', () async {
    final clock = HlcClock(deviceId: 'seed-device');
    final chat = await ChatRepository(db, clock).create('Seed');
    final item = await ItemRepository(
      db,
      clock,
    ).add(chatId: chat.id, text: 'Note');

    final controller = await enable();
    await db.delete(db.syncDirty).go();

    // An unreachable relay keeps the queue intact while we inspect it.
    await controller.setRelayUrl('http://127.0.0.1:1');

    final dirty = await db.select(db.syncDirty).get();
    final entities = dirty.map((row) => (row.entityType, row.entityId));
    expect(entities, contains(('chat', chat.id)));
    expect(entities, contains(('item', item.id)));
  });

  test('setting the same relay URL again keeps the queue untouched', () async {
    final controller = await enable();
    await db.delete(db.syncDirty).go();
    const url = 'http://127.0.0.1:1';

    await controller.setRelayUrl(url);
    expect(await db.select(db.syncDirty).get(), isNotEmpty);

    await db.delete(db.syncDirty).go();
    await controller.setRelayUrl(url);
    expect(await db.select(db.syncDirty).get(), isEmpty);
  });

  test('changing the relay URL waits for an in-flight run', () async {
    final controller = await enable();
    final clock = HlcClock(deviceId: 'seed-device');
    final chat = await ChatRepository(db, clock).create('Dev');
    await ItemRepository(db, clock).add(chatId: chat.id, text: 'Note');

    final block = Completer<void>();
    headsGate
      ..block = block
      ..entered = Completer<void>();

    await controller.setRelayUrl(relay.baseUri.toString());
    await headsGate.entered!.future;

    final relay2 = FakeRelayServer(crypto: crypto);
    await relay2.start();
    addTearDown(relay2.close);
    final identity = await SyncIdentity(
      db: db,
      keyManager: keyManager,
      crypto: crypto,
    ).load();
    relay2.registerDevice(
      identity!.deviceId,
      crypto.signPublicKey(identity.deviceSignSeed),
    );

    final changing = controller.setRelayUrl(relay2.baseUri.toString());
    await pumpEventQueue();
    block.complete();
    await changing;
    await controller.syncNow();

    expect(relay2.changes, hasLength(1));
    final entities = relay2.changes.single.payload['entities'] as List<Object?>;
    final everyEntity =
        (await db.select(db.chats).get()).length +
        (await db.select(db.items).get()).length +
        (await db.select(db.attachments).get()).length;
    expect(entities, hasLength(everyEntity));
    expect(await db.select(db.syncDirty).get(), isEmpty);
    expect(kind(), SyncStatusKind.synced);
  });

  test('relay failures map to status kinds', () async {
    final controller = await enable();
    await controller.setRelayUrl(relay.baseUri.toString());
    await controller.syncNow();

    const cases = [
      (507, SyncStatusKind.relayFull),
      (426, SyncStatusKind.updateRequired),
      (409, SyncStatusKind.repairNeeded),
      (401, SyncStatusKind.error),
      (503, SyncStatusKind.error),
    ];
    for (final (httpStatus, expected) in cases) {
      relay.failNextWith(httpStatus);
      await controller.syncNow();
      expect(kind(), expected, reason: 'HTTP $httpStatus');
    }

    await controller.setRelayUrl('http://127.0.0.1:1');
    await controller.syncNow();
    expect(kind(), SyncStatusKind.offline);
  });

  test('withSyncPaused blocks runs until the action completes', () async {
    final controller = await enable();
    await controller.setRelayUrl(relay.baseUri.toString());
    await controller.syncNow();
    registrations.calls = 0;

    final order = <String>[];
    final paused = controller.withSyncPaused(() async {
      order.add('start');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      order.add('end');
    });
    await pumpEventQueue();

    // A trigger during the pause must not start a concurrent run.
    await controller.syncNow();
    expect(order, ['start']);
    expect(registrations.calls, 0);

    await paused;
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (registrations.calls < 1) {
      if (DateTime.now().isAfter(deadline)) fail('post-pause run never started');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await pumpEventQueue();

    expect(order, ['start', 'end']);
    expect(registrations.calls, 1);
  });

  test('a queued run cannot start once withSyncPaused has begun', () async {
    final controller = await enable();
    await controller.setRelayUrl(relay.baseUri.toString());
    await controller.syncNow();
    registrations.calls = 0;

    final block = Completer<void>();
    headsGate
      ..block = block
      ..entered = Completer<void>();

    // Start a run and hold it in heads(), then queue a second trigger that
    // waits for the first run to finish.
    final first = controller.syncNow();
    await headsGate.entered!.future;
    final queued = controller.syncNow();

    var callsAtActionStart = -1;
    var callsDuringAction = -1;
    final paused = controller.withSyncPaused(() async {
      callsAtActionStart = registrations.calls;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      callsDuringAction = registrations.calls;
    });
    await pumpEventQueue();

    block.complete();
    await Future.wait([first, queued, paused]);

    expect(callsAtActionStart, greaterThan(0));
    expect(callsDuringAction, callsAtActionStart);
  });

  test('owner identity registers once per run', () async {
    final controller = await enable();
    await controller.setRelayUrl(relay.baseUri.toString());
    await controller.syncNow();

    registrations.calls = 0;
    await controller.syncNow();
    expect(registrations.calls, 1);
  });

  test('joined identity skips owner registration', () async {
    await joinExistingSpace();
    final controller = container.read(syncStatusProvider.notifier);
    await container.read(syncStatusProvider.future);
    await controller.setRelayUrl(relay.baseUri.toString());
    await controller.syncNow();
    await controller.syncNow();

    expect(registrations.calls, 0);
  });

  test('rebindAfterJoin picks up an identity written after build', () async {
    await container.read(syncStatusProvider.future);
    final controller = container.read(syncStatusProvider.notifier);
    expect(kind(), SyncStatusKind.localOnly);

    await joinExistingSpace();
    await controller.setRelayUrl(relay.baseUri.toString());
    await controller.rebindAfterJoin();
    await controller.syncNow();

    expect(kind(), SyncStatusKind.synced);
    expect(
      container.read(syncStatusProvider).requireValue.relayUrl,
      relay.baseUri.toString(),
    );
    expect(appStore.reloads, greaterThan(0));
  });

  test('registration rejects a cert for another device', () async {
    final controller = await enable();
    await controller.syncNow();
    registrations.calls = 0;

    final deviceId = await keyManager.deviceId();
    final space = await db.select(db.spaceConfigs).getSingle();
    final foreign = createPeerCert(
      spaceId: space.spaceId,
      deviceId: 'other-device',
      issuerDeviceId: null,
      issuerSeed: List<int>.filled(32, 8),
      signPub: List<int>.filled(32, 1),
      wrapPub: List<int>.filled(32, 2),
    );
    await (db.update(
      db.devicesCache,
    )..where((table) => table.deviceId.equals(deviceId))).write(
      DevicesCacheCompanion(cert: Value(canonicalJson(foreign.toJson()))),
    );

    await controller.setRelayUrl(relay.baseUri.toString());
    await controller.syncNow();

    expect(registrations.calls, 0);
    expect(kind(), SyncStatusKind.error);
  });
}
