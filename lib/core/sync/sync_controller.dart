import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../store/app_store.dart';
import '../store/providers.dart';
import '../time/hlc.dart';
import 'change_set.dart';
import 'control_plane_client.dart';
import 'identity.dart';
import 'relay_client.dart';
import 'sync_crypto.dart';
import 'sync_engine.dart';

typedef RelayClientFactory = RelayClient Function(
  Uri baseUrl,
  IdentityState identity,
  SyncCrypto crypto,
);

enum SyncStatusKind {
  localOnly,
  relayUrlRequired,
  syncing,
  synced,
  offline,
  error,
  relayFull,
  updateRequired,
  clockSkew,
  repairNeeded,
}

class SyncStatus {
  const SyncStatus({
    required this.kind,
    this.lastSyncedAt,
    this.relayUrl,
    this.deviceId,
  });

  final SyncStatusKind kind;
  final DateTime? lastSyncedAt;
  final String? relayUrl;
  final String? deviceId;
}

/// Exponential backoff for retries after the relay is unavailable.
Duration syncBackoff(int attempt) {
  const seconds = [2, 4, 8, 16, 32, 60];
  final index = attempt < 0
      ? 0
      : (attempt < seconds.length ? attempt : seconds.length - 1);
  return Duration(seconds: seconds[index]);
}

const _debounceDelay = Duration(milliseconds: 1500);
const _periodicDelay = Duration(seconds: 60);

/// Owns the sync schedule, single-flight runs and the status the UI reads.
class SyncController extends AsyncNotifier<SyncStatus> {
  late AppDatabase _db;
  late SyncCrypto _crypto;
  late HlcClock _clock;
  late SyncIdentity _identityRepository;
  late RelayClientFactory _clientFactory;
  late ControlPlaneClientFactory _controlPlaneFactory;

  IdentityState? _identity;
  String? _relayUrl;
  DateTime? _lastSyncedAt;

  Timer? _debounce;
  Timer? _backoff;
  Timer? _periodic;
  ProviderSubscription<AsyncValue<AppState>>? _appStoreSub;
  bool _triggersStarted = false;
  bool _ignoreAppChanges = false;

  Future<void>? _active;
  bool _rerun = false;
  bool _changingRelayUrl = false;
  bool _paused = false;
  int _failures = 0;

  @override
  Future<SyncStatus> build() async {
    ref.onDispose(_stopTriggers);
    try {
      _db = await ref.watch(databaseProvider.future);
      final keyManager = ref.watch(keyManagerProvider);
      _crypto = await ref.watch(syncCryptoProvider.future);
      _clock = await ref.watch(hlcClockProvider.future);
      _clientFactory = ref.watch(relayClientFactoryProvider);
      _controlPlaneFactory = ref.watch(controlPlaneClientFactoryProvider);
      _identityRepository = SyncIdentity(
        db: _db,
        keyManager: keyManager,
        crypto: _crypto,
      );
      _identity = await _identityRepository.load();
      _relayUrl = await _readRelayUrl();
      _lastSyncedAt = await _readLastSeen(_relayUrl);
      if (_identity == null) return _status(SyncStatusKind.localOnly);
      _startTriggers();
      if (_relayUrl == null) return _status(SyncStatusKind.relayUrlRequired);
      unawaited(Future.microtask(_run));
      return _status(SyncStatusKind.syncing);
    } on Object {
      // A broken keyring or identity must not stop the app from opening.
      return const SyncStatus(kind: SyncStatusKind.error);
    }
  }

  Future<IdentityArtifacts> beginEnable() async {
    await future;
    final artifacts = await _identityRepository.beginEnable();
    _identity = await _identityRepository.load();
    return artifacts;
  }

  Future<void> confirmEnable() async {
    await future;
    await _identityRepository.confirmEnable();
    _identity = await _identityRepository.load();
    _relayUrl = await _readRelayUrl();
    _lastSyncedAt = await _readLastSeen(_relayUrl);
    _startTriggers();
    if (_identity != null && _relayUrl != null) _scheduleRun();
  }

  Future<void> abortEnable() async {
    await future;
    await _identityRepository.abortEnable();
    _identity = await _identityRepository.load();
    _stopTriggers();
    _set(SyncStatusKind.localOnly);
  }

