import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:sodium/sodium.dart';

import '../crypto/key_manager.dart';
import '../db/app_database.dart';
import '../ids/ids.dart';
import 'canonical_json.dart';
import 'sync_crypto.dart';

const spaceHashKeyName = 'chainsave.sync.space_hash_key';
const spaceKeyName = 'chainsave.sync.space_key.0';
const deviceSignSeedName = 'chainsave.sync.device_sign_seed';
const deviceWrapSecretName = 'chainsave.sync.device_wrap_secret';
const pendingEnableName = 'chainsave.sync.pending_enable';

const _keyBytes = 32;
const _epoch = 0;

/// Used by the top-level helpers that cannot receive an injected instance.
final _defaultCrypto = SyncCrypto(_syncSodium());

Sodium _syncSodium() {
  final sodium = SodiumInit.init();
  if (sodium is Sodium) return sodium;
  throw UnsupportedError('Synchronous sodium initialization is unavailable');
}

class IdentityException implements Exception {
  IdentityException(this.message);

  final String message;

  @override
  String toString() => 'IdentityException: $message';
}

class InconsistentIdentity extends IdentityException {
  InconsistentIdentity(super.message);
}

class SetupNotStarted extends IdentityException {
  SetupNotStarted(super.message);
}

class RecoverySecretWrong extends IdentityException {
  RecoverySecretWrong(super.message);
}

class IdentityState {
  const IdentityState({
    required this.spaceId,
    required this.epoch,
    required this.deviceId,
    required this.deviceSignSeed,
    required this.deviceWrapSecret,
    required this.spaceHashKey,
    required this.spaceKeys,
    required this.ownerSignPub,
  });

  final String spaceId;
  final int epoch;
  final String deviceId;
  final List<int> deviceSignSeed;
  final List<int> deviceWrapSecret;
  final List<int> spaceHashKey;
  final Map<int, List<int>> spaceKeys;
  final List<int> ownerSignPub;

  List<int> spaceKey(int epoch) {
    final key = spaceKeys[epoch];
    if (key == null) throw IdentityException('No space key for epoch $epoch');
    return key;
  }
}

class DeviceCert {
  const DeviceCert({
    required this.spaceId,
    required this.deviceId,
    required this.admin,
    required this.issuedAt,
    required this.issuerDeviceId,
    required this.signPub,
    required this.wrapPub,
    required this.signature,
  });

  factory DeviceCert.fromJson(Map<String, Object?> json) => DeviceCert(
    spaceId: json['spaceId'] as String,
    deviceId: json['deviceId'] as String,
    admin: json['admin'] as bool,
    issuedAt: json['issuedAt'] as int,
    issuerDeviceId: json['issuerDeviceId'] as String?,
    signPub: _decodeHex(json['signPub'] as String),
    wrapPub: _decodeHex(json['wrapPub'] as String),
    signature: json['signature'] as String,
  );

  final String spaceId;
  final String deviceId;
  final bool admin;
  final int issuedAt;
  final String? issuerDeviceId;
  final List<int> signPub;
  final List<int> wrapPub;
  final String signature;

  Map<String, Object?> toPayload() => {
    'admin': admin,
    'deviceId': deviceId,
    'issuedAt': issuedAt,
    'issuerDeviceId': issuerDeviceId,
    'signPub': _hex(signPub),
    'spaceId': spaceId,
    'wrapPub': _hex(wrapPub),
  };

  Map<String, Object?> toJson() => {...toPayload(), 'signature': signature};
}

class RecoveryBundle {
  const RecoveryBundle({
    required this.ownerSignSeed,
    required this.spaceHashKey,
    required this.spaceKeys,
  });

  factory RecoveryBundle.fromJson(Map<String, Object?> json) {
    final spaceKeys = <int, List<int>>{};
    for (final entry in json['spaceKeys'] as List<Object?>) {
      final key = entry as Map<String, Object?>;
      spaceKeys[key['epoch'] as int] = _decodeHex(key['key'] as String);
    }
    return RecoveryBundle(
      ownerSignSeed: _decodeHex(json['ownerSignSeed'] as String),
      spaceHashKey: _decodeHex(json['spaceHashKey'] as String),
      spaceKeys: spaceKeys,
    );
  }

