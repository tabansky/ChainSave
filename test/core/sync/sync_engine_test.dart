import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:chainsave/core/db/app_database.dart';
import 'package:chainsave/core/repositories/chat_repository.dart';
import 'package:chainsave/core/repositories/item_repository.dart';
import 'package:chainsave/core/sync/canonical_json.dart';
import 'package:chainsave/core/sync/change_set.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/manifest.dart';
import 'package:chainsave/core/sync/relay_client.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:chainsave/core/sync/sync_engine.dart';
import 'package:chainsave/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';
import '../../support/fake_relay_server.dart';

/// Counts pull/ack calls so tests can prove a failure stops before them.
class _SpyClient implements RelayClient {
  _SpyClient(this.inner);

  final RelayClient inner;
  int pulls = 0;
  int acks = 0;

  @override
  Future<void> ack(int seq) {
    acks++;
    return inner.ack(seq);
  }

  @override
  Future<RelayHead> heads() => inner.heads();

  @override
  Future<List<RelayChange>> pull({required int since, int limit = 100}) {
    pulls++;
    return inner.pull(since: since, limit: limit);
  }

  @override
  Future<int> push(ChangeSet changeSet) => inner.push(changeSet);
}

/// Fails the first ACK, then delegates, recording the sequences it was sent.
class _FlakyAckClient implements RelayClient {
  _FlakyAckClient(this.inner);

  final RelayClient inner;
  final List<int> acks = [];
  final List<int> pullSince = [];
  bool _failed = false;

  @override
  Future<void> ack(int seq) async {
    acks.add(seq);
    if (!_failed) {
      _failed = true;
      throw RelayProtocolError('ACK failed');
    }
    await inner.ack(seq);
  }

  @override
  Future<RelayHead> heads() => inner.heads();

  @override
  Future<List<RelayChange>> pull({required int since, int limit = 100}) {
    pullSince.add(since);
    return inner.pull(since: since, limit: limit);
  }

  @override
  Future<int> push(ChangeSet changeSet) => inner.push(changeSet);
}

/// Always returns the same change so the engine sees a non-increasing seq.
class _RepeatingPullClient implements RelayClient {
  _RepeatingPullClient(this.changeSet, this.seq);

  final ChangeSet changeSet;
  final int seq;

  @override
  Future<void> ack(int seq) async {}

  @override
  Future<RelayHead> heads() async => RelayHead(
    seq: seq,
    stateHash: changeSet.newStateHash,
    epoch: changeSet.epoch,
    schemaVersion: changeSet.schemaVersion,
  );

  @override
  Future<List<RelayChange>> pull({required int since, int limit = 100}) async =>
      [RelayChange(seq: seq, changeSet: changeSet)];

  @override
  Future<int> push(ChangeSet changeSet) async =>
      throw UnimplementedError('push is not used in this test');
}

