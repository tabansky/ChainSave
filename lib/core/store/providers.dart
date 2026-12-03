import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sodium/sodium.dart';

import '../crypto/key_manager.dart';
import '../db/app_database.dart';
import '../db/open_database.dart';
import '../platform/file_opener.dart';
import '../platform/url_opener.dart';
import '../preview/link_preview.dart';
import '../settings/storage_limits.dart';
import '../storage/blob_store.dart';
import '../pairing/pairing_client.dart';
import '../pairing/pairing_controller.dart';
import '../pairing/pairing_crypto.dart';
import '../pairing/pairing_state.dart';
import '../pairing/snapshot_codec.dart';
import '../store/app_store.dart';
import '../sync/control_plane_client.dart';
import '../sync/identity.dart';
import '../sync/relay_client.dart';
import '../sync/signed_http.dart';
import '../sync/sync_controller.dart';
import '../sync/sync_crypto.dart';
import '../sync/sync_engine.dart';
import '../time/hlc.dart';
import '../time/hlc_store.dart';

final keyManagerProvider = Provider<KeyManager>(
  (ref) => KeyManager(store: SecureStorageSecretStore()),
);

final databaseProvider = FutureProvider<AppDatabase>((ref) async {
  final keyManager = ref.watch(keyManagerProvider);
  final dir = await getApplicationSupportDirectory();
  final db = await openEncryptedDatabase(
    file: File('${dir.path}/chainsave.db'),
    keyHex: await keyManager.localDbKeyHex(),
  );
  ref.onDispose(() {
    db.close();
  });
  return db;
});

final storageLimitsProvider = Provider<StorageLimits>(
  (_) => const StorageLimits(),
);

/// One clock per app session, shared by repositories and sync applies so a
/// later local edit always sorts after everything already observed.
final hlcClockProvider = FutureProvider<HlcClock>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  final deviceId = await ref.watch(keyManagerProvider).deviceId();
  final clock = HlcClock(deviceId: deviceId);
  final max = await readMaxHlcText(db);
  if (max != null) clock.observe(max);
  return clock;
});

final storageUsageProvider = FutureProvider.autoDispose<int>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  final row = await (db.selectOnly(
    db.blobs,
  )..addColumns([db.blobs.sizeBytes.sum()])).getSingle();
  return row.read(db.blobs.sizeBytes.sum()) ?? 0;
});

final blobStoreProvider = FutureProvider<BlobStore>((ref) async {
  final dir = await getApplicationSupportDirectory();
  final temp = await getTemporaryDirectory();
  final sodium = await SodiumInit.init();
  return BlobStore(
    root: Directory('${dir.path}/blobs'),
    tempRoot: Directory('${temp.path}/chainsave'),
    limits: ref.watch(storageLimitsProvider),
    sodium: sodium,
  );
});

final fileOpenerProvider = Provider<FileOpener>((_) => OsFileOpener());

final linkPreviewServiceProvider = Provider<LinkPreviewService>(
  (_) => HttpLinkPreviewService(),
);

final urlOpenerProvider = Provider<UrlOpener>((_) => OsUrlOpener());

final syncCryptoProvider = FutureProvider<SyncCrypto>((ref) async {
  final sodium = await SodiumInit.init();
  return SyncCrypto(sodium);
});

final relayClientFactoryProvider = Provider<RelayClientFactory>(
  (_) =>
      (baseUrl, identity, crypto) =>
          HttpRelayClient(baseUrl: baseUrl, identity: identity, crypto: crypto),
);

final controlPlaneClientFactoryProvider = Provider<ControlPlaneClientFactory>(
  (_) =>
      (baseUrl, identity, crypto) => ControlPlaneClient(
        http: SignedHttp(baseUrl: baseUrl, identity: identity, crypto: crypto),
        identity: identity,
      ),
);

final pairingClientFactoryProvider = FutureProvider<PairingClientFactory>((
  ref,
) async {
  final crypto = await ref.watch(syncCryptoProvider.future);
  return (baseUrl, identity) => HttpPairingClient(
    http: SignedHttp(baseUrl: baseUrl, identity: identity, crypto: crypto),
  );
});

final pairingCryptoProvider = FutureProvider<PairingCrypto>(
  (ref) async => PairingCrypto(await ref.watch(syncCryptoProvider.future)),
);

final snapshotCodecProvider = FutureProvider<SnapshotCodec>(
  (ref) async => SnapshotCodec(await ref.watch(syncCryptoProvider.future)),
);

final pairingControllerProvider = FutureProvider.autoDispose
    .family<PairingController, PairingRole>((ref, role) async {
      final db = await ref.watch(databaseProvider.future);
      final keyManager = ref.watch(keyManagerProvider);
      final crypto = await ref.watch(syncCryptoProvider.future);
      final clock = await ref.watch(hlcClockProvider.future);
      final controller = PairingController(
        role: role,
        db: db,
        keyManager: keyManager,
        identityRepository: SyncIdentity(
          db: db,
          keyManager: keyManager,
          crypto: crypto,
        ),
        pairingClientFactory: await ref.watch(
          pairingClientFactoryProvider.future,
        ),
        pairingCrypto: await ref.watch(pairingCryptoProvider.future),
        crypto: crypto,
        snapshotCodec: await ref.watch(snapshotCodecProvider.future),
        syncEngine: SyncEngine(db: db, crypto: crypto, clock: clock),
        syncController: ref.watch(syncStatusProvider.notifier),
        controlPlaneFactory: ref.watch(controlPlaneClientFactoryProvider),
        relayClientFactory: ref.watch(relayClientFactoryProvider),
        sweepOrphanBlobs: () =>
            ref.read(appStoreProvider.notifier).gcBlobs(sweepOrphanFiles: true),
        reloadAppStore: () async {
          await ref.read(appStoreProvider.future);
          await ref.read(appStoreProvider.notifier).reload();
        },
      );
      ref.onDispose(() => unawaited(controller.dispose()));
      return controller;
    });

final syncStatusProvider = AsyncNotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);