  /// Persists a new relay URL and queues every entity for the new relay.
  Future<void> setRelayUrl(String normalizedUrl) async {
    await future;
    _changingRelayUrl = true;
    try {
      // Stop retries and wait out the in-flight run so it cannot consume the
      // queue this change is about to mark dirty.
      _debounce?.cancel();
      _debounce = null;
      _backoff?.cancel();
      _backoff = null;
      final active = _active;
      if (active != null) await active;

      final stored = await _readRelayUrl();
      if (stored != normalizedUrl) {
        if (_identity != null) await _identityRepository.markAllDirty();
        await (_db.update(
          _db.spaceConfigs,
        )..where((table) => table.id.equals(1))).write(
          SpaceConfigsCompanion(primaryRelayUrl: Value(normalizedUrl)),
        );
        _relayUrl = normalizedUrl;
        _lastSyncedAt = await _readLastSeen(normalizedUrl);
        _set(
          _identity == null ? SyncStatusKind.localOnly : SyncStatusKind.syncing,
        );
      }
    } finally {
      _changingRelayUrl = false;
    }
    _scheduleRun();
  }

  /// Reloads the identity and relay URL after a join replaced local state.
  ///
  /// The controller normally loads them once in [build]; a snapshot import
  /// writes both directly, so the cached values must be rebound before the
  /// target can sync or show the joined space.
  Future<void> rebindAfterJoin() async {
    await future;
    _identity = await _identityRepository.load();
    _relayUrl = await _readRelayUrl();
    _lastSyncedAt = await _readLastSeen(_relayUrl);
    _failures = 0;
    if (_identity == null) {
      _stopTriggers();
      _set(SyncStatusKind.localOnly);
      return;
    }
    _startTriggers();
    if (_relayUrl == null) {
      _set(SyncStatusKind.relayUrlRequired);
      return;
    }
    _set(SyncStatusKind.syncing);
    _scheduleRun();
  }

  /// Runs after any in-flight run so the returned future sees the latest state.
  Future<void> syncNow() async {
    await future;
    _debounce?.cancel();
    _debounce = null;
    _backoff?.cancel();
    _backoff = null;
    await _run();
  }

  /// Runs [action] with sync runs held off so callers can read a stable local
  /// state (pairing export/apply). One run is queued when the action finishes.
  Future<T> withSyncPaused<T>(Future<T> Function() action) async {
    await future;
    _debounce?.cancel();
    _debounce = null;
    _backoff?.cancel();
    _backoff = null;
    _paused = true;
    try {
      while (true) {
        final active = _active;
        if (active == null) break;
        await active;
      }
      return await action();
    } finally {
      _paused = false;
      _scheduleRun();
    }
  }

  Future<void> _run() async {
    if (_paused || _changingRelayUrl) return;
    while (true) {
      final active = _active;
      if (active == null) break;
      _rerun = true;
      await active;
    }
    if (_paused || _changingRelayUrl) return;
    final run = _runLoop();
    _active = run;
    try {
      await run;
    } finally {
      if (identical(_active, run)) _active = null;
    }
  }

  Future<void> _runLoop() async {
    do {
      _rerun = false;
      await _runOnce();
    } while (_rerun && ref.mounted);
  }

  Future<void> _runOnce() async {
    if (!ref.mounted) return;
    final identity = _identity;
    if (identity == null) {
      _set(SyncStatusKind.localOnly);
      return;
    }
    try {
      final url = await _readRelayUrl();
      if (!ref.mounted) return;
      _relayUrl = url;
      if (url == null) {
        _set(SyncStatusKind.relayUrlRequired);
        return;
      }
      final relayUrl = Uri.parse(url);
      _set(SyncStatusKind.syncing);
      final client = _clientFactory(relayUrl, identity, _crypto);
      await _ensureRegistered(identity, relayUrl);
      await SyncEngine(
        db: _db,
        crypto: _crypto,
        clock: _clock,
      ).runOnce(identity: identity, relayUrl: relayUrl, client: client);
      if (!ref.mounted) return;
      _failures = 0;
      _lastSyncedAt = DateTime.now();
      // Our own reload must not schedule another run.
      _ignoreAppChanges = true;
      try {
        await ref.read(appStoreProvider.notifier).reload();
      } finally {
        _ignoreAppChanges = false;
      }
      _set(SyncStatusKind.synced);
    } on RelayUnavailable catch (_) {
      _set(SyncStatusKind.offline);
      _scheduleBackoff();
    } on RelayQuotaExceeded catch (_) {
      _set(SyncStatusKind.relayFull);
    } on RelayUpdateRequired catch (_) {
      _set(SyncStatusKind.updateRequired);
    } on RelaySnapshotRequired catch (_) {
      _set(SyncStatusKind.repairNeeded);
    } on SyncRepairRequired catch (_) {
      _set(SyncStatusKind.repairNeeded);
    } on StateHashMismatch catch (_) {
      _set(SyncStatusKind.repairNeeded);
    } on FutureHlcQuarantined catch (_) {
      _set(SyncStatusKind.clockSkew);
    } on RelayAuthRejected catch (_) {
      _set(SyncStatusKind.error);
    } on ChangeSetCorrupted catch (_) {
      _set(SyncStatusKind.error);
    } on BadSignature catch (_) {
      _set(SyncStatusKind.error);
    } on UnknownSender catch (_) {
      _set(SyncStatusKind.error);
    } on RelayException catch (_) {
      _set(SyncStatusKind.error);
    } on Object catch (_) {
      _set(SyncStatusKind.error);
    }
  }

