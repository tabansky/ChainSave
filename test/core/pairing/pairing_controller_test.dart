import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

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
import 'package:chainsave/core/sync/change_set.dart';
import 'package:chainsave/core/sync/control_plane_client.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/manifest.dart';
import 'package:chainsave/core/sync/relay_client.dart';
import 'package:chainsave/core/sync/signed_http.dart';
import 'package:chainsave/core/sync/sync_controller.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:chainsave/core/sync/sync_engine.dart';
import 'package:chainsave/core/time/hlc.dart';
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

class _NoopControlPlaneClient extends ControlPlaneClient {
  _NoopControlPlaneClient({required super.http, required super.identity});

  @override
  Future<void> ensureOwnerRegistration({
    required String spaceId,
    required List<int> ownerSignPub,
    required DeviceCert cert,
    required List<int> envelope,
    required List<int> recoveryBundle,
  }) async {}
}

class _FakeControlPlaneClient extends ControlPlaneClient {
  _FakeControlPlaneClient({
    required super.http,
    required super.identity,
    required this.backend,
  });

  final _FakeBackend backend;

  @override
  Future<SpaceInfo> getSpace(String spaceId) async {
    final space = backend.space;
    if (space == null || space.spaceId != spaceId) {
      throw BackendNotFound('Space is missing');
    }
    return space;
  }

  @override
  Future<List<DeviceCert>> roster(String spaceId) async =>
      backend.roster.values.toList();

  @override
  Future<Uint8List> envelope(String spaceId) async {
    final envelope = backend.envelopes[identity.deviceId];
    if (envelope == null) throw BackendNotFound('Envelope is missing');
    return Uint8List.fromList(envelope);
  }

  @override
  Future<void> ensureOwnerRegistration({
    required String spaceId,
    required List<int> ownerSignPub,
    required DeviceCert cert,
    required List<int> envelope,
    required List<int> recoveryBundle,
  }) async {}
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

class _FakeSession {
  _FakeSession({
    required this.code,
    required this.deviceId,
    required this.signPub,
    required this.wrapPub,
    required this.ephemeralPub,
    required this.deviceName,
    required this.platform,
  });

  final String code;
  final String deviceId;
  final List<int> signPub;
  final List<int> wrapPub;
  final List<int> ephemeralPub;
  final String? deviceName;
  final String? platform;

  String state = 'created';
  String? spaceId;
  String? sourceDeviceId;
  List<int>? sourceEphemeralPub;
  List<int>? sourceProbe;
  List<int>? targetProbe;
  DeviceCert? cert;
  int? snapshotSeq;
  int? chunkCount;
  String? plaintextDigest;
  SnapshotMeta? snapshot;
  final chunks = <Uint8List>[];

  TargetDevice get target => TargetDevice(
    deviceId: deviceId,
    deviceSignPub: _hex(signPub),
    deviceWrapPub: _hex(wrapPub),
    ephemeralPub: _hex(ephemeralPub),
    deviceName: deviceName,
    platform: platform,
    targetProbe: targetProbe == null ? null : base64Encode(targetProbe!),
  );
}

class _FakeBackend {
  int _next = 0;
  final sessions = <String, _FakeSession>{};
  final envelopes = <String, List<int>>{};
  final roster = <String, DeviceCert>{};
  SpaceInfo? space;
  bool tamperTargetProbe = false;
  bool tamperTargetWrapPub = false;
  bool tamperManifestDigest = false;

  PairingCreated create({
    required String deviceId,
    required List<int> deviceSignPub,
    required List<int> deviceWrapPub,
    required List<int> ephemeralPub,
    String? deviceName,
    String? platform,
  }) {
    final id = 'pairing-${++_next}';
    final code = 'ABCDE-${_next.toString().padLeft(5, '0')}';
    sessions[id] = _FakeSession(
      code: code,
      deviceId: deviceId,
      signPub: deviceSignPub,
      wrapPub: deviceWrapPub,
      ephemeralPub: ephemeralPub,
      deviceName: deviceName,
      platform: platform,
    );
    return PairingCreated(
      pairingId: id,
      code: code,
      expiresAt: DateTime.now().millisecondsSinceEpoch + 60000,
    );
  }