  final List<int> ownerSignSeed;
  final List<int> spaceHashKey;
  final Map<int, List<int>> spaceKeys;

  Map<String, Object?> toJson() => {
    'ownerSignSeed': _hex(ownerSignSeed),
    'spaceHashKey': _hex(spaceHashKey),
    'spaceKeys': [
      for (final entry in spaceKeys.entries)
        {'epoch': entry.key, 'key': _hex(entry.value)},
    ],
  };
}

class IdentityArtifacts {
  const IdentityArtifacts({
    required this.identity,
    required this.recoverySecret,
    required this.cert,
    required this.keyEnvelope,
    required this.recoveryBundleCiphertext,
  });

  final IdentityState identity;
  final String? recoverySecret;
  final DeviceCert cert;
  final Uint8List keyEnvelope;
  final Uint8List recoveryBundleCiphertext;
}

/// Creates and loads the local sync identity (spec §10).
class SyncIdentity {
  SyncIdentity({
    required this.db,
    required this.keyManager,
    required this.crypto,
    Ids? ids,
  });

  final AppDatabase db;
  final KeyManager keyManager;
  final SyncCrypto crypto;

  /// Starts two-phase setup. A pending marker left by a crashed or unconfirmed
  /// run is rolled back first, so the previous recovery secret is discarded.
  Future<IdentityArtifacts> beginEnable() async {
    if (await keyManager.readString(pendingEnableName) != null) {
      await _rollbackPending();
    }
    final existing = await _readEnabled();
    if (existing != null) return _existingArtifacts(existing);

    final space = await _requireSpaceConfig();
    final now = DateTime.now().millisecondsSinceEpoch;
    final deviceId = await keyManager.deviceId();
    final spaceHashKey = _random(_keyBytes);
    final spaceKey0 = _random(_keyBytes);
    final deviceSignSeed = _random(_keyBytes);
    final wrap = crypto.generateWrapKeyPair();

    await keyManager.writeString(pendingEnableName, '1');
    await keyManager.writeBytes(spaceHashKeyName, spaceHashKey);
    await keyManager.writeBytes(spaceKeyName, spaceKey0);
    await keyManager.writeBytes(deviceSignSeedName, deviceSignSeed);
    await keyManager.writeBytes(deviceWrapSecretName, wrap.secretKey);

    final ownerSeed = _random(_keyBytes);
    try {
      final ownerSignPub = crypto.signPublicKey(ownerSeed);
      final cert = _adminCert(
        spaceId: space.spaceId,
        deviceId: deviceId,
        issuedAt: now,
        ownerSeed: ownerSeed,
        signPub: crypto.signPublicKey(deviceSignSeed),
        wrapPub: wrap.publicKey,
      );

      final recoverySecretBytes = _random(_keyBytes);
      final recoverySecret = _hex(recoverySecretBytes);
      final bundle = RecoveryBundle(
        ownerSignSeed: ownerSeed,
        spaceHashKey: spaceHashKey,
        spaceKeys: {_epoch: spaceKey0},
      );
      final bundleCiphertext = crypto.seal(
        key: crypto.deriveSubkey(
          masterKey: recoverySecretBytes,
          context: SyncCrypto.recoveryContext,
        ),
        plaintext: utf8.encode(canonicalJson(bundle.toJson())),
        domain: SyncCrypto.recoveryDomain,
      );
      final keyEnvelope = crypto.sealTo(
        publicKey: wrap.publicKey,
        message: utf8.encode(
          canonicalJson(keyEnvelopePayload(spaceHashKey, {_epoch: spaceKey0})),
        ),
      );

      await db.transaction(() async {
        final updated =
            await (db.update(
              db.spaceConfigs,
            )..where((table) => table.id.equals(1))).write(
              SpaceConfigsCompanion(ownerSignPub: Value(_hex(ownerSignPub))),
            );
        if (updated != 1) {
          throw InconsistentIdentity('Space config row is missing');
        }
        await db
            .into(db.recoveryBundles)
            .insertOnConflictUpdate(
              RecoveryBundlesCompanion.insert(
                spaceId: space.spaceId,
                ciphertext: bundleCiphertext,
                updatedAt: now,
              ),
            );
        await db
            .into(db.keyEnvelopes)
            .insertOnConflictUpdate(
              KeyEnvelopesCompanion.insert(
                spaceId: space.spaceId,
                epoch: _epoch,
                deviceId: deviceId,
                envelope: keyEnvelope,
              ),
            );
        await upsertTrustedDevice(
          db,
          cert,
          crypto: crypto,
          issuerPublicKey: ownerSignPub,
        );
      });

      return IdentityArtifacts(
        identity: IdentityState(
          spaceId: space.spaceId,
          epoch: _epoch,
          deviceId: deviceId,
          deviceSignSeed: deviceSignSeed,
          deviceWrapSecret: wrap.secretKey,
          spaceHashKey: spaceHashKey,
          spaceKeys: {_epoch: spaceKey0},
          ownerSignPub: ownerSignPub,
        ),
        recoverySecret: recoverySecret,
        cert: cert,
        keyEnvelope: keyEnvelope,
        recoveryBundleCiphertext: bundleCiphertext,
      );
    } finally {
      ownerSeed.fillRange(0, ownerSeed.length, 0);
    }
  }

