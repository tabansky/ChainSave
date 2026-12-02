import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../ids/ids.dart';
import '../time/hlc.dart';
import 'canonical_json.dart';
import 'entity_payload.dart';
import 'identity.dart';
import 'manifest.dart';
import 'sync_crypto.dart';

class ChangeSetException implements Exception {
  ChangeSetException(this.message);

  final String message;

  @override
  String toString() => 'ChangeSetException: $message';
}

class MissingEntity extends ChangeSetException {
  MissingEntity(super.message);
}

class MissingBlobMeta extends ChangeSetException {
  MissingBlobMeta(super.message);
}

/// A same-base apply produced a different state hash: corruption or a
/// non-deterministic merge, not ordinary divergence (spec §7).
class StateHashMismatch extends ChangeSetException {
  StateHashMismatch(super.message);
}

class ApplyResult {
  const ApplyResult({required this.mergedStateHash, required this.changed});

  final String mergedStateHash;
  final bool changed;
}

/// One diff to send to a relay: encrypted entities, an encrypted manifest
/// delta and a detached signature (spec §7).
class ChangeSet {
  const ChangeSet({
    required this.baseStateHash,
    required this.blobs,
    required this.changeId,
    required this.createdAt,
    required this.entities,
    required this.epoch,
    required this.manifestDelta,
    required this.newStateHash,
    required this.schemaVersion,
    required this.senderDeviceId,
    required this.spaceId,
    required this.signature,
    this.deltaEntities = const [],
  });

  final String baseStateHash;
  final List<ManifestBlob> blobs;
  final String changeId;
  final int createdAt;

  /// AEAD ciphertext (nonce prefix included), sorted by `(type, id)`.
  final List<List<int>> entities;
  final int epoch;

  /// AEAD ciphertext of the canonical `{"entities": [...]}` delta.
  final List<int> manifestDelta;
  final String newStateHash;
  final int schemaVersion;
  final String senderDeviceId;
  final String spaceId;
  final List<int> signature;

  /// Unsigned plaintext entries behind [manifestDelta].
  final List<ManifestEntity> deltaEntities;

  Map<String, Object?> toPayload() => {
    'baseStateHash': baseStateHash,
    'blobs': [for (final blob in blobs) blob.toJson()],
    'changeId': changeId,
    'createdAt': createdAt,
    'entities': [for (final entity in entities) base64Encode(entity)],
    'epoch': epoch,
    'manifestDelta': base64Encode(manifestDelta),
    'newStateHash': newStateHash,
    'schemaVersion': schemaVersion,
    'senderDeviceId': senderDeviceId,
    'spaceId': spaceId,
  };

  Map<String, Object?> toJson() => {
    ...toPayload(),
    'signature': base64Encode(signature),
  };
}