  _FakeSession session(String pairingId) {
    final session = sessions[pairingId];
    if (session == null) throw BackendNotFound('Pairing is missing');
    return session;
  }
}

class _FakePairingClient implements PairingClient {
  _FakePairingClient(this.backend, this.identity);

  final _FakeBackend backend;
  final IdentityState identity;

  @override
  Future<PairingCreated> create({
    required String deviceId,
    required List<int> deviceSignPub,
    required List<int> deviceWrapPub,
    required List<int> ephemeralPub,
    String? deviceName,
    String? platform,
  }) async => backend.create(
    deviceId: deviceId,
    deviceSignPub: deviceSignPub,
    deviceWrapPub: deviceWrapPub,
    ephemeralPub: ephemeralPub,
    deviceName: deviceName,
    platform: platform,
  );

  @override
  Future<PairingJoin> join({
    required String code,
    required List<int> ephemeralPub,
  }) async {
    _FakeSession? match;
    for (final session in backend.sessions.values) {
      if (session.code == code) {
        match = session;
        break;
      }
    }
    if (match == null || match.state != 'created') {
      throw BackendNotFound('Pairing code is invalid');
    }
    match
      ..state = 'joined'
      ..spaceId = identity.spaceId
      ..sourceDeviceId = identity.deviceId
      ..sourceEphemeralPub = ephemeralPub;
    return PairingJoin(
      pairingId: backend.sessions.entries
          .firstWhere((entry) => identical(entry.value, match))
          .key,
      spaceId: identity.spaceId,
      state: match.state,
      target: match.target,
      expiresAt: DateTime.now().millisecondsSinceEpoch + 60000,
    );
  }

  @override
  Future<void> putSourceProbe({
    required String pairingId,
    required List<int> probe,
  }) async {
    final session = backend.session(pairingId);
    session.sourceProbe = probe;
    if (session.targetProbe != null) session.state = 'probes_ready';
  }

  @override
  Future<void> putTargetProbe({
    required String pairingId,
    required List<int> probe,
  }) async {
    final session = backend.session(pairingId);
    session.targetProbe = probe;
    if (session.sourceProbe != null) session.state = 'probes_ready';
  }

  @override
  Future<PairingPoll> poll(String pairingId) async {
    final session = backend.session(pairingId);
    return PairingPoll(
      state: session.state,
      spaceId: session.spaceId,
      sourceDeviceId: session.sourceDeviceId,
      sourceEphemeralPub: session.sourceEphemeralPub == null
          ? null
          : _hex(session.sourceEphemeralPub!),
      sourceProbe: session.sourceProbe == null
          ? null
          : base64Encode(session.sourceProbe!),
      targetDeviceId: session.deviceId,
      cert: session.cert,
      snapshotSeq: session.snapshotSeq,
      expiresAt: DateTime.now().millisecondsSinceEpoch + 60000,
    );
  }

  @override
  Future<PairingStatus> status(String pairingId) async {
    final session = backend.session(pairingId);
    var probe = session.targetProbe;
    if (backend.tamperTargetProbe && probe != null) {
      final copy = Uint8List.fromList(probe);
      copy[0] ^= 1;
      probe = copy;
    }
    final wrapPub = backend.tamperTargetWrapPub
        ? [for (final byte in session.wrapPub) byte ^ 1]
        : session.wrapPub;
    return PairingStatus(
      state: session.state,
      target: TargetDevice(
        deviceId: session.deviceId,
        deviceSignPub: _hex(session.signPub),
        deviceWrapPub: _hex(wrapPub),
        ephemeralPub: _hex(session.ephemeralPub),
        targetProbe: probe == null ? null : base64Encode(probe),
      ),
      expiresAt: DateTime.now().millisecondsSinceEpoch + 60000,
    );
  }

  @override
  Future<void> authorize({
    required String pairingId,
    required DeviceCert cert,
    required List<int> envelope,
    required int snapshotSeq,
  }) async {
    final session = backend.session(pairingId);
    session
      ..cert = cert
      ..snapshotSeq = snapshotSeq
      ..state = 'authorized';
    backend.envelopes[cert.deviceId] = envelope;
    backend.roster[cert.deviceId] = cert;
  }

