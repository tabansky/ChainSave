import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../crypto/key_manager.dart';
import '../db/app_database.dart';
import '../sync/canonical_json.dart';
import '../sync/control_plane_client.dart';
import '../sync/identity.dart';
import '../sync/sync_controller.dart';
import '../sync/sync_crypto.dart';
import '../sync/sync_engine.dart';
import 'pairing_client.dart';
import 'pairing_crypto.dart';
import 'pairing_state.dart';
import 'snapshot_codec.dart';

typedef PairingClientFactory = PairingClient Function(
  Uri baseUrl,
  IdentityState identity,
);

class _Cancelled implements Exception {
  const _Cancelled();
}

/// Drives one side of a pairing session from code exchange to snapshot import.
class PairingController {
  PairingController({
    required this.role,
    required this.db,
    required this.keyManager,
    required this.identityRepository,
    required this.pairingClientFactory,
    required this.pairingCrypto,
    required this.crypto,
    required this.snapshotCodec,
    required this.syncEngine,
    required this.syncController,
    required this.controlPlaneFactory,
    required this.relayClientFactory,
    this.pollInterval = const Duration(milliseconds: 250),
    this.sweepOrphanBlobs,
    this.reloadAppStore,
  }) : _state = PairingState(role: role, phase: PairingPhase.idle);

  final PairingRole role;
  final AppDatabase db;
  final KeyManager keyManager;
  final SyncIdentity identityRepository;
  final PairingClientFactory pairingClientFactory;
  final PairingCrypto pairingCrypto;
  final SyncCrypto crypto;
  final SnapshotCodec snapshotCodec;
  final SyncEngine syncEngine;
  final SyncController syncController;
  final ControlPlaneClientFactory controlPlaneFactory;
  final RelayClientFactory relayClientFactory;
  final Duration pollInterval;
  final Future<void> Function()? sweepOrphanBlobs;
  final Future<void> Function()? reloadAppStore;

  final _states = StreamController<PairingState>.broadcast();
  PairingState _state;

  PairingClient? _client;
  String? _pairingId;
  String? _serverUrl;
  String? _sas;
  Completer<void>? _confirm;
  bool _sasConfirmed = false;
  bool _cancelled = false;
  bool _disposed = false;
  Future<void>? _flow;

  IdentityState? _sourceIdentity;
  ({List<int> publicKey, List<int> secretKey})? _ephemeral;
  List<int>? _sessionKey;
  TargetDevice? _targetDevice;

  String? _targetDeviceId;
  List<int>? _targetSignSeed;
  ({List<int> publicKey, List<int> secretKey})? _targetWrap;

  PairingState get state => _state;
  Stream<PairingState> get states => _states.stream;

  /// Creates the target session and returns the code to show to the source.
  Future<String> startTarget({required String serverUrl}) async {
    if (role != PairingRole.target) {
      throw StateError('startTarget is only valid for a target controller');
    }
    try {
      _emit(phase: PairingPhase.creatingCode);
      final deviceId = await keyManager.deviceId();
      final signSeed = crypto.sodium.randombytes.buf(32);
      final wrap = crypto.generateWrapKeyPair();
      final ephemeral = pairingCrypto.generateEphemeral();
      _targetDeviceId = deviceId;
      _targetSignSeed = signSeed;
      _targetWrap = wrap;
      _ephemeral = ephemeral;
      _serverUrl = serverUrl;

      final client = _clientFor(serverUrl, _localIdentity(spaceId: ''));
      _client = client;
      final created = await client.create(
        deviceId: deviceId,
        deviceSignPub: crypto.signPublicKey(signSeed),
        deviceWrapPub: wrap.publicKey,
        ephemeralPub: ephemeral.publicKey,
      );
      _pairingId = created.pairingId;
      _emit(phase: PairingPhase.waitingForPeer, code: created.code);
      _flow = _track(_targetFlow());
      return created.code;
    } catch (_) {
      _fail();
      rethrow;
    }
  }