Future<ChangeSet> buildChangeSet(
  AppDatabase db, {
  required IdentityState identity,
  required SyncCrypto crypto,
  required String baseStateHash,
  DateTime? now,
}) async {
  final dirty = await db.select(db.syncDirty).get();
  final entities = <SyncEntity>[];
  final blobsById = <String, BlobMetaRow>{};
  final liveDirtyBlobIds = <String>{};

  for (final entry in dirty) {
    switch (entry.entityType) {
      case 'chat':
        final row = await _one(
          db.select(db.chats)..where((t) => t.id.equals(entry.entityId)),
        );
        if (row == null) {
          throw MissingEntity('chat ${entry.entityId} is dirty but missing');
        }
        entities.add(chatSyncEntity(row));
      case 'item':
        final row = await _one(
          db.select(db.items)..where((t) => t.id.equals(entry.entityId)),
        );
        if (row == null) {
          throw MissingEntity('item ${entry.entityId} is dirty but missing');
        }
        final tags = await (db.select(
          db.itemTags,
        )..where((t) => t.itemId.equals(row.id))).get();
        entities.add(itemSyncEntity(row, tags: tags));
      case 'attachment':
        final row = await _one(
          db.select(db.attachments)..where((t) => t.id.equals(entry.entityId)),
        );
        if (row == null) {
          throw MissingEntity(
            'attachment ${entry.entityId} is dirty but missing',
          );
        }
        final blob = await _one(
          db.select(db.blobMeta)..where((t) => t.id.equals(row.blobId)),
        );
        if (blob == null) {
          throw MissingBlobMeta(
            'attachment ${row.id} has no blob_meta for ${row.blobId}',
          );
        }
        blobsById[blob.id] = blob;
        if (!row.deleted) liveDirtyBlobIds.add(blob.id);
        entities.add(attachmentSyncEntity(row, blob: blob));
      default:
        throw ChangeSetException(
          'Unknown dirty entity type: ${entry.entityType}',
        );
    }
  }

  entities.sort((a, b) {
    final byType = a.type.compareTo(b.type);
    return byType != 0 ? byType : a.id.compareTo(b.id);
  });

  final epochKey = identity.spaceKey(identity.epoch);
  final entityKey = crypto.deriveSubkey(
    masterKey: epochKey,
    context: SyncCrypto.entityContext,
  );
  final manifestKey = crypto.deriveSubkey(
    masterKey: epochKey,
    context: SyncCrypto.manifestContext,
  );

  final encryptedEntities = [
    for (final entity in entities)
      crypto.seal(
        key: entityKey,
        plaintext: utf8.encode(
          canonicalJson({'type': entity.type, 'payload': entity.payload}),
        ),
        domain: SyncCrypto.entityDomain(entity.type),
      ),
  ];
  final deltaEntities = [
    for (final entity in entities)
      ManifestEntity(
        type: entity.type,
        id: entity.id,
        hlc: entity.hlc,
        deleted: entity.deleted,
        versionHash: entity.versionHash(identity.spaceHashKey),
      ),
  ];
  final manifestDelta = crypto.seal(
    key: manifestKey,
    plaintext: utf8.encode(
      canonicalJson({
        'entities': [for (final entity in deltaEntities) entity.toJson()],
      }),
    ),
    domain: SyncCrypto.manifestDomain,
  );

  final blobIds = liveDirtyBlobIds.toList()..sort();
  final blobs = [
    for (final id in blobIds)
      ManifestBlob(
        id: id,
        hash: blobsById[id]!.sha256,
        size: blobsById[id]!.sizeBytes,
      ),
  ];

  final manifest = await buildSyncManifest(
    db,
    spaceId: identity.spaceId,
    spaceHashKey: identity.spaceHashKey,
    epoch: identity.epoch,
  );
  final newStateHash = manifest.stateHash(identity.spaceHashKey);

  final changeId = Ids().newId();
  final createdAt = (now ?? DateTime.now()).millisecondsSinceEpoch;
  ChangeSet withSignature(List<int> signature) => ChangeSet(
    baseStateHash: baseStateHash,
    blobs: blobs,
    changeId: changeId,
    createdAt: createdAt,
    entities: encryptedEntities,
    epoch: identity.epoch,
    manifestDelta: manifestDelta,
    newStateHash: newStateHash,
    schemaVersion: syncSchemaVersion,
    senderDeviceId: identity.deviceId,
    spaceId: identity.spaceId,
    signature: signature,
    deltaEntities: deltaEntities,
  );

  final unsigned = withSignature(const []);
  final signature = crypto.sign(
    seed: identity.deviceSignSeed,
    message: utf8.encode(canonicalJson(unsigned.toPayload())),
  );
  return withSignature(signature);
}

/// Clears dirty rows only when the row still has the HLC that was sent, so a
/// late ACK cannot swallow a newer local edit.
Future<void> markChangeSetSynced(AppDatabase db, ChangeSet changeSet) =>
    db.transaction(() async {
      for (final delta in changeSet.deltaEntities) {
        final currentHlc = await _currentHlc(db, delta.type, delta.id);
        if (currentHlc != delta.hlc) continue;
        await (db.delete(db.syncDirty)..where(
              (t) =>
                  t.entityType.equals(delta.type) & t.entityId.equals(delta.id),
            ))
            .go();
      }
    });