  @override
  Future<void> uploadChunk({
    required String pairingId,
    required int index,
    required List<int> chunk,
  }) async {
    final session = backend.session(pairingId);
    if (index != session.chunks.length) {
      throw BackendConflict('Chunk is out of order');
    }
    session.chunks.add(Uint8List.fromList(chunk));
  }

  @override
  Future<void> finalize({
    required String pairingId,
    required int chunkCount,
    required String plaintextDigest,
    required SnapshotMeta snapshot,
  }) async {
    final session = backend.session(pairingId);
    if (chunkCount != session.chunks.length) {
      throw BackendConflict('Chunk count does not match');
    }
    session
      ..chunkCount = chunkCount
      ..plaintextDigest = plaintextDigest
      ..snapshot = snapshot
      ..state = 'ready';
  }

  @override
  Future<SnapshotManifest> snapshotManifest(String pairingId) async {
    final session = backend.session(pairingId);
    final digest = backend.tamperManifestDigest
        ? List.filled(64, '0').join()
        : session.plaintextDigest!;
    return SnapshotManifest(
      chunkCount: session.chunkCount!,
      plaintextDigest: digest,
      snapshot: session.snapshot!,
    );
  }

  @override
  Future<Uint8List> downloadChunk({
    required String pairingId,
    required int index,
  }) async => backend.session(pairingId).chunks[index];

  @override
  Future<void> complete(String pairingId) async {
    backend.session(pairingId).state = 'complete';
  }

  @override
  Future<void> cancel(String pairingId, {bool asTarget = false}) async {
    backend.session(pairingId).state = 'cancelled';
  }
}

class _SourceFixture {
  _SourceFixture({
    required this.controller,
    required this.identityRepository,
    required this.db,
    required this.identity,
    required this.sync,
    required this.clock,
  });

  final PairingController controller;
  final SyncIdentity identityRepository;
  final AppDatabase db;
  final IdentityState identity;
  final SyncController sync;
  final HlcClock clock;
}

class _TargetFixture {
  _TargetFixture({
    required this.controller,
    required this.identityRepository,
    required this.db,
    required this.sync,
    required this.clock,
    required this.appStore,
  });