  /// Queues all existing entities for sync, then confirms the pending setup.
  Future<void> confirmEnable() async {
    final pending = await keyManager.readString(pendingEnableName);
    if (pending == null) {
      if (await _readEnabled() != null) return;
      throw SetupNotStarted('beginEnable has not been called');
    }
    if (await _readEnabled() == null) {
      throw SetupNotStarted('Sync identity setup is incomplete');
    }

    await markAllDirty();
    await keyManager.deleteKey(pendingEnableName);
  }

  /// Queues every chat, item and attachment for sync.
  Future<void> markAllDirty() => db.transaction(() async {
    for (final row in await db.select(db.chats).get()) {
      await _markDirty('chat', row.id);
    }
    for (final row in await db.select(db.items).get()) {
      await _markDirty('item', row.id);
    }
    for (final row in await db.select(db.attachments).get()) {
      await _markDirty('attachment', row.id);
    }
  });

  /// Rolls back a pending setup; no-op when nothing is pending.
  Future<void> abortEnable() async {
    if (await keyManager.readString(pendingEnableName) != null) {
      await _rollbackPending();
    }
  }

  /// Returns the enabled identity, or null when sync is off or unconfirmed.
  Future<IdentityState?> load() async {
    if (await keyManager.readString(pendingEnableName) != null) return null;
    return _readEnabled();
  }

  /// Returns this device's cached certificate, or null when absent.
  Future<DeviceCert?> loadCert() async {
    final deviceId = await keyManager.deviceId();
    final row =
        await (db.select(db.devicesCache)..where(
              (table) =>
                  table.deviceId.equals(deviceId) & table.cert.isNotNull(),
            ))
            .getSingleOrNull();
    final certJson = row?.cert;
    if (certJson == null) return null;
    try {
      return DeviceCert.fromJson(jsonDecode(certJson) as Map<String, Object?>);
    } on Object {
      throw IdentityException('Device certificate is malformed');
    }
  }