/// Verifies and merges [changeSet] into [db] in one transaction (spec §8).
/// A receiver whose pre-apply hash differs from [ChangeSet.baseStateHash]
/// merges by LWW and keeps its own merged hash.
Future<ApplyResult> applyChangeSet(
  AppDatabase db,
  ChangeSet changeSet, {
  required IdentityState identity,
  required SyncCrypto crypto,
  DateTime? now,
}) => db.transaction(
  () => _applyChangeSet(
    db,
    changeSet,
    identity: identity,
    crypto: crypto,
    now: now ?? DateTime.now(),
  ),
);

Future<ApplyResult> _applyChangeSet(
  AppDatabase db,
  ChangeSet changeSet, {
  required IdentityState identity,
  required SyncCrypto crypto,
  required DateTime now,
}) async {
  if (changeSet.spaceId != identity.spaceId) {
    throw ChangeSetException('Change set belongs to another space');
  }
  if (changeSet.schemaVersion != syncSchemaVersion) {
    throw ChangeSetException(
      'Unsupported schema version ${changeSet.schemaVersion}',
    );
  }
  final sender = await _one(
    db.select(db.devicesCache)
      ..where((t) => t.deviceId.equals(changeSet.senderDeviceId)),
  );
  if (sender == null) {
    throw ChangeSetException('Unknown sender ${changeSet.senderDeviceId}');
  }
  if (sender.revoked) {
    throw ChangeSetException('Sender ${changeSet.senderDeviceId} is revoked');
  }
  final signPub = _tryDecodeHex(sender.signPub);
  if (signPub == null ||
      !crypto.verify(
        publicKey: signPub,
        message: utf8.encode(canonicalJson(changeSet.toPayload())),
        signature: changeSet.signature,
      )) {
    throw ChangeSetException('Change set signature is invalid');
  }

  final epochKey = identity.spaceKey(changeSet.epoch);
  final entityKey = crypto.deriveSubkey(
    masterKey: epochKey,
    context: SyncCrypto.entityContext,
  );
  final manifestKey = crypto.deriveSubkey(
    masterKey: epochKey,
    context: SyncCrypto.manifestContext,
  );

  final List<ManifestEntity> delta;
  try {
    final decoded = jsonDecode(
      utf8.decode(
        crypto.open(
          key: manifestKey,
          sealed: changeSet.manifestDelta,
          domain: SyncCrypto.manifestDomain,
        ),
      ),
    ) as Map<String, Object?>;
    delta = [
      for (final raw in decoded['entities'] as List<Object?>)
        _manifestEntity(raw as Map<String, Object?>),
    ];
  } on ChangeSetException {
    rethrow;
  } on Object {
    throw ChangeSetException('Manifest delta is corrupted');
  }

  if (changeSet.entities.length != delta.length) {
    throw ChangeSetException('Entity count does not match manifest delta');
  }

  final parsed = <({ManifestEntity delta, Map<String, Object?> payload})>[];
  try {
    for (var i = 0; i < delta.length; i++) {
      final entry = delta[i];
      final decoded = jsonDecode(
        utf8.decode(
          crypto.open(
            key: entityKey,
            sealed: changeSet.entities[i],
            domain: SyncCrypto.entityDomain(entry.type),
          ),
        ),
      ) as Map<String, Object?>;
      if (decoded['type'] != entry.type) {
        throw ChangeSetException('Entity type does not match manifest delta');
      }
      final payload = decoded['payload'] as Map<String, Object?>;
      if (payload['id'] != entry.id) {
        throw ChangeSetException('Entity id does not match manifest delta');
      }
      parsed.add((delta: entry, payload: payload));
    }
  } on ChangeSetException {
    rethrow;
  } on Object {
    throw ChangeSetException('Change set entities are corrupted');
  }

  for (final entity in parsed) {
    _requireNotFuture(entity.delta.hlc, now);
    _requireNotFuture(entity.payload['hlc'] as String?, now);
    final fieldHlc = entity.payload['fieldHlc'];
    if (fieldHlc is Map) {
      for (final value in fieldHlc.values) {
        if (value is String) _requireNotFuture(value, now);
      }
    }
  }
  for (final delta in changeSet.deltaEntities) {
    _requireNotFuture(delta.hlc, now);
  }

  final before = await buildSyncManifestInTransaction(
    db,
    spaceId: identity.spaceId,
    spaceHashKey: identity.spaceHashKey,
    epoch: identity.epoch,
  );
  final beforeHash = before.stateHash(identity.spaceHashKey);

  for (final entity in parsed) {
    if (!const {'chat', 'item', 'attachment'}.contains(entity.delta.type)) {
      throw ChangeSetException('Unknown entity type ${entity.delta.type}');
    }
  }

  var changed = false;
  // Dependency order regardless of how the sender sorted the entities.
  final ordered = [
    ...parsed.where((e) => e.delta.type == 'chat'),
    ...parsed.where((e) => e.delta.type == 'item'),
    // Attachments, tags, cascades and FTS arrive in Task 8.
    ...parsed.where((e) => e.delta.type == 'attachment'),
  ];
  for (final entity in ordered) {
    final applied = switch (entity.delta.type) {
      'chat' => await _applyChat(
        db,
        entity.delta,
        entity.payload,
        identity.spaceHashKey,
      ),
      'item' => await _applyItem(
        db,
        entity.delta,
        entity.payload,
        identity.spaceHashKey,
      ),
      _ => false,
    };
    changed = applied || changed;
  }

  final after = await buildSyncManifestInTransaction(
    db,
    spaceId: identity.spaceId,
    spaceHashKey: identity.spaceHashKey,
    epoch: identity.epoch,
  );
  final mergedStateHash = after.stateHash(identity.spaceHashKey);
  if (beforeHash == changeSet.baseStateHash &&
      mergedStateHash != changeSet.newStateHash) {
    throw StateHashMismatch(
      'Merged state hash $mergedStateHash does not match '
      '${changeSet.newStateHash}',
    );
  }
  return ApplyResult(mergedStateHash: mergedStateHash, changed: changed);
}

