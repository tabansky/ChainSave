import 'dart:async';

import 'package:favourites/core/crypto/key_manager.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/store/app_store.dart';
import 'package:favourites/core/store/providers.dart';
import 'package:favourites/core/sync/change_set.dart';
import 'package:favourites/core/sync/identity.dart';
import 'package:favourites/core/sync/relay_client.dart';
import 'package:favourites/core/sync/sync_controller.dart';
import 'package:favourites/core/sync/sync_crypto.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';
import '../../support/fake_relay_server.dart';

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
}