  /// Registers the owner device on every run; joined devices are already in
  /// the roster and skip this.
  Future<void> _ensureRegistered(IdentityState identity, Uri baseUrl) async {
    final cert = await _identityRepository.loadCert();
    if (cert == null) throw IdentityException('Device certificate is missing');
    if (cert.deviceId != identity.deviceId) {
      throw IdentityException('Certificate belongs to another device');
    }
    if (cert.issuerDeviceId != null) return;
    final envelope =
        await (_db.select(_db.keyEnvelopes)..where(
              (table) =>
                  table.spaceId.equals(identity.spaceId) &
                  table.epoch.equals(identity.epoch) &
                  table.deviceId.equals(identity.deviceId),
            ))
            .getSingleOrNull();
    final bundle =
        await (_db.select(_db.recoveryBundles)
              ..where((table) => table.spaceId.equals(identity.spaceId)))
            .getSingleOrNull();
    if (envelope == null || bundle == null) {
      throw IdentityException('Sync identity artifacts are missing');
    }
    await _controlPlaneFactory(
      baseUrl,
      identity,
      _crypto,
    ).ensureOwnerRegistration(
      spaceId: identity.spaceId,
      ownerSignPub: identity.ownerSignPub,
      cert: cert,
      envelope: envelope.envelope,
      recoveryBundle: bundle.ciphertext,
    );
  }

  void _startTriggers() {
    if (_triggersStarted || !ref.mounted) return;
    _triggersStarted = true;
    _appStoreSub = ref.listen(appStoreProvider, (previous, next) {
      if (next is AsyncData && !_ignoreAppChanges) {
        _scheduleRun(_debounceDelay);
      }
    });
    _periodic = Timer.periodic(_periodicDelay, (_) => unawaited(_run()));
  }

  void _stopTriggers() {
    _triggersStarted = false;
    _appStoreSub?.close();
    _appStoreSub = null;
    _periodic?.cancel();
    _periodic = null;
    _debounce?.cancel();
    _debounce = null;
    _backoff?.cancel();
    _backoff = null;
  }

  void _scheduleRun([Duration delay = Duration.zero]) {
    if (_paused || _changingRelayUrl) return;
    _debounce?.cancel();
    _debounce = Timer(delay, () {
      _debounce = null;
      unawaited(_run());
    });
  }

  void _scheduleBackoff() {
    if (_changingRelayUrl) return;
    final delay = syncBackoff(_failures);
    _failures++;
    _backoff?.cancel();
    _backoff = Timer(delay, () {
      _backoff = null;
      unawaited(_run());
    });
  }

  void _set(SyncStatusKind kind) {
    if (!ref.mounted) return;
    state = AsyncData(_status(kind));
  }

  SyncStatus _status(SyncStatusKind kind) => SyncStatus(
    kind: kind,
    lastSyncedAt: _lastSyncedAt,
    relayUrl: _relayUrl,
    deviceId: _identity?.deviceId,
  );

  Future<String?> _readRelayUrl() async {
    final row = await (_db.select(
      _db.spaceConfigs,
    )..where((table) => table.id.equals(1))).getSingleOrNull();
    return row?.primaryRelayUrl;
  }

  Future<DateTime?> _readLastSeen(String? relayUrl) async {
    if (relayUrl == null) return null;
    final row = await (_db.select(
      _db.relayCursors,
    )..where((table) => table.relayUrl.equals(relayUrl))).getSingleOrNull();
    final seen = row?.lastSeen;
    return seen == null ? null : DateTime.fromMillisecondsSinceEpoch(seen);
  }
}