ManifestEntity _manifestEntity(Map<String, Object?> json) => ManifestEntity(
  type: json['type'] as String,
  id: json['id'] as String,
  hlc: json['hlc'] as String,
  deleted: json['deleted'] as bool,
  versionHash: json['versionHash'] as String,
);

void _requireNotFuture(String? value, DateTime now) {
  if (value == null) return;
  if (isFuture(Hlc.parse(value), now)) {
    throw ChangeSetException('HLC $value is too far in the future');
  }
}

Future<bool> _applyChat(
  AppDatabase db,
  ManifestEntity delta,
  Map<String, Object?> payload,
  List<int> spaceHashKey,
) async {
  final local = await _one(
    db.select(db.chats)..where((t) => t.id.equals(delta.id)),
  );
  final name = payload['name'] as String;
  final hlc = payload['hlc'] as String;
  final deleted = payload['deleted'] as bool? ?? false;
  final updatedAt = payload['updatedAt'] as int;
  final incomingFields = _fieldHlcMap(payload['fieldHlc']);

  if (local == null) {
    await db
        .into(db.chats)
        .insert(
          ChatsCompanion.insert(
            id: delta.id,
            name: name,
            nameNormalized: name.toLowerCase(),
            isSaved: Value(payload['isSaved'] as bool? ?? false),
            hlc: hlc,
            fieldHlc: Value(jsonEncode(incomingFields)),
            deleted: Value(deleted),
            createdAt: payload['createdAt'] as int,
            updatedAt: updatedAt,
          ),
        );
    return true;
  }

  final localFields = _fieldHlcMap(local.fieldHlc);
  final mergedHlc = _maxHlc(local.hlc, hlc);
  final mergedUpdatedAt = local.updatedAt > updatedAt
      ? local.updatedAt
      : updatedAt;

  // Tombstones win over live edits on either side; keep the latest stamps.
  if (local.deleted || deleted) {
    if (local.deleted &&
        local.hlc == mergedHlc &&
        local.updatedAt == mergedUpdatedAt) {
      return false;
    }
    await (db.update(db.chats)..where((t) => t.id.equals(delta.id))).write(
      ChatsCompanion(
        deleted: const Value(true),
        hlc: Value(mergedHlc),
        updatedAt: Value(mergedUpdatedAt),
      ),
    );
    return true;
  }

  final mergedFields = {...localFields};
  var mergedName = local.name;
  if (_incomingWins(
    incomingHlc: incomingFields['name'],
    localHlc: localFields['name'],
    incomingVersionHash: delta.versionHash,
    localVersionHash: chatSyncEntity(local).versionHash(spaceHashKey),
    incomingDeviceId: Hlc.parse(hlc).deviceId,
    localDeviceId: Hlc.parse(local.hlc).deviceId,
  )) {
    mergedName = name;
    mergedFields['name'] = incomingFields['name']!;
  }

  final nameChanged = mergedName != local.name;
  if (!nameChanged &&
      _sameFieldMap(mergedFields, localFields) &&
      local.hlc == mergedHlc &&
      local.updatedAt == mergedUpdatedAt) {
    return false;
  }
  await (db.update(db.chats)..where((t) => t.id.equals(delta.id))).write(
    ChatsCompanion(
      name: Value(mergedName),
      nameNormalized: Value(mergedName.toLowerCase()),
      hlc: Value(mergedHlc),
      fieldHlc: Value(jsonEncode(mergedFields)),
      updatedAt: Value(mergedUpdatedAt),
    ),
  );
  return true;
}