  /// Persists an already-verified joined identity.
  Future<void> writeJoinedIdentity({
    required String spaceId,
    required List<int> ownerSignPub,
    required List<int> deviceSignSeed,
    required List<int> deviceWrapSecret,
    required List<int> spaceHashKey,
    required Map<int, List<int>> spaceKeys,
    required DeviceCert cert,
  }) async {
    _requireKeyBytes(ownerSignPub, 'ownerSignPub');
    _requireKeyBytes(deviceSignSeed, 'deviceSignSeed');
    _requireKeyBytes(deviceWrapSecret, 'deviceWrapSecret');
    _requireKeyBytes(spaceHashKey, 'spaceHashKey');
    if (spaceKeys.length != 1 || !spaceKeys.containsKey(_epoch)) {
      throw IdentityException('Joined identity requires only epoch 0');
    }
    final spaceKey = _requireKeyBytes(spaceKeys[_epoch]!, 'space key');
    if (cert.deviceId != await keyManager.deviceId()) {
      throw IdentityException('Certificate belongs to another device');
    }
    if (cert.spaceId != spaceId) {
      throw IdentityException('Certificate belongs to another space');
    }

    await keyManager.writeBytes(spaceHashKeyName, spaceHashKey);
    await keyManager.writeBytes(spaceKeyName, spaceKey);
    await keyManager.writeBytes(deviceSignSeedName, deviceSignSeed);
    await keyManager.writeBytes(deviceWrapSecretName, deviceWrapSecret);

    await db.transaction(() async {
      final updated =
          await (db.update(
            db.spaceConfigs,
          )..where((table) => table.id.equals(1))).write(
            SpaceConfigsCompanion(
              spaceId: Value(spaceId),
              ownerSignPub: Value(_hex(ownerSignPub)),
            ),
          );
      if (updated != 1) {
        throw InconsistentIdentity('Space config row is missing');
      }
      await db
          .into(db.devicesCache)
          .insertOnConflictUpdate(
            DevicesCacheCompanion.insert(
              deviceId: cert.deviceId,
              signPub: Value(_hex(cert.signPub)),
              wrapPub: Value(_hex(cert.wrapPub)),
              cert: Value(canonicalJson(cert.toJson())),
            ),
          );
    });
    // A join supersedes any pending enable marker left by earlier setup.
    await keyManager.deleteKey(pendingEnableName);
  }

  Future<void> _markDirty(String entityType, String entityId) => db
      .into(db.syncDirty)
      .insert(
        SyncDirtyCompanion.insert(entityType: entityType, entityId: entityId),
        mode: InsertMode.insertOrIgnore,
      );

  Future<IdentityState?> _readEnabled() async {
    final space = await _spaceConfigOrNull();
    final ownerHex = space?.ownerSignPub;
    final keys = [
      await keyManager.readBytes(deviceSignSeedName),
      await keyManager.readBytes(deviceWrapSecretName),
      await keyManager.readBytes(spaceHashKeyName),
      await keyManager.readBytes(spaceKeyName),
    ];
    final present = keys.whereType<List<int>>().toList();
    if (ownerHex == null && present.isEmpty) return null;
    if (ownerHex == null || present.length != keys.length) {
      throw InconsistentIdentity('Sync identity is partially set up');
    }
    if (present.any((key) => key.length != _keyBytes)) {
      throw InconsistentIdentity('Sync identity has a malformed key');
    }
    final ownerSignPub = _decodeHex(ownerHex);
    if (ownerSignPub.length != _keyBytes) {
      throw InconsistentIdentity('Owner public key is malformed');
    }
    final deviceId = await keyManager.deviceId();
    return IdentityState(
      spaceId: space!.spaceId,
      epoch: _epoch,
      deviceId: deviceId,
      deviceSignSeed: present[0],
      deviceWrapSecret: present[1],
      spaceHashKey: present[2],
      spaceKeys: {_epoch: present[3]},
      ownerSignPub: ownerSignPub,
    );
  }

  Future<IdentityArtifacts> _existingArtifacts(IdentityState identity) async {
    final bundle =
        await (db.select(db.recoveryBundles)
              ..where((table) => table.spaceId.equals(identity.spaceId)))
            .getSingleOrNull();
    final envelope =
        await (db.select(db.keyEnvelopes)..where(
              (table) =>
                  table.spaceId.equals(identity.spaceId) &
                  table.epoch.equals(identity.epoch) &
                  table.deviceId.equals(identity.deviceId),
            ))
            .getSingleOrNull();
    final device =
        await (db.select(db.devicesCache)
              ..where((table) => table.deviceId.equals(identity.deviceId)))
            .getSingleOrNull();
    final certJson = device?.cert;
    if (bundle == null || envelope == null || certJson == null) {
      throw InconsistentIdentity('Sync identity artifacts are missing');
    }
    return IdentityArtifacts(
      identity: identity,
      recoverySecret: null,
      cert: DeviceCert.fromJson(jsonDecode(certJson) as Map<String, Object?>),
      keyEnvelope: envelope.envelope,
      recoveryBundleCiphertext: bundle.ciphertext,
    );
  }