  /// Joins the target's session and starts the source flow.
  Future<void> startSource({
    required String serverUrl,
    required String code,
  }) async {
    if (role != PairingRole.source) {
      throw StateError('startSource is only valid for a source controller');
    }
    try {
      final identity = await identityRepository.load();
      if (identity == null) {
        throw IdentityException('Sync identity is not enabled');
      }
      final cert = await identityRepository.loadCert();
      if (cert == null) {
        throw IdentityException('Sync device certificate is missing');
      }
      _sourceIdentity = identity;
      _serverUrl = serverUrl;
      final ephemeral = pairingCrypto.generateEphemeral();
      _ephemeral = ephemeral;
      final client = _clientFor(serverUrl, identity);
      _client = client;

      _emit(phase: PairingPhase.waitingForPeer);
      final join = await client.join(
        code: code,
        ephemeralPub: ephemeral.publicKey,
      );
      if (join.spaceId != identity.spaceId) {
        throw IdentityException('Pairing belongs to another space');
      }
      _pairingId = join.pairingId;
      _targetDevice = join.target;
      final probe = pairingCrypto.makeProbe(
        pairingId: join.pairingId,
        role: 'source',
        deviceSignPub: cert.signPub,
        deviceWrapPub: cert.wrapPub,
        ownSecret: ephemeral.secretKey,
        peerPublic: _decodeHex(join.target.ephemeralPub),
      );
      await client.putSourceProbe(pairingId: join.pairingId, probe: probe);
      _flow = _track(_sourceFlow());
    } catch (_) {
      _fail();
      rethrow;
    }
  }

  /// Confirms the SAS once both sides show the same code.
  Future<PairingState> confirmSas() async {
    if (_sasConfirmed) return _state;
    if (_state.phase != PairingPhase.waitingForSas) {
      throw StateError('SAS is not awaiting confirmation');
    }
    _sasConfirmed = true;
    final confirm = _confirm;
    _confirm = null;
    _emit(phase: PairingPhase.sasConfirmed, sas: _sas);
    confirm?.complete();
    return _state;
  }

  /// Aborts the session and stops the background flow.
  Future<void> cancel() async {
    if (_cancelled) return;
    _cancelled = true;
    final confirm = _confirm;
    _confirm = null;
    if (confirm != null && !confirm.isCompleted) {
      confirm.completeError(const _Cancelled());
    }
    final pairingId = _pairingId;
    if (pairingId != null) {
      try {
        await _client?.cancel(pairingId, asTarget: role == PairingRole.target);
      } catch (_) {
        // The session may already be gone; local cancel still wins.
      }
    }
    try {
      await _flow;
    } catch (_) {}
    _emit(phase: PairingPhase.idle);
  }