Future<bool> _applyItem(
  AppDatabase db,
  ManifestEntity delta,
  Map<String, Object?> payload,
  List<int> spaceHashKey,
) async {
  final local = await _one(
    db.select(db.items)..where((t) => t.id.equals(delta.id)),
  );
  final hlc = payload['hlc'] as String;
  final deleted = payload['deleted'] as bool? ?? false;
  final updatedAt = payload['updatedAt'] as int;
  final incomingFields = _fieldHlcMap(payload['fieldHlc']);

  if (local == null) {
    await db
        .into(db.items)
        .insert(
          ItemsCompanion.insert(
            id: delta.id,
            chatId: payload['chatId'] as String,
            itemText: Value(payload['text'] as String?),
            url: Value(payload['url'] as String?),
            title: Value(payload['title'] as String?),
            description: Value(payload['description'] as String?),
            domain: Value(payload['domain'] as String?),
            hlc: hlc,
            fieldHlc: Value(jsonEncode(incomingFields)),
            deleted: Value(deleted),
            createdAt: payload['createdAt'] as int,
            updatedAt: updatedAt,
          ),
        );
    return true;
  }

  final localFields = _fieldHlcMap(local.fieldHlc);
  final mergedHlc = _maxHlc(local.hlc, hlc);
  final mergedUpdatedAt = local.updatedAt > updatedAt
      ? local.updatedAt
      : updatedAt;

  if (local.deleted || deleted) {
    if (local.deleted &&
        local.hlc == mergedHlc &&
        local.updatedAt == mergedUpdatedAt) {
      return false;
    }
    await (db.update(db.items)..where((t) => t.id.equals(delta.id))).write(
      ItemsCompanion(
        deleted: const Value(true),
        hlc: Value(mergedHlc),
        updatedAt: Value(mergedUpdatedAt),
      ),
    );
    return true;
  }

  // shortcut: item tags are not merged until Task 8, so the local version
  // hash used for an equal-HLC tie ignores them.
  final localVersionHash = itemSyncEntity(local).versionHash(spaceHashKey);
  final incomingDeviceId = Hlc.parse(hlc).deviceId;
  final localDeviceId = Hlc.parse(local.hlc).deviceId;
  final mergedFields = {...localFields};

  bool wins(String field) => _incomingWins(
    incomingHlc: incomingFields[field],
    localHlc: localFields[field],
    incomingVersionHash: delta.versionHash,
    localVersionHash: localVersionHash,
    incomingDeviceId: incomingDeviceId,
    localDeviceId: localDeviceId,
  );

  var text = local.itemText;
  if (wins('text')) {
    text = payload['text'] as String?;
    mergedFields['text'] = incomingFields['text']!;
  }
  var url = local.url;
  if (wins('url')) {
    url = payload['url'] as String?;
    mergedFields['url'] = incomingFields['url']!;
  }
  var title = local.title;
  if (wins('title')) {
    title = payload['title'] as String?;
    mergedFields['title'] = incomingFields['title']!;
  }
  var description = local.description;
  if (wins('description')) {
    description = payload['description'] as String?;
    mergedFields['description'] = incomingFields['description']!;
  }
  var domain = local.domain;
  if (wins('domain')) {
    domain = payload['domain'] as String?;
    mergedFields['domain'] = incomingFields['domain']!;
  }

  if (text == local.itemText &&
      url == local.url &&
      title == local.title &&
      description == local.description &&
      domain == local.domain &&
      _sameFieldMap(mergedFields, localFields) &&
      local.hlc == mergedHlc &&
      local.updatedAt == mergedUpdatedAt) {
    return false;
  }
  await (db.update(db.items)..where((t) => t.id.equals(delta.id))).write(
    ItemsCompanion(
      itemText: Value(text),
      url: Value(url),
      title: Value(title),
      description: Value(description),
      domain: Value(domain),
      hlc: Value(mergedHlc),
      fieldHlc: Value(jsonEncode(mergedFields)),
      updatedAt: Value(mergedUpdatedAt),
    ),
  );
  return true;
}