  Future<void> _rollbackPending() async {
    final deviceId = await keyManager.deviceId();
    for (final name in const [
      spaceHashKeyName,
      spaceKeyName,
      deviceSignSeedName,
      deviceWrapSecretName,
    ]) {
      await keyManager.deleteKey(name);
    }
    final space = await _spaceConfigOrNull();
    if (space != null) {
      await db.transaction(() async {
        await (db.update(db.spaceConfigs)..where((table) => table.id.equals(1)))
            .write(const SpaceConfigsCompanion(ownerSignPub: Value(null)));
        await (db.delete(
          db.recoveryBundles,
        )..where((table) => table.spaceId.equals(space.spaceId))).go();
        await (db.delete(
          db.keyEnvelopes,
        )..where((table) => table.spaceId.equals(space.spaceId))).go();
        await (db.delete(
          db.devicesCache,
        )..where((table) => table.deviceId.equals(deviceId))).go();
      });
    }
    await keyManager.deleteKey(pendingEnableName);
  }

  Uint8List _random(int length) => crypto.sodium.randombytes.buf(length);

  Future<SpaceConfigRow?> _spaceConfigOrNull() =>
      db.select(db.spaceConfigs).getSingleOrNull();

  Future<SpaceConfigRow> _requireSpaceConfig() async {
    final space = await _spaceConfigOrNull();
    if (space == null) throw InconsistentIdentity('Space config is missing');
    return space;
  }

  DeviceCert _adminCert({
    required String spaceId,
    required String deviceId,
    required int issuedAt,
    required List<int> ownerSeed,
    required List<int> signPub,
    required List<int> wrapPub,
  }) => createPeerCert(
    spaceId: spaceId,
    deviceId: deviceId,
    issuerDeviceId: null,
    issuerSeed: ownerSeed,
    signPub: signPub,
    wrapPub: wrapPub,
    issuedAt: issuedAt,
    crypto: crypto,
  );
}

/// Builds and signs a device certificate. A null [issuerDeviceId] makes the
/// owner root certificate.
DeviceCert createPeerCert({
  required String spaceId,
  required String deviceId,
  required String? issuerDeviceId,
  required List<int> issuerSeed,
  required List<int> signPub,
  required List<int> wrapPub,
  int? issuedAt,
  SyncCrypto? crypto,
}) {
  final timestamp = issuedAt ?? DateTime.now().millisecondsSinceEpoch;
  final payload = <String, Object?>{
    'admin': true,
    'deviceId': deviceId,
    'issuedAt': timestamp,
    'issuerDeviceId': issuerDeviceId,
    'signPub': _hex(signPub),
    'spaceId': spaceId,
    'wrapPub': _hex(wrapPub),
  };
  return DeviceCert(
    spaceId: spaceId,
    deviceId: deviceId,
    admin: true,
    issuedAt: timestamp,
    issuerDeviceId: issuerDeviceId,
    signPub: signPub,
    wrapPub: wrapPub,
    signature: base64Encode(
      (crypto ?? _defaultCrypto).sign(
        seed: issuerSeed,
        message: utf8.encode(canonicalJson(payload)),
      ),
    ),
  );
}