void main() {
  final spaceHashKey = List.generate(32, (i) => i);
  final spaceKey = List.filled(32, 7);

  late SyncCrypto crypto;
  late FakeRelayServer relay;
  late AppDatabase dbA;
  late AppDatabase dbB;
  late HlcClock clockA;
  late HlcClock clockB;
  late HttpRelayClient clientA;
  late HttpRelayClient clientB;
  late SyncEngine engineA;
  late SyncEngine engineB;

  IdentityState identity(String deviceId, int seedByte) => IdentityState(
    spaceId: 'space-1',
    epoch: 0,
    deviceId: deviceId,
    deviceSignSeed: List.filled(32, seedByte),
    deviceWrapSecret: List.filled(32, seedByte + 1),
    spaceHashKey: spaceHashKey,
    spaceKeys: {0: spaceKey},
    ownerSignPub: List.filled(32, 9),
  );

  final identityA = identity('device-a', 11);
  final identityB = identity('device-b', 21);

  String hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  /// Empty space: no seeded chats, shared space id, both senders enrolled.
  Future<AppDatabase> bareDb(String spaceId) async {
    final db = await createTestDatabase();
    await db.delete(db.chats).go();
    await (db.update(db.spaceConfigs)..where((t) => t.id.equals(1))).write(
      SpaceConfigsCompanion(spaceId: Value(spaceId)),
    );
    for (final id in [identityA, identityB]) {
      await db
          .into(db.devicesCache)
          .insertOnConflictUpdate(
            DevicesCacheCompanion.insert(
              deviceId: id.deviceId,
              signPub: Value(hex(crypto.signPublicKey(id.deviceSignSeed))),
            ),
          );
    }
    return db;
  }

  Future<void> markAllDirty(AppDatabase db) async {
    for (final row in await db.select(db.chats).get()) {
      await db
          .into(db.syncDirty)
          .insertOnConflictUpdate(
            SyncDirtyCompanion.insert(entityType: 'chat', entityId: row.id),
          );
    }
    for (final row in await db.select(db.items).get()) {
      await db
          .into(db.syncDirty)
          .insertOnConflictUpdate(
            SyncDirtyCompanion.insert(entityType: 'item', entityId: row.id),
          );
    }
    for (final row in await db.select(db.attachments).get()) {
      await db
          .into(db.syncDirty)
          .insertOnConflictUpdate(
            SyncDirtyCompanion.insert(
              entityType: 'attachment',
              entityId: row.id,
            ),
          );
    }
  }

  Future<String> stateHash(AppDatabase db, IdentityState id) async {
    final manifest = await buildSyncManifest(
      db,
      spaceId: id.spaceId,
      spaceHashKey: id.spaceHashKey,
      epoch: id.epoch,
    );
    return manifest.stateHash(id.spaceHashKey);
  }

  Future<RelayCursorRow> cursor(AppDatabase db, Uri url) => (db.select(
    db.relayCursors,
  )..where((t) => t.relayUrl.equals(url.toString()))).getSingle();

  setUpAll(() async {
    // Two file databases per test produce an expected Drift warning.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    crypto = SyncCrypto(await SodiumInit.init());
  });

  setUp(() async {
    dbA = await bareDb('space-1');
    dbB = await bareDb('space-1');
    relay = FakeRelayServer(crypto: crypto);
    await relay.start();
    relay.registerDevice(
      identityA.deviceId,
      crypto.signPublicKey(identityA.deviceSignSeed),
    );
    relay.registerDevice(
      identityB.deviceId,
      crypto.signPublicKey(identityB.deviceSignSeed),
    );
    clockA = HlcClock(deviceId: identityA.deviceId);
    clockB = HlcClock(deviceId: identityB.deviceId);
    clientA = HttpRelayClient(
      baseUrl: relay.baseUri,
      identity: identityA,
      crypto: crypto,
    );
    clientB = HttpRelayClient(
      baseUrl: relay.baseUri,
      identity: identityB,
      crypto: crypto,
    );
    engineA = SyncEngine(db: dbA, crypto: crypto, clock: clockA);
    engineB = SyncEngine(db: dbB, crypto: crypto, clock: clockB);
  });

  tearDown(() => relay.close());

  test('A pushes, B pulls and applies, both converge', () async {
    await ChatRepository(dbA, clockA).create('Initial');
    await markAllDirty(dbA);
    await engineA.runOnce(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );
    final chat = await ChatRepository(dbA, clockA).create('Dev');
    await ItemRepository(dbA, clockA).add(chatId: chat.id, text: 'Привет');
    await engineA.runOnce(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );

    await engineB.runOnce(
      identity: identityB,
      relayUrl: relay.baseUri,
      client: clientB,
    );

    expect(await stateHash(dbB, identityB), await stateHash(dbA, identityA));
    expect((await cursor(dbB, relay.baseUri)).lastPulledSeq, 2);
    expect((await cursor(dbB, relay.baseUri)).lastAckSeq, 2);
  });

  test(
    'a run with an empty dirty queue and no local changes pushes nothing',
    () async {
      await engineA.runOnce(
        identity: identityA,
        relayUrl: relay.baseUri,
        client: clientA,
      );

      expect(relay.changes, isEmpty);
      final row = await cursor(dbA, relay.baseUri);
      expect(row.lastPulledSeq, 0);
      expect(row.lastAckSeq, 0);
    },
  );

  test(
    'a second run without edits neither pushes nor re-clears dirty',
    () async {
      await ChatRepository(dbA, clockA).create('Dev');
      await engineA.runOnce(
        identity: identityA,
        relayUrl: relay.baseUri,
        client: clientA,
      );
      expect(relay.changes, hasLength(1));
      expect(await dbA.select(dbA.syncDirty).get(), isEmpty);

      await engineA.runOnce(
        identity: identityA,
        relayUrl: relay.baseUri,
        client: clientA,
      );

      expect(relay.changes, hasLength(1));
      expect(relay.changes.single.seq, 1);
      expect(await dbA.select(dbA.syncDirty).get(), isEmpty);
      final row = await cursor(dbA, relay.baseUri);
      expect(row.lastPulledSeq, 1);
      expect(row.lastAckSeq, 1);
    },
  );

  test(
    'a tampered stored payload does not apply or advance the cursor',
    () async {
      final chat = await ChatRepository(dbA, clockA).create('Dev');
      await engineA.runOnce(
        identity: identityA,
        relayUrl: relay.baseUri,
        client: clientA,
      );
      await engineB.runOnce(
        identity: identityB,
        relayUrl: relay.baseUri,
        client: clientB,
      );
      expect((await cursor(dbB, relay.baseUri)).lastPulledSeq, 1);

      await ItemRepository(dbA, clockA).add(chatId: chat.id, text: 'Poison');
      await engineA.runOnce(
        identity: identityA,
        relayUrl: relay.baseUri,
        client: clientA,
      );
      relay.changes.last.payload['entities'] = 'not-a-list';

      final before = await dbB.select(dbB.items).get();
      await expectLater(
        engineB.runOnce(
          identity: identityB,
          relayUrl: relay.baseUri,
          client: clientB,
        ),
        throwsA(isA<ChangeSetCorrupted>()),
      );

      expect(await dbB.select(dbB.items).get(), before);
      final row = await cursor(dbB, relay.baseUri);
      expect(row.lastPulledSeq, 1);
      expect(row.lastAckSeq, 1);
    },
  );

  test('a future HLC quarantines the change and keeps the cursor', () async {
    final chat = await ChatRepository(dbA, clockA).create('Dev');
    await engineA.runOnce(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );
    await engineB.runOnce(
      identity: identityB,
      relayUrl: relay.baseUri,
      client: clientB,
    );

    await ItemRepository(dbA, clockA).add(chatId: chat.id, text: 'Future');
    await engineA.runOnce(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );
    final past = DateTime.now().subtract(const Duration(hours: 1));

    await expectLater(
      engineB.runOnce(
        identity: identityB,
        relayUrl: relay.baseUri,
        client: clientB,
        now: past,
      ),
      throwsA(isA<FutureHlcQuarantined>()),
    );

    final row = await cursor(dbB, relay.baseUri);
    expect(row.lastPulledSeq, 1);
    expect(row.lastAckSeq, 1);
  });

  test('a same-base state hash mismatch throws without ACK', () async {
    await ChatRepository(dbA, clockA).create('Dev');
    await engineA.runOnce(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );
    await engineB.runOnce(
      identity: identityB,
      relayUrl: relay.baseUri,
      client: clientB,
    );
    final baseHash = await stateHash(dbB, identityB);

    final built = await buildChangeSet(
      dbA,
      identity: identityA,
      crypto: crypto,
      baseStateHash: baseHash,
    );
    ChangeSet signed(String newStateHash) {
      final unsigned = ChangeSet(
        baseStateHash: built.baseStateHash,
        blobs: built.blobs,
        changeId: built.changeId,
        createdAt: built.createdAt,
        entities: built.entities,
        epoch: built.epoch,
        manifestDelta: built.manifestDelta,
        newStateHash: newStateHash,
        schemaVersion: built.schemaVersion,
        senderDeviceId: built.senderDeviceId,
        spaceId: built.spaceId,
        signature: const [],
        deltaEntities: built.deltaEntities,
      );
      return ChangeSet(
        baseStateHash: unsigned.baseStateHash,
        blobs: unsigned.blobs,
        changeId: unsigned.changeId,
        createdAt: unsigned.createdAt,
        entities: unsigned.entities,
        epoch: unsigned.epoch,
        manifestDelta: unsigned.manifestDelta,
        newStateHash: unsigned.newStateHash,
        schemaVersion: unsigned.schemaVersion,
        senderDeviceId: unsigned.senderDeviceId,
        spaceId: unsigned.spaceId,
        signature: crypto.sign(
          seed: identityA.deviceSignSeed,
          message: utf8.encode(canonicalJson(unsigned.toPayload())),
        ),
        deltaEntities: unsigned.deltaEntities,
      );
    }

    await clientA.push(signed('deadbeef'));

    final spy = _SpyClient(clientB);
    await expectLater(
      engineB.runOnce(
        identity: identityB,
        relayUrl: relay.baseUri,
        client: spy,
      ),
      throwsA(isA<StateHashMismatch>()),
    );

    final row = await cursor(dbB, relay.baseUri);
    expect(row.lastPulledSeq, 1);
    expect(row.lastAckSeq, 1);
    expect(spy.acks, 0);
  });

  test('a relay that went backwards requires repair before pull', () async {
    await ChatRepository(dbA, clockA).create('Dev');
    await engineA.runOnce(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );
    await engineB.runOnce(
      identity: identityB,
      relayUrl: relay.baseUri,
      client: clientB,
    );
    expect((await cursor(dbB, relay.baseUri)).lastPulledSeq, 1);

    relay.changes.clear();
    final spy = _SpyClient(clientB);
    await expectLater(
      engineB.runOnce(
        identity: identityB,
        relayUrl: relay.baseUri,
        client: spy,
      ),
      throwsA(isA<SyncRepairRequired>()),
    );
    expect(spy.pulls, 0);
    expect(spy.acks, 0);
  });

  test('a failed ACK is retried without re-applying the change', () async {
    await ChatRepository(dbA, clockA).create('Dev');
    await engineA.runOnce(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );

    final client = _FlakyAckClient(clientB);
    await expectLater(
      engineB.runOnce(
        identity: identityB,
        relayUrl: relay.baseUri,
        client: client,
      ),
      throwsA(isA<RelayProtocolError>()),
    );

    var row = await cursor(dbB, relay.baseUri);
    expect(row.lastPulledSeq, 1);
    expect(row.lastAckSeq, 0);
    expect(await dbB.select(dbB.chats).get(), hasLength(1));

    await engineB.runOnce(
      identity: identityB,
      relayUrl: relay.baseUri,
      client: client,
    );

    row = await cursor(dbB, relay.baseUri);
    expect(row.lastPulledSeq, 1);
    expect(row.lastAckSeq, 1);
    expect(client.acks, [1, 1]);
    expect(client.pullSince, [0, 1]);
    expect(await dbB.select(dbB.chats).get(), hasLength(1));
  });

  test('a non-increasing pull sequence is rejected', () async {
    await ChatRepository(dbA, clockA).create('Dev');
    await engineA.runOnce(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );
    final changeSet = ChangeSet.fromJson(relay.changes.single.payload);

    await expectLater(
      engineB.runOnce(
        identity: identityB,
        relayUrl: relay.baseUri,
        client: _RepeatingPullClient(changeSet, 1),
      ),
      throwsA(isA<RelayProtocolError>()),
    );
  });

  test('a remote future HLC advances the local clock', () async {
    final futureClock = HlcClock(
      deviceId: identityA.deviceId,
      now: () => DateTime.now().add(const Duration(minutes: 5)),
    );
    final chat = await ChatRepository(dbA, futureClock).create('Dev');
    await ItemRepository(dbA, futureClock).add(chatId: chat.id, text: 'Far');

    await engineA.runOnce(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );
    await engineB.runOnce(
      identity: identityB,
      relayUrl: relay.baseUri,
      client: clientB,
    );

    final remoteHlc = (await dbB.select(dbB.items).getSingle()).hlc;
    expect(clockB.next().text.compareTo(remoteHlc), greaterThan(0));
  });

  test('syncToHead returns the head seq and state hash', () async {
    await ChatRepository(dbA, clockA).create('Dev');

    final result = await engineA.syncToHead(
      identity: identityA,
      relayUrl: relay.baseUri,
      client: clientA,
    );

    expect(result.seq, 1);
    expect(result.stateHash, isNotEmpty);
  });

  test(
    'changing the relay URL pushes the full state to the new relay',
    () async {
      final chat = await ChatRepository(dbA, clockA).create('Dev');
      await ItemRepository(dbA, clockA).add(chatId: chat.id, text: 'Move');
      await markAllDirty(dbA);

      final relay2 = FakeRelayServer(crypto: crypto);
      await relay2.start();
      addTearDown(relay2.close);
      relay2.registerDevice(
        identityA.deviceId,
        crypto.signPublicKey(identityA.deviceSignSeed),
      );
      final clientA2 = HttpRelayClient(
        baseUrl: relay2.baseUri,
        identity: identityA,
        crypto: crypto,
      );

      await engineA.runOnce(
        identity: identityA,
        relayUrl: relay2.baseUri,
        client: clientA2,
      );

      expect(relay2.changes, hasLength(1));
      final entities =
          relay2.changes.single.payload['entities'] as List<Object?>;
      expect(entities, hasLength(2));
    },
  );
}