/// Field-level LWW: newer HLC wins, then the larger version hash, then the
/// larger device id.
bool _incomingWins({
  required String? incomingHlc,
  required String? localHlc,
  required String incomingVersionHash,
  required String localVersionHash,
  required String incomingDeviceId,
  required String localDeviceId,
}) {
  if (incomingHlc == null) return false;
  if (localHlc == null) return true;
  final byHlc = incomingHlc.compareTo(localHlc);
  if (byHlc != 0) return byHlc > 0;
  final byVersion = incomingVersionHash.compareTo(localVersionHash);
  if (byVersion != 0) return byVersion > 0;
  return incomingDeviceId.compareTo(localDeviceId) > 0;
}

Map<String, String> _fieldHlcMap(Object? raw) {
  final decoded = raw is String ? jsonDecode(raw) : raw;
  if (decoded == null) return <String, String>{};
  if (decoded is! Map) {
    throw ChangeSetException('field_hlc must be an object');
  }
  final out = <String, String>{};
  for (final entry in decoded.entries) {
    if (entry.key is! String || entry.value is! String) {
      throw ChangeSetException('field_hlc must map strings to HLC strings');
    }
    out[entry.key as String] = entry.value as String;
  }
  return out;
}

bool _sameFieldMap(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}

String _maxHlc(String a, String b) => a.compareTo(b) >= 0 ? a : b;

List<int>? _tryDecodeHex(String? hex) {
  if (hex == null || hex.length.isOdd) return null;
  final out = <int>[];
  for (var i = 0; i < hex.length; i += 2) {
    final byte = int.tryParse(hex.substring(i, i + 2), radix: 16);
    if (byte == null) return null;
    out.add(byte);
  }
  return out;
}

Future<String?> _currentHlc(AppDatabase db, String type, String id) async {
  switch (type) {
    case 'chat':
      final row = await _one(
        db.select(db.chats)..where((t) => t.id.equals(id)),
      );
      return row?.hlc;
    case 'item':
      final row = await _one(
        db.select(db.items)..where((t) => t.id.equals(id)),
      );
      return row?.hlc;
    case 'attachment':
      final row = await _one(
        db.select(db.attachments)..where((t) => t.id.equals(id)),
      );
      return row?.hlc;
    default:
      return null;
  }
}

Future<T?> _one<T>(Selectable<T> query) => query.getSingleOrNull();