  final PairingController controller;
  final SyncIdentity identityRepository;
  final AppDatabase db;
  final SyncController sync;
  final HlcClock clock;
  final _TestAppStore appStore;
}

Future<PairingController> _controller({
  required PairingRole role,
  required AppDatabase db,
  required KeyManager keyManager,
  required SyncIdentity identityRepository,
  required SyncCrypto crypto,
  required HlcClock clock,
  required SyncController syncController,
  required _FakeBackend backend,
  required ControlPlaneClientFactory controlPlaneFactory,
  required RelayClientFactory relayClientFactory,
  Future<void> Function()? sweepOrphanBlobs,
  Future<void> Function()? reloadAppStore,
}) async => PairingController(
  role: role,
  db: db,
  keyManager: keyManager,
  identityRepository: identityRepository,
  pairingClientFactory: (_, identity) => _FakePairingClient(backend, identity),
  pairingCrypto: PairingCrypto(crypto),
  crypto: crypto,
  snapshotCodec: SnapshotCodec(crypto),
  syncEngine: SyncEngine(db: db, crypto: crypto, clock: clock),
  syncController: syncController,
  controlPlaneFactory: controlPlaneFactory,
  relayClientFactory: relayClientFactory,
  pollInterval: const Duration(milliseconds: 2),
  sweepOrphanBlobs: sweepOrphanBlobs,
  reloadAppStore: reloadAppStore,
);

Future<({_SourceFixture fixture, _FakeBackend backend, FakeRelayServer relay})>
_source({bool largeSnapshot = false}) async {
  final crypto = SyncCrypto(await SodiumInit.init());
  final db = await createTestDatabase();
  final keyManager = KeyManager(store: MemorySecretStore());
  final identityRepository = SyncIdentity(
    db: db,
    keyManager: keyManager,
    crypto: crypto,
  );
  final relay = FakeRelayServer(crypto: crypto);
  await relay.start();
  addTearDown(relay.close);
  final container = ProviderContainer.test(
    overrides: [
      databaseProvider.overrideWith((ref) async => db),
      keyManagerProvider.overrideWithValue(keyManager),
      syncCryptoProvider.overrideWith((ref) async => crypto),
      hlcClockProvider.overrideWith(
        (ref) async => HlcClock(deviceId: await keyManager.deviceId()),
      ),
      relayClientFactoryProvider.overrideWithValue(
        (baseUrl, identity, crypto) => HttpRelayClient(
          baseUrl: baseUrl,
          identity: identity,
          crypto: crypto,
        ),
      ),
      controlPlaneClientFactoryProvider.overrideWithValue(
        (baseUrl, identity, crypto) => _NoopControlPlaneClient(
          http: SignedHttp(
            baseUrl: baseUrl,
            identity: identity,
            crypto: crypto,
          ),
          identity: identity,
        ),
      ),
      appStoreProvider.overrideWith(() => _TestAppStore()),
    ],
  );
  addTearDown(container.dispose);

  await container.read(syncStatusProvider.future);
  final sync = container.read(syncStatusProvider.notifier);
  await sync.beginEnable();
  await sync.confirmEnable();
  final identity = (await identityRepository.load())!;
  relay.registerDevice(
    identity.deviceId,
    crypto.signPublicKey(identity.deviceSignSeed),
  );

  final clock = await container.read(hlcClockProvider.future);
  final chat = await ChatRepository(db, clock).create('Dev');
  final items = ItemRepository(db, clock);
  if (largeSnapshot) {
    final random = Random(42);
    final text = StringBuffer();
    for (var index = 0; index < 3 * 1024 * 1024; index++) {
      text.writeCharCode(33 + random.nextInt(94));
    }
    await items.add(chatId: chat.id, text: text.toString(), tags: ['large']);
  } else {
    await items.add(chatId: chat.id, text: 'Paired item', tags: ['pairing']);
  }

  final backend = _FakeBackend()
    ..space = SpaceInfo(
      spaceId: identity.spaceId,
      ownerSignPub: _hex(identity.ownerSignPub),
      epoch: identity.epoch,
      headSeq: 0,
      schemaVersion: syncSchemaVersion,
    )
    ..roster[identity.deviceId] = (await identityRepository.loadCert())!;

  final controller = await _controller(
    role: PairingRole.source,
    db: db,
    keyManager: keyManager,
    identityRepository: identityRepository,
    crypto: crypto,
    clock: clock,
    syncController: sync,
    backend: backend,
    controlPlaneFactory: (baseUrl, identity, crypto) => _NoopControlPlaneClient(
      http: SignedHttp(baseUrl: baseUrl, identity: identity, crypto: crypto),
      identity: identity,
    ),
    relayClientFactory: container.read(relayClientFactoryProvider),
  );

  return (
    fixture: _SourceFixture(
      controller: controller,
      identityRepository: identityRepository,
      db: db,
      identity: identity,
      sync: sync,
      clock: clock,
    ),
    backend: backend,
    relay: relay,
  );
}

Future<_TargetFixture> _target(
  SyncCrypto crypto,
  _FakeBackend backend, {
  Future<void> Function()? sweepOrphanBlobs,
  Future<void> Function()? reloadAppStore,
  bool withExistingIdentity = false,
  RelayClientFactory? relayClientFactory,
}) async {
  final db = await createTestDatabase();
  final keyManager = KeyManager(store: MemorySecretStore());
  final identityRepository = SyncIdentity(
    db: db,
    keyManager: keyManager,
    crypto: crypto,
  );
  final appStore = _TestAppStore();
  final container = ProviderContainer.test(
    overrides: [
      databaseProvider.overrideWith((ref) async => db),
      keyManagerProvider.overrideWithValue(keyManager),
      syncCryptoProvider.overrideWith((ref) async => crypto),
      hlcClockProvider.overrideWith(
        (ref) async => HlcClock(deviceId: await keyManager.deviceId()),
      ),
      relayClientFactoryProvider.overrideWithValue(
        relayClientFactory ??
            (baseUrl, identity, crypto) => HttpRelayClient(
              baseUrl: baseUrl,
              identity: identity,
              crypto: crypto,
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
          backend: backend,
        ),
      ),
      appStoreProvider.overrideWith(() => appStore),
    ],
  );
  addTearDown(container.dispose);
  await container.read(syncStatusProvider.future);
  final sync = container.read(syncStatusProvider.notifier);
  final clock = await container.read(hlcClockProvider.future);
  if (withExistingIdentity) {
    await sync.beginEnable();
    await sync.confirmEnable();
  }

  final controller = await _controller(
    role: PairingRole.target,
    db: db,
    keyManager: keyManager,
    identityRepository: identityRepository,
    crypto: crypto,
    clock: clock,
    syncController: sync,
    backend: backend,
    controlPlaneFactory: (baseUrl, identity, crypto) => _FakeControlPlaneClient(
      http: SignedHttp(baseUrl: baseUrl, identity: identity, crypto: crypto),
      identity: identity,
      backend: backend,
    ),
    relayClientFactory: container.read(relayClientFactoryProvider),
    sweepOrphanBlobs: sweepOrphanBlobs,
    reloadAppStore: reloadAppStore ?? appStore.reload,
  );

  return _TargetFixture(
    controller: controller,
    identityRepository: identityRepository,
    db: db,
    sync: sync,
    clock: clock,
    appStore: appStore,
  );
}

Future<void> _waitFor(
  bool Function() condition, {
  required String label,
}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for $label');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Future<void> _waitForSas(_SourceFixture source, _TargetFixture target) async {
  await _waitFor(
    () =>
        source.controller.state.sas != null &&
        target.controller.state.sas != null,
    label: 'both sides to show a SAS',
  );
}

Future<void> _pumpToComplete(
  _SourceFixture source,
  _TargetFixture target,
) async {
  await _waitFor(
    () =>
        target.controller.state.phase == PairingPhase.complete &&
        source.controller.state.phase == PairingPhase.complete,
    label: 'both sides to complete',
  );
}

void main() {
  late SyncCrypto crypto;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  test('target create -> join -> probes -> sas -> authorized -> import -> '
      'complete', () async {
    final source = await _source();
    final target = await _target(crypto, source.backend);
    addTearDown(source.fixture.controller.cancel);
    addTearDown(target.controller.cancel);

    final code = await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );
    await source.fixture.controller.startSource(
      serverUrl: source.relay.baseUri.toString(),
      code: code,
    );
    await _waitForSas(source.fixture, target);

    expect(source.fixture.controller.state.sas, isNotNull);
    expect(source.fixture.controller.state.sas, target.controller.state.sas);

    await source.fixture.controller.confirmSas();
    await source.fixture.controller.confirmSas();
    await target.controller.confirmSas();
    await _pumpToComplete(source.fixture, target);

    expect(target.controller.state.phase, PairingPhase.complete);
    final joined = await target.identityRepository.load();
    expect(joined!.spaceId, source.fixture.identity.spaceId);
    expect(target.controller.state.sent, target.controller.state.total);
    expect(target.controller.state.total, greaterThan(0));

    final chats = await target.db.select(target.db.chats).get();
    expect(chats.map((chat) => chat.name), contains('Dev'));
    expect(target.appStore.reloads, greaterThan(0));
  });