/// Verifies [cert] up its issuer chain to a certificate signed by the owner.
bool verifyCertChain({
  required DeviceCert cert,
  required List<int> ownerSignPub,
  required Map<String, DeviceCert> roster,
  int maxDepth = 8,
  SyncCrypto? crypto,
}) {
  final verifier = crypto ?? _defaultCrypto;
  var current = cert;
  for (var depth = 0; depth < maxDepth; depth++) {
    if (!current.admin || current.spaceId != cert.spaceId) return false;
    final issuerId = current.issuerDeviceId;
    final issuer = issuerId == null ? null : roster[issuerId];
    final issuerKey = issuerId == null ? ownerSignPub : issuer?.signPub;
    if (issuerKey == null) return false;
    if (!verifyDeviceCert(
      current,
      crypto: verifier,
      issuerPublicKey: issuerKey,
    )) {
      return false;
    }
    if (issuerId == null) return true;
    current = issuer!;
  }
  return false;
}

Map<String, Object?> keyEnvelopePayload(
  List<int> spaceHashKey,
  Map<int, List<int>> spaceKeys,
) => {
  'purpose': SyncCrypto.keyEnvelopeDomain,
  'spaceHashKey': _hex(spaceHashKey),
  'spaceKeys': [
    for (final entry in spaceKeys.entries)
      {'epoch': entry.key, 'key': _hex(entry.value)},
  ],
};

/// Decrypts the stored recovery bundle with its one-time secret.
RecoveryBundle decryptRecoveryBundle({
  required String recoverySecret,
  required List<int> ciphertext,
  required SyncCrypto crypto,
}) {
  final List<int> secret;
  try {
    secret = _decodeHex(recoverySecret);
  } on IdentityException {
    throw RecoverySecretWrong('Recovery secret is malformed');
  }
  if (secret.length != _keyBytes) {
    throw RecoverySecretWrong('Recovery secret must be 32 bytes');
  }
  final Uint8List plaintext;
  try {
    plaintext = crypto.open(
      key: crypto.deriveSubkey(
        masterKey: secret,
        context: SyncCrypto.recoveryContext,
      ),
      sealed: ciphertext,
      domain: SyncCrypto.recoveryDomain,
    );
  } on SyncCryptoException {
    throw RecoverySecretWrong('Recovery secret does not open the bundle');
  }
  try {
    return RecoveryBundle.fromJson(
      jsonDecode(utf8.decode(plaintext)) as Map<String, Object?>,
    );
  } on Object {
    throw IdentityException('Recovery bundle is malformed');
  }
}

bool verifyDeviceCert(
  DeviceCert cert, {
  required SyncCrypto crypto,
  required List<int> issuerPublicKey,
}) {
  try {
    return crypto.verify(
      publicKey: issuerPublicKey,
      message: utf8.encode(canonicalJson(cert.toPayload())),
      signature: base64Decode(cert.signature),
    );
  } on FormatException {
    return false;
  }
}

/// Verifies [cert] and inserts or updates its `devices_cache` row.
Future<void> upsertTrustedDevice(
  AppDatabase db,
  DeviceCert cert, {
  required SyncCrypto crypto,
  required List<int> issuerPublicKey,
}) async {
  if (!verifyDeviceCert(
    cert,
    crypto: crypto,
    issuerPublicKey: issuerPublicKey,
  )) {
    throw IdentityException('Device certificate signature is invalid');
  }
  await db
      .into(db.devicesCache)
      .insertOnConflictUpdate(
        DevicesCacheCompanion.insert(
          deviceId: cert.deviceId,
          signPub: Value(_hex(cert.signPub)),
          wrapPub: Value(_hex(cert.wrapPub)),
          cert: Value(canonicalJson(cert.toJson())),
        ),
      );
}

List<int> _requireKeyBytes(List<int> key, String name) {
  if (key.length != _keyBytes) {
    throw IdentityException('$name must be $_keyBytes bytes');
  }
  return key;
}

String _hex(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

List<int> _decodeHex(String hex) {
  if (hex.length.isOdd) throw IdentityException('Malformed hex');
  final out = <int>[];
  for (var i = 0; i < hex.length; i += 2) {
    final byte = int.tryParse(hex.substring(i, i + 2), radix: 16);
    if (byte == null) throw IdentityException('Malformed hex');
    out.add(byte);
  }
  return out;
}