  /// Cancels any running flow and closes [states]; safe to call repeatedly.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await cancel();
    await _states.close();
  }

  Future<void> _sourceFlow() async {
    final identity = _sourceIdentity!;
    final pairingId = _pairingId!;
    final ephemeral = _ephemeral!;
    final status = await _waitForStatus(
      (status) => status.target.targetProbe != null,
    );
    final targetProbe = base64Decode(status.target.targetProbe!);
    final targetEphemeral = _decodeHex(status.target.ephemeralPub);
    final opened = pairingCrypto.openProbe(
      pairingId: pairingId,
      role: 'source',
      ownSecret: ephemeral.secretKey,
      peerPublic: targetEphemeral,
      probe: targetProbe,
    );
    if (!_sameBytes(
          opened.deviceSignPub,
          _decodeHex(status.target.deviceSignPub),
        ) ||
        !_sameBytes(
          opened.deviceWrapPub,
          _decodeHex(status.target.deviceWrapPub),
        )) {
      throw const PairingCryptoException(
        'Target probe does not match the pairing session',
      );
    }
    _targetDevice = status.target;
    final proof = pairingCrypto.dhProof(
      pairingId: pairingId,
      ownSecret: ephemeral.secretKey,
      peerPublic: targetEphemeral,
    );
    _sessionKey = pairingCrypto.sessionKey(
      pairingId: pairingId,
      proof: proof,
      sourceEphemeralPub: ephemeral.publicKey,
      targetEphemeralPub: targetEphemeral,
    );
    await _waitForSas(
      pairingCrypto.sas(
        pairingId: pairingId,
        proof: proof,
        sourceEphemeralPub: ephemeral.publicKey,
        targetEphemeralPub: targetEphemeral,
      ),
    );

    await syncController.withSyncPaused(() async {
      _emit(phase: PairingPhase.preparingSnapshot);
      final relayUrl = Uri.parse(_serverUrl!);
      final head = await syncEngine.syncToHead(
        identity: identity,
        relayUrl: relayUrl,
        client: relayClientFactory(relayUrl, identity, crypto),
      );
      final archive = await snapshotCodec.export(
        db,
        identity: identity,
        seq: head.seq,
      );
      final encoded = snapshotCodec.encode(
        archive,
        sessionKey: _sessionKey!,
        pairingId: pairingId,
      );
      final target = _targetDevice!;
      final cert = createPeerCert(
        spaceId: identity.spaceId,
        deviceId: target.deviceId,
        issuerDeviceId: identity.deviceId,
        issuerSeed: identity.deviceSignSeed,
        signPub: _decodeHex(target.deviceSignPub),
        wrapPub: _decodeHex(target.deviceWrapPub),
        crypto: crypto,
      );
      // Trust the joined device before its changes can reach the relay.
      await upsertTrustedDevice(
        db,
        cert,
        crypto: crypto,
        issuerPublicKey: crypto.signPublicKey(identity.deviceSignSeed),
      );
      final envelope = crypto.sealTo(
        publicKey: _decodeHex(target.deviceWrapPub),
        message: utf8.encode(
          canonicalJson(
            keyEnvelopePayload(identity.spaceHashKey, identity.spaceKeys),
          ),
        ),
      );
      await _client!.authorize(
        pairingId: pairingId,
        cert: cert,
        envelope: envelope,
        snapshotSeq: head.seq,
      );
      await _upload(encoded);
      await _client!.finalize(
        pairingId: pairingId,
        chunkCount: encoded.chunkCount,
        plaintextDigest: encoded.plaintextDigest,
        snapshot: SnapshotMeta(
          seq: archive.seq,
          epoch: archive.epoch,
          schemaVersion: archive.schemaVersion,
          stateHash: archive.manifest.stateHash(identity.spaceHashKey),
        ),
      );
      _emit(phase: PairingPhase.waitingForApply);
      await _waitForStatus((status) => status.state == 'complete');
    });
    _emit(phase: PairingPhase.complete);
  }

  Future<void> _targetFlow() async {
    final pairingId = _pairingId!;
    final ephemeral = _ephemeral!;
    final poll = await _waitForPoll(
      (poll) => poll.sourceProbe != null && poll.sourceEphemeralPub != null,
    );
    final sourceProbe = base64Decode(poll.sourceProbe!);
    final sourceEphemeral = _decodeHex(poll.sourceEphemeralPub!);
    pairingCrypto.openProbe(
      pairingId: pairingId,
      role: 'target',
      ownSecret: ephemeral.secretKey,
      peerPublic: sourceEphemeral,
      probe: sourceProbe,
    );
    final targetProbe = pairingCrypto.makeProbe(
      pairingId: pairingId,
      role: 'target',
      deviceSignPub: crypto.signPublicKey(_targetSignSeed!),
      deviceWrapPub: _targetWrap!.publicKey,
      ownSecret: ephemeral.secretKey,
      peerPublic: sourceEphemeral,
    );
    await _client!.putTargetProbe(pairingId: pairingId, probe: targetProbe);
    final proof = pairingCrypto.dhProof(
      pairingId: pairingId,
      ownSecret: ephemeral.secretKey,
      peerPublic: sourceEphemeral,
    );
    _sessionKey = pairingCrypto.sessionKey(
      pairingId: pairingId,
      proof: proof,
      sourceEphemeralPub: sourceEphemeral,
      targetEphemeralPub: ephemeral.publicKey,
    );
    await _waitForSas(
      pairingCrypto.sas(
        pairingId: pairingId,
        proof: proof,
        sourceEphemeralPub: sourceEphemeral,
        targetEphemeralPub: ephemeral.publicKey,
      ),
    );

    final authorized = await _waitForPoll((poll) => poll.cert != null);
    final cert = authorized.cert!;
    final spaceId = authorized.spaceId;
    if (spaceId == null) {
      throw IdentityException('Pairing has no space');
    }
    final preliminary = _localIdentity(spaceId: spaceId);
    final control = controlPlaneFactory(
      Uri.parse(_serverUrl!),
      preliminary,
      crypto,
    );
    final space = await control.getSpace(spaceId);
    final roster = await control.roster(spaceId);
    final envelope = await control.envelope(spaceId);
    final identity = _joinedIdentity(
      space: space,
      cert: cert,
      roster: roster,
      envelope: envelope,
    );

    _emit(phase: PairingPhase.waitingForApply);
    await _waitForPoll((poll) => poll.state == 'ready');

    final client = _clientFor(_serverUrl!, identity);
    final manifest = await client.snapshotManifest(pairingId);
    _emit(phase: PairingPhase.downloading, total: manifest.chunkCount);
    final builder = BytesBuilder();
    for (var index = 0; index < manifest.chunkCount; index++) {
      builder.add(
        await client.downloadChunk(pairingId: pairingId, index: index),
      );
      _emit(
        phase: PairingPhase.downloading,
        sent: index + 1,
        total: manifest.chunkCount,
      );
    }
    final archive = snapshotCodec.decode(
      builder.takeBytes(),
      sessionKey: _sessionKey!,
      pairingId: pairingId,
      spaceHashKey: identity.spaceHashKey,
      expectedSeq: manifest.snapshot.seq,
      expectedEpoch: manifest.snapshot.epoch,
      expectedPlaintextDigest: manifest.plaintextDigest,
    );
    if (archive.manifest.stateHash(identity.spaceHashKey) !=
        manifest.snapshot.stateHash) {
      throw SnapshotException('Snapshot state hash does not match');
    }

    _emit(phase: PairingPhase.applying);
    await syncController.withSyncPaused(() async {
      await snapshotCodec.apply(
        db,
        archive,
        identityRepository: identityRepository,
        identity: identity,
        ownCert: cert,
        serverUrl: _serverUrl!,
        roster: roster,
      );
      // The join is committed. Do not let local rebind/reload failures skip
      // complete and leave the device to TTL cleanup.
      await client.complete(pairingId);
      try {
        await syncController.rebindAfterJoin();
      } catch (_) {
        // Best-effort: the persisted identity survives and the next run rebinds.
      }
      try {
        await reloadAppStore?.call();
      } catch (_) {
        // Best-effort: the UI can reload on its next rebuild.
      }
    });
    _emit(phase: PairingPhase.complete);
    // Cleanup after a successful import is best-effort.
    try {
      await sweepOrphanBlobs?.call();
    } catch (_) {}
  }

  Future<void> _upload(EncodedSnapshot encoded) async {
    final chunkSize =
        (encoded.bytes.length + encoded.chunkCount - 1) ~/ encoded.chunkCount;
    _emit(phase: PairingPhase.uploading, total: encoded.chunkCount);
    for (var index = 0; index < encoded.chunkCount; index++) {
      final start = index * chunkSize;
      final end = start + chunkSize > encoded.bytes.length
          ? encoded.bytes.length
          : start + chunkSize;
      await _client!.uploadChunk(
        pairingId: _pairingId!,
        index: index,
        chunk: encoded.bytes.sublist(start, end),
      );
      _emit(
        phase: PairingPhase.uploading,
        sent: index + 1,
        total: encoded.chunkCount,
      );
    }
  }

  Future<void> _waitForSas(String sas) async {
    _sas = sas;
    final confirm = Completer<void>();
    _confirm = confirm;
    _emit(phase: PairingPhase.waitingForSas, sas: sas);
    await confirm.future;
  }

  Future<PairingStatus> _waitForStatus(
    bool Function(PairingStatus status) ready,
  ) async {
    while (true) {
      _throwIfCancelled();
      final status = await _client!.status(_pairingId!);
      if (ready(status)) return status;
      await _delay();
    }
  }

  Future<PairingPoll> _waitForPoll(
    bool Function(PairingPoll poll) ready,
  ) async {
    while (true) {
      _throwIfCancelled();
      final poll = await _client!.poll(_pairingId!);
      if (ready(poll)) return poll;
      await _delay();
    }
  }

  IdentityState _joinedIdentity({
    required SpaceInfo space,
    required DeviceCert cert,
    required List<DeviceCert> roster,
    required List<int> envelope,
  }) {
    final deviceId = _targetDeviceId!;
    final signSeed = _targetSignSeed!;
    final wrap = _targetWrap!;
    if (cert.deviceId != deviceId ||
        cert.spaceId != space.spaceId ||
        !cert.admin ||
        !_sameBytes(cert.signPub, crypto.signPublicKey(signSeed)) ||
        !_sameBytes(cert.wrapPub, wrap.publicKey)) {
      throw IdentityException('Pairing certificate does not match this device');
    }
    final ownerSignPub = _decodeHex(space.ownerSignPub);
    if (!verifyCertChain(
      cert: cert,
      ownerSignPub: ownerSignPub,
      roster: {for (final device in roster) device.deviceId: device},
      crypto: crypto,
    )) {
      throw IdentityException('Pairing certificate chain is invalid');
    }
    final plaintext = crypto.openSealed(
      publicKey: wrap.publicKey,
      secretKey: wrap.secretKey,
      ciphertext: envelope,
    );
    final payload = jsonDecode(utf8.decode(plaintext)) as Map<String, Object?>;
    if (payload['purpose'] != SyncCrypto.keyEnvelopeDomain) {
      throw IdentityException('Key envelope has the wrong purpose');
    }
    final spaceHashKey = _decodeHex(payload['spaceHashKey'] as String);
    final rawKeys = payload['spaceKeys'] as List<Object?>;
    final spaceKeys = <int, List<int>>{};
    for (final raw in rawKeys) {
      final entry = raw as Map<String, Object?>;
      spaceKeys[entry['epoch'] as int] = _decodeHex(entry['key'] as String);
    }
    if (!spaceKeys.containsKey(0)) {
      throw IdentityException('Key envelope has no epoch 0 key');
    }
    return IdentityState(
      spaceId: space.spaceId,
      epoch: 0,
      deviceId: deviceId,
      deviceSignSeed: signSeed,
      deviceWrapSecret: wrap.secretKey,
      spaceHashKey: spaceHashKey,
      spaceKeys: spaceKeys,
      ownerSignPub: ownerSignPub,
    );
  }

  IdentityState _localIdentity({required String spaceId}) => IdentityState(
    spaceId: spaceId,
    epoch: 0,
    deviceId: _targetDeviceId!,
    deviceSignSeed: _targetSignSeed!,
    deviceWrapSecret: _targetWrap!.secretKey,
    spaceHashKey: List<int>.filled(32, 0),
    spaceKeys: {0: List<int>.filled(32, 0)},
    ownerSignPub: List<int>.filled(32, 0),
  );

  PairingClient _clientFor(String serverUrl, IdentityState identity) =>
      pairingClientFactory(Uri.parse(serverUrl), identity);

  Future<void> _delay() => Future<void>.delayed(pollInterval);

  void _throwIfCancelled() {
    if (_cancelled) throw const _Cancelled();
  }

  Future<void> _track(Future<void> flow) async {
    try {
      await flow;
    } on _Cancelled {
      // cancel() owns the final state.
    } catch (_) {
      if (!_cancelled) _fail();
    }
  }

  void _fail() {
    if (_disposed) return;
    _emit(
      phase: PairingPhase.failed,
      error: 'Pairing failed. Check the code and try again.',
    );
  }

  void _emit({
    required PairingPhase phase,
    String? code,
    String? sas,
    int? sent,
    int? total,
    String? error,
  }) {
    if (_disposed || _states.isClosed) return;
    _state = PairingState(
      role: role,
      phase: phase,
      code: code ?? _state.code,
      sas: sas ?? _state.sas,
      sent: sent ?? _state.sent,
      total: total ?? _state.total,
      error: phase == PairingPhase.failed
          ? error ??
                _state.error ??
                'Pairing failed. Check the code and try again.'
          : null,
    );
    _states.add(_state);
  }
}

bool _sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}

List<int> _decodeHex(String hex) {
  if (hex.length.isOdd) throw IdentityException('Malformed hex');
  final out = Uint8List(hex.length ~/ 2);
  for (var index = 0; index < hex.length; index += 2) {
    final byte = int.tryParse(hex.substring(index, index + 2), radix: 16);
    if (byte == null) throw IdentityException('Malformed hex');
    out[index ~/ 2] = byte;
  }
  return out;
}