  test('a reload failure after apply still completes the join', () async {
    final source = await _source();
    final target = await _target(
      crypto,
      source.backend,
      reloadAppStore: () async => throw StateError('reload failed'),
    );
    addTearDown(source.fixture.controller.cancel);
    addTearDown(target.controller.cancel);

    final code = await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );
    await source.fixture.controller.startSource(
      serverUrl: source.relay.baseUri.toString(),
      code: code,
    );
    await _waitForSas(source.fixture, target);
    await source.fixture.controller.confirmSas();
    await target.controller.confirmSas();
    await _pumpToComplete(source.fixture, target);

    expect(target.controller.state.phase, PairingPhase.complete);
    expect(await target.identityRepository.load(), isNotNull);
  });

  test('target pauses an existing run before replacing local state', () async {
    final source = await _source();
    final targetRelay = FakeRelayServer(crypto: crypto);
    await targetRelay.start();
    addTearDown(targetRelay.close);
    final gate = _HeadsGate();
    final target = await _target(
      crypto,
      source.backend,
      withExistingIdentity: true,
      relayClientFactory: (baseUrl, identity, crypto) => _GatedRelayClient(
        HttpRelayClient(baseUrl: baseUrl, identity: identity, crypto: crypto),
        gate,
      ),
    );
    addTearDown(source.fixture.controller.cancel);
    addTearDown(target.controller.cancel);

    final targetIdentity = (await target.identityRepository.load())!;
    targetRelay.registerDevice(
      targetIdentity.deviceId,
      crypto.signPublicKey(targetIdentity.deviceSignSeed),
    );

    final block = Completer<void>();
    gate
      ..block = block
      ..entered = Completer<void>();
    await target.sync.setRelayUrl(targetRelay.baseUri.toString());
    await gate.entered!.future;

    final code = await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );
    await source.fixture.controller.startSource(
      serverUrl: source.relay.baseUri.toString(),
      code: code,
    );
    await _waitForSas(source.fixture, target);
    await source.fixture.controller.confirmSas();
    await target.controller.confirmSas();
    await _waitFor(
      () => target.controller.state.phase == PairingPhase.applying,
      label: 'the target to reach apply',
    );

    // The source chat must not exist while the old run is still in flight.
    final before = await target.db.select(target.db.chats).get();
    expect(before.map((chat) => chat.name), isNot(contains('Dev')));
    expect(target.controller.state.phase, PairingPhase.applying);

    block.complete();
    await _pumpToComplete(source.fixture, target);

    final after = await target.db.select(target.db.chats).get();
    expect(after.map((chat) => chat.name), contains('Dev'));
    expect(target.appStore.reloads, greaterThan(0));
  });

  test('a multi-chunk snapshot imports with matching progress', () async {
    final source = await _source(largeSnapshot: true);
    final target = await _target(crypto, source.backend);
    addTearDown(source.fixture.controller.cancel);
    addTearDown(target.controller.cancel);

    final code = await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );
    await source.fixture.controller.startSource(
      serverUrl: source.relay.baseUri.toString(),
      code: code,
    );
    await _waitForSas(source.fixture, target);
    await source.fixture.controller.confirmSas();
    await target.controller.confirmSas();
    await _pumpToComplete(source.fixture, target);

    expect(source.fixture.controller.state.total, greaterThan(1));
    expect(
      source.fixture.controller.state.sent,
      source.fixture.controller.state.total,
    );
    expect(
      target.controller.state.total,
      source.fixture.controller.state.total,
    );
    expect(target.controller.state.sent, target.controller.state.total);

    final items = await target.db.select(target.db.items).get();
    expect(
      items.any((item) => item.itemText?.length == 3 * 1024 * 1024),
      isTrue,
    );
  });

  test('dispose cancels a waiting flow and closes the stream', () async {
    final source = await _source();
    final target = await _target(crypto, source.backend);
    final closed = Completer<void>();
    final subscription = target.controller.states.listen(
      (_) {},
      onDone: closed.complete,
    );
    addTearDown(subscription.cancel);
    await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );

    await target.controller.dispose();
    await target.controller.dispose();
    await closed.future.timeout(const Duration(seconds: 2));
    expect(target.controller.state.phase, isNot(PairingPhase.failed));
  });

  test('states is a broadcast stream', () async {
    final source = await _source();
    final target = await _target(crypto, source.backend);
    addTearDown(target.controller.cancel);
    expect(target.controller.states.isBroadcast, isTrue);
    final phases = <PairingPhase>[];
    final subscription = target.controller.states.listen(
      (state) => phases.add(state.phase),
    );
    addTearDown(subscription.cancel);
    await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );
    await _waitFor(
      () => phases.contains(PairingPhase.waitingForPeer),
      label: 'a waitingForPeer emission',
    );
  });

  test('confirmSas is only valid once a SAS is waiting', () async {
    final source = await _source();
    final target = await _target(crypto, source.backend);
    addTearDown(target.controller.cancel);
    await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );
    expect(target.controller.state.phase, PairingPhase.waitingForPeer);
    await expectLater(
      target.controller.confirmSas(),
      throwsA(isA<StateError>()),
    );
    expect(target.controller.state.phase, PairingPhase.waitingForPeer);
  });

  test('a wrong code fails the source with a user-safe error', () async {
    final source = await _source();
    final target = await _target(crypto, source.backend);
    addTearDown(source.fixture.controller.cancel);
    addTearDown(target.controller.cancel);
    final code = await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );
    await expectLater(
      source.fixture.controller.startSource(
        serverUrl: source.relay.baseUri.toString(),
        code: '$code-wrong',
      ),
      throwsA(isA<BackendNotFound>()),
    );
    expect(source.fixture.controller.state.phase, PairingPhase.failed);
    expect(source.fixture.controller.state.error, isNotNull);
  });

  test('a tampered target probe fails the source', () async {
    final source = await _source();
    final target = await _target(crypto, source.backend);
    addTearDown(source.fixture.controller.cancel);
    addTearDown(target.controller.cancel);
    source.backend.tamperTargetProbe = true;
    final code = await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );
    await source.fixture.controller.startSource(
      serverUrl: source.relay.baseUri.toString(),
      code: code,
    );
    await _waitFor(
      () => source.fixture.controller.state.phase == PairingPhase.failed,
      label: 'the source to reject the probe',
    );
    expect(source.fixture.controller.state.error, isNotNull);
  });

  test('a substituted target wrap key fails the source', () async {
    final source = await _source();
    final target = await _target(crypto, source.backend);
    addTearDown(source.fixture.controller.cancel);
    addTearDown(target.controller.cancel);
    source.backend.tamperTargetWrapPub = true;
    final code = await target.controller.startTarget(
      serverUrl: source.relay.baseUri.toString(),
    );
    await source.fixture.controller.startSource(
      serverUrl: source.relay.baseUri.toString(),
      code: code,
    );
    await _waitFor(
      () => source.fixture.controller.state.phase == PairingPhase.failed,
      label: 'the source to reject the substituted wrap key',
    );
    expect(source.fixture.controller.state.error, isNotNull);
  });

  test(
    'the source trusts the joined target so target changes sync back',
    () async {
      final source = await _source();
      final target = await _target(crypto, source.backend);
      addTearDown(source.fixture.controller.cancel);
      addTearDown(target.controller.cancel);

      final code = await target.controller.startTarget(
        serverUrl: source.relay.baseUri.toString(),
      );
      await source.fixture.controller.startSource(
        serverUrl: source.relay.baseUri.toString(),
        code: code,
      );
      await _waitForSas(source.fixture, target);
      await source.fixture.controller.confirmSas();
      await target.controller.confirmSas();
      await _pumpToComplete(source.fixture, target);

      final joined = (await target.identityRepository.load())!;
      source.relay.registerDevice(
        joined.deviceId,
        crypto.signPublicKey(joined.deviceSignSeed),
      );
      await source.fixture.sync.setRelayUrl(source.relay.baseUri.toString());

      final chat = await ChatRepository(
        target.db,
        target.clock,
      ).create('Target chat');
      final item = await ItemRepository(
        target.db,
        target.clock,
      ).add(chatId: chat.id, text: 'Written by the target', tags: ['back']);
      await target.sync.syncNow();
      await source.fixture.sync.syncNow();

      final received = await (source.fixture.db.select(
        source.fixture.db.items,
      )..where((table) => table.id.equals(item.id))).getSingle();
      expect(received.itemText, 'Written by the target');
      expect(received.chatId, chat.id);
    },
  );

  test(
    'a corrupted snapshot digest fails the target and runs no sweep',
    () async {
      final source = await _source();
      var swept = false;
      final target = await _target(
        crypto,
        source.backend,
        sweepOrphanBlobs: () async => swept = true,
      );
      addTearDown(source.fixture.controller.cancel);
      addTearDown(target.controller.cancel);
      source.backend.tamperManifestDigest = true;
      final code = await target.controller.startTarget(
        serverUrl: source.relay.baseUri.toString(),
      );
      await source.fixture.controller.startSource(
        serverUrl: source.relay.baseUri.toString(),
        code: code,
      );
      await _waitForSas(source.fixture, target);
      await source.fixture.controller.confirmSas();
      await target.controller.confirmSas();
      await _waitFor(
        () => target.controller.state.phase == PairingPhase.failed,
        label: 'the target to reject the snapshot',
      );
      expect(target.controller.state.error, isNotNull);
      expect(swept, isFalse);
      expect(await target.identityRepository.load(), isNull);
    },
  );
}

String _hex(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
