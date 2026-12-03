import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../ids/ids.dart';
import '../search/search_text.dart';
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

class WrongSpace extends ChangeSetException {
  WrongSpace(super.message);
}

class SchemaVersionMismatch extends ChangeSetException {
  SchemaVersionMismatch(super.message);
}

class UnknownSender extends ChangeSetException {
  UnknownSender(super.message);
}

class RevokedSender extends ChangeSetException {
  RevokedSender(super.message);
}

class BadSignature extends ChangeSetException {
  BadSignature(super.message);
}

/// An entity or manifest delta failed AEAD, JSON or payload validation.
class ChangeSetCorrupted extends ChangeSetException {
  ChangeSetCorrupted(super.message);
}

/// The change set carries an HLC more than the allowed clock skew in the
/// future; the relay retries it once the sender's clock is fixed (spec §9.5).
class FutureHlcQuarantined extends ChangeSetException {
  FutureHlcQuarantined(super.message);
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

  factory ChangeSet.fromJson(Map<String, Object?> json) {
    try {
      final signature = base64Decode(json['signature'] as String);
      if (signature.length != 64) {
        throw const FormatException('signature must be 64 bytes');
      }
      return ChangeSet(
        baseStateHash: json['baseStateHash'] as String,
        blobs: [
          for (final raw in json['blobs'] as List<Object?>)
            _manifestBlob(raw as Map<String, Object?>),
        ],
        changeId: json['changeId'] as String,
        createdAt: json['createdAt'] as int,
        entities: [
          for (final raw in json['entities'] as List<Object?>)
            base64Decode(raw as String),
        ],
        epoch: json['epoch'] as int,
        manifestDelta: base64Decode(json['manifestDelta'] as String),
        newStateHash: json['newStateHash'] as String,
        schemaVersion: json['schemaVersion'] as int,
        senderDeviceId: json['senderDeviceId'] as String,
        spaceId: json['spaceId'] as String,
        signature: signature,
        deltaEntities: const [],
      );
    } on Object catch (error) {
      throw ChangeSetCorrupted('Malformed change set: $error');
    }
  }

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
  HlcClock? clock,
}) => db.transaction(
  () => _applyChangeSet(
    db,
    changeSet,
    identity: identity,
    crypto: crypto,
    now: now ?? DateTime.now(),
    clock: clock,
  ),
);

Future<ApplyResult> _applyChangeSet(
  AppDatabase db,
  ChangeSet changeSet, {
  required IdentityState identity,
  required SyncCrypto crypto,
  required DateTime now,
  HlcClock? clock,
}) async {
  if (changeSet.spaceId != identity.spaceId) {
    throw WrongSpace('Change set belongs to another space');
  }
  if (changeSet.schemaVersion != syncSchemaVersion) {
    throw SchemaVersionMismatch(
      'Unsupported schema version ${changeSet.schemaVersion}',
    );
  }
  final sender = await _one(
    db.select(db.devicesCache)
      ..where((t) => t.deviceId.equals(changeSet.senderDeviceId)),
  );
  if (sender == null) {
    throw UnknownSender('Unknown sender ${changeSet.senderDeviceId}');
  }
  if (sender.revoked) {
    throw RevokedSender('Sender ${changeSet.senderDeviceId} is revoked');
  }
  final signPub = _tryDecodeHex(sender.signPub);
  if (signPub == null ||
      !crypto.verify(
        publicKey: signPub,
        message: utf8.encode(canonicalJson(changeSet.toPayload())),
        signature: changeSet.signature,
      )) {
    throw BadSignature('Change set signature is invalid');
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
    throw ChangeSetCorrupted('Manifest delta is corrupted');
  }

  if (changeSet.entities.length != delta.length) {
    throw ChangeSetCorrupted('Entity count does not match manifest delta');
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
        throw ChangeSetCorrupted(
          'Entity type does not match manifest delta',
        );
      }
      final payload = decoded['payload'] as Map<String, Object?>;
      if (payload['id'] != entry.id) {
        throw ChangeSetCorrupted('Entity id does not match manifest delta');
      }
      parsed.add((delta: entry, payload: payload));
    }
  } on ChangeSetException {
    rethrow;
  } on Object {
    throw ChangeSetCorrupted('Change set entities are corrupted');
  }

  // Signed values are authoritative: the unsigned `deltaEntities` convenience
  // field is never consulted for the future-HLC gate.
  for (final entity in parsed) {
    _requireNotFuture(entity.delta.hlc, now, clock);
    _validatePayload(entity.delta.type, entity.payload, now, clock);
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
      throw ChangeSetCorrupted('Unknown entity type ${entity.delta.type}');
    }
  }

  var changed = false;
  final cascades = <({String chatId, String hlc, int updatedAt})>[];
  final ftsItems = <String>{};
  // Dependency order regardless of how the sender sorted the entities.
  final ordered = [
    ...parsed.where((e) => e.delta.type == 'chat'),
    ...parsed.where((e) => e.delta.type == 'item'),
    ...parsed.where((e) => e.delta.type == 'attachment'),
  ];
  for (final entity in ordered) {
    switch (entity.delta.type) {
      case 'chat':
        final applied = await _applyChat(
          db,
          entity.delta,
          entity.payload,
          identity.spaceHashKey,
        );
        changed = applied.changed || changed;
        if (applied.deleted) {
          cascades.add((
            chatId: entity.delta.id,
            hlc: entity.payload['hlc'] as String,
            updatedAt: entity.payload['updatedAt'] as int,
          ));
        }
      case 'item':
        changed =
            await _applyItem(
              db,
              entity.delta,
              entity.payload,
              identity.spaceHashKey,
            ) ||
            changed;
        ftsItems.add(entity.delta.id);
      case 'attachment':
        changed =
            await _applyAttachment(db, entity.delta, entity.payload) || changed;
        ftsItems.add(entity.payload['itemId'] as String);
    }
  }

  for (final cascade in cascades) {
    final cascaded = await _cascadeChatTombstone(db, cascade);
    changed = cascaded.changed || changed;
    ftsItems.addAll(cascaded.itemIds);
  }

  // Rebuild only when something changed so a repeat apply writes nothing.
  if (changed) {
    for (final itemId in ftsItems) {
      await _rebuildItemFts(db, itemId);
    }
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

ManifestBlob _manifestBlob(Map<String, Object?> json) => ManifestBlob(
  id: json['id'] as String,
  hash: json['hash'] as String,
  size: json['size'] as int,
);

ManifestEntity _manifestEntity(Map<String, Object?> json) => ManifestEntity(
  type: json['type'] as String,
  id: json['id'] as String,
  hlc: json['hlc'] as String,
  deleted: json['deleted'] as bool,
  versionHash: json['versionHash'] as String,
);

/// Validates every HLC carried by the signed, decrypted payload before any
/// write. Malformed values are corruption; far-future values are quarantined.
void _requireNotFuture(Object? value, DateTime now, HlcClock? clock) {
  if (value == null) return;
  if (value is! String) {
    throw ChangeSetCorrupted('HLC is not a string');
  }
  final hlc = _parseHlc(value);
  if (isFuture(hlc, now)) {
    throw FutureHlcQuarantined('HLC $value is too far in the future');
  }
  clock?.observeHlc(hlc);
}

Hlc _parseHlc(String value) {
  try {
    return Hlc.parse(value);
  } on FormatException {
    throw ChangeSetCorrupted('Malformed HLC $value');
  }
}

void _validatePayload(
  String type,
  Map<String, Object?> payload,
  DateTime now,
  HlcClock? clock,
) {
  _requireNotFuture(payload['hlc'], now, clock);
  final fieldHlc = payload['fieldHlc'];
  if (fieldHlc != null) {
    if (fieldHlc is! Map) {
      throw ChangeSetCorrupted('fieldHlc must be an object');
    }
    for (final value in fieldHlc.values) {
      _requireNotFuture(value, now, clock);
    }
  }
  if (type != 'item') return;

  final rawTags = payload['tags'];
  if (rawTags == null) return;
  if (rawTags is! List) {
    throw ChangeSetCorrupted('item tags must be a list');
  }
  final normalizedTags = <String>{};
  for (final entry in rawTags) {
    if (entry is! Map) {
      throw ChangeSetCorrupted('item tag must be an object');
    }
    final normalized = entry['normalized'];
    final name = entry['name'];
    final hlc = entry['hlc'];
    final present = entry['present'] ?? true;
    if (normalized is! String ||
        name is! String ||
        hlc is! String ||
        present is! bool) {
      throw ChangeSetCorrupted('item tag fields are invalid');
    }
    if (!normalizedTags.add(normalized)) {
      throw ChangeSetCorrupted('Duplicate item tag $normalized');
    }
    _requireNotFuture(hlc, now, clock);
  }
}

Future<({bool changed, bool deleted})> _applyChat(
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
    return (changed: true, deleted: deleted);
  }

  final localFields = _fieldHlcMap(local.fieldHlc);
  final mergedHlc = _maxHlc(local.hlc, hlc);
  final mergedUpdatedAt = local.updatedAt > updatedAt
      ? local.updatedAt
      : updatedAt;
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

  // Tombstones win over live edits on either side, but the mutable payload
  // still merges so both sides converge on the same version.
  final tombstoned = local.deleted || deleted;
  final nameChanged = mergedName != local.name;
  if (!nameChanged &&
      tombstoned == local.deleted &&
      _sameFieldMap(mergedFields, localFields) &&
      local.hlc == mergedHlc &&
      local.updatedAt == mergedUpdatedAt) {
    return (changed: false, deleted: tombstoned);
  }
  await (db.update(db.chats)..where((t) => t.id.equals(delta.id))).write(
    ChatsCompanion(
      name: Value(mergedName),
      nameNormalized: Value(mergedName.toLowerCase()),
      deleted: Value(tombstoned),
      hlc: Value(mergedHlc),
      fieldHlc: Value(jsonEncode(mergedFields)),
      updatedAt: Value(mergedUpdatedAt),
    ),
  );
  return (changed: true, deleted: tombstoned);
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
    await _applyTags(db, delta.id, payload['tags']);
    return true;
  }

  final localFields = _fieldHlcMap(local.fieldHlc);
  final mergedHlc = _maxHlc(local.hlc, hlc);
  final mergedUpdatedAt = local.updatedAt > updatedAt
      ? local.updatedAt
      : updatedAt;

  final localTags = await (db.select(
    db.itemTags,
  )..where((t) => t.itemId.equals(delta.id))).get();
  final localVersionHash = itemSyncEntity(
    local,
    tags: localTags,
  ).versionHash(spaceHashKey);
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

  // Tombstones win over live edits on either side, but fields and tags still
  // merge so both sides converge on the same version.
  final tombstoned = local.deleted || deleted;
  final fieldsChanged =
      text != local.itemText ||
      url != local.url ||
      title != local.title ||
      description != local.description ||
      domain != local.domain ||
      tombstoned != local.deleted ||
      !_sameFieldMap(mergedFields, localFields) ||
      local.hlc != mergedHlc ||
      local.updatedAt != mergedUpdatedAt;
  if (fieldsChanged) {
    await (db.update(db.items)..where((t) => t.id.equals(delta.id))).write(
      ItemsCompanion(
        itemText: Value(text),
        url: Value(url),
        title: Value(title),
        description: Value(description),
        domain: Value(domain),
        deleted: Value(tombstoned),
        hlc: Value(mergedHlc),
        fieldHlc: Value(jsonEncode(mergedFields)),
        updatedAt: Value(mergedUpdatedAt),
      ),
    );
  }
  final tagsChanged = await _applyTags(db, delta.id, payload['tags']);
  return fieldsChanged || tagsChanged;
}

/// Tags are LWW per `(itemId, normalized)` and rows are never deleted: a
/// removal leaves a `present=false` tombstone.
Future<bool> _applyTags(AppDatabase db, String itemId, Object? raw) async {
  if (raw == null) return false;
  if (raw is! List) throw ChangeSetException('item tags must be a list');
  final incoming = <String, ({String name, String hlc, bool present})>{};
  for (final entry in raw) {
    if (entry is! Map) throw ChangeSetException('item tag must be an object');
    final normalized = entry['normalized'];
    final name = entry['name'];
    final hlc = entry['hlc'];
    final present = entry['present'] ?? true;
    if (normalized is! String ||
        name is! String ||
        hlc is! String ||
        present is! bool) {
      throw ChangeSetException('item tag fields are invalid');
    }
    incoming[normalized] = (name: name, hlc: hlc, present: present);
  }
  if (incoming.isEmpty) return false;

  final local = await (db.select(
    db.itemTags,
  )..where((t) => t.itemId.equals(itemId))).get();
  final byKey = {for (final tag in local) tag.tagNormalized: tag};
  var changed = false;
  for (final entry in incoming.entries) {
    final tag = entry.value;
    final existing = byKey[entry.key];
    if (existing == null) {
      await db
          .into(db.itemTags)
          .insert(
            ItemTagsCompanion.insert(
              itemId: itemId,
              tagNormalized: entry.key,
              tagName: tag.name,
              present: Value(tag.present),
              hlc: tag.hlc,
            ),
          );
      changed = true;
    } else if (tag.hlc.compareTo(existing.hlc) > 0) {
      await (db.update(db.itemTags)..where(
            (t) => t.itemId.equals(itemId) & t.tagNormalized.equals(entry.key),
          ))
          .write(
            ItemTagsCompanion(
              tagName: Value(tag.name),
              present: Value(tag.present),
              hlc: Value(tag.hlc),
            ),
          );
      changed = true;
    }
  }
  return changed;
}

/// Applies attachment metadata and its canonical blob reference. Bytes are
/// never fetched: `blob_meta` is the durable reference and `blobs` stays local.
Future<bool> _applyAttachment(
  AppDatabase db,
  ManifestEntity delta,
  Map<String, Object?> payload,
) async {
  final itemId = payload['itemId'] as String;
  final kind = payload['kind'] as String;
  final fileName = payload['fileName'] as String;
  final mimeType = payload['mimeType'] as String?;
  final sizeBytes = payload['sizeBytes'] as int;
  final blobId = payload['blobId'] as String;
  final width = payload['width'] as int?;
  final height = payload['height'] as int?;
  final durationMs = payload['durationMs'] as int?;
  final hlc = payload['hlc'] as String;
  final deleted = payload['deleted'] as bool? ?? false;
  final createdAt = payload['createdAt'] as int;

  final local = await _one(
    db.select(db.attachments)..where((t) => t.id.equals(delta.id)),
  );

  var writeBlobMeta = false;
  var changed = false;
  if (local == null) {
    writeBlobMeta = true;
    changed = true;
    await db
        .into(db.attachments)
        .insert(
          AttachmentsCompanion.insert(
            id: delta.id,
            itemId: itemId,
            kind: kind,
            fileName: fileName,
            mimeType: Value(mimeType),
            sizeBytes: sizeBytes,
            blobId: blobId,
            width: Value(width),
            height: Value(height),
            durationMs: Value(durationMs),
            hlc: hlc,
            deleted: Value(deleted),
            createdAt: createdAt,
          ),
        );
  } else if (local.deleted || deleted) {
    final mergedHlc = _maxHlc(local.hlc, hlc);
    if (!(local.deleted && local.hlc == mergedHlc)) {
      await (db.update(
        db.attachments,
      )..where((t) => t.id.equals(delta.id))).write(
        AttachmentsCompanion(deleted: const Value(true), hlc: Value(mergedHlc)),
      );
      changed = true;
    }
  } else if (hlc.compareTo(local.hlc) > 0) {
    writeBlobMeta = true;
    changed = true;
    await (db.update(
      db.attachments,
    )..where((t) => t.id.equals(delta.id))).write(
      AttachmentsCompanion(
        itemId: Value(itemId),
        kind: Value(kind),
        fileName: Value(fileName),
        mimeType: Value(mimeType),
        sizeBytes: Value(sizeBytes),
        blobId: Value(blobId),
        width: Value(width),
        height: Value(height),
        durationMs: Value(durationMs),
        hlc: Value(hlc),
        createdAt: Value(createdAt),
      ),
    );
  }

  if (writeBlobMeta) {
    changed =
        await _upsertBlobMeta(db, blobId: blobId, payload: payload) || changed;
  }
  return changed;
}

Future<bool> _upsertBlobMeta(
  AppDatabase db, {
  required String blobId,
  required Map<String, Object?> payload,
}) async {
  final sha256 = payload['blobSha256'] as String;
  final key = _decodeBlobKey(payload['blobKey'] as String);
  final originDeviceId = payload['originDeviceId'] as String?;
  final sizeBytes = payload['sizeBytes'] as int;

  final existing = await _one(
    db.select(db.blobMeta)..where((t) => t.id.equals(blobId)),
  );
  if (existing != null &&
      existing.sha256 == sha256 &&
      existing.sizeBytes == sizeBytes &&
      existing.originDeviceId == originDeviceId &&
      _sameBytes(existing.key, key)) {
    return false;
  }
  await db
      .into(db.blobMeta)
      .insertOnConflictUpdate(
        BlobMetaCompanion.insert(
          id: blobId,
          sha256: sha256,
          sizeBytes: sizeBytes,
          key: key,
          originDeviceId: Value(originDeviceId),
        ),
      );
  return true;
}

Uint8List _decodeBlobKey(String hex) {
  final bytes = _tryDecodeHex(hex);
  if (bytes == null) throw ChangeSetException('blobKey is not valid hex');
  return Uint8List.fromList(bytes);
}

bool _sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Mirrors the sender's local cascade: every child of a deleted chat becomes
/// a tombstone with the deletion HLC.
Future<({bool changed, List<String> itemIds})> _cascadeChatTombstone(
  AppDatabase db,
  ({String chatId, String hlc, int updatedAt}) cascade,
) async {
  final items = await (db.select(
    db.items,
  )..where((t) => t.chatId.equals(cascade.chatId))).get();
  final itemIds = [for (final item in items) item.id];
  var changed = false;
  for (final item in items) {
    final mergedHlc = _maxHlc(item.hlc, cascade.hlc);
    final mergedUpdatedAt = item.updatedAt > cascade.updatedAt
        ? item.updatedAt
        : cascade.updatedAt;
    if (item.deleted &&
        item.hlc == mergedHlc &&
        item.updatedAt == mergedUpdatedAt) {
      continue;
    }
    await (db.update(db.items)..where((t) => t.id.equals(item.id))).write(
      ItemsCompanion(
        deleted: const Value(true),
        hlc: Value(mergedHlc),
        updatedAt: Value(mergedUpdatedAt),
      ),
    );
    changed = true;
  }

  if (itemIds.isNotEmpty) {
    final attachments = await (db.select(
      db.attachments,
    )..where((t) => t.itemId.isIn(itemIds))).get();
    for (final attachment in attachments) {
      final mergedHlc = _maxHlc(attachment.hlc, cascade.hlc);
      if (attachment.deleted && attachment.hlc == mergedHlc) continue;
      await (db.update(
        db.attachments,
      )..where((t) => t.id.equals(attachment.id))).write(
        AttachmentsCompanion(deleted: const Value(true), hlc: Value(mergedHlc)),
      );
      changed = true;
    }
  }
  return (changed: changed, itemIds: itemIds);
}

/// Rebuilds the item's denormalized search text from live tags and
/// attachments. A tombstoned or missing item loses its FTS row.
Future<void> _rebuildItemFts(AppDatabase db, String itemId) async {
  final item = await _one(
    db.select(db.items)..where((t) => t.id.equals(itemId)),
  );
  if (item == null || item.deleted) {
    await db.customStatement('DELETE FROM items_fts WHERE item_id = ?', [
      itemId,
    ]);
    return;
  }

  final tags = await (db.select(
    db.itemTags,
  )..where((t) => t.itemId.equals(itemId) & t.present.equals(true))).get();
  final attachments = await (db.select(
    db.attachments,
  )..where((t) => t.itemId.equals(itemId) & t.deleted.equals(false))).get();
  final searchText = buildSearchText(
    text: item.itemText,
    url: item.url,
    title: item.title,
    description: item.description,
    domain: item.domain,
    tags: [for (final tag in tags) tag.tagName],
    fileNames: [for (final attachment in attachments) attachment.fileName],
  );

  if (item.searchText != searchText) {
    await (db.update(db.items)..where((t) => t.id.equals(itemId))).write(
      ItemsCompanion(searchText: Value(searchText)),
    );
  }
  final existing = await db
      .customSelect(
        'SELECT search_text FROM items_fts WHERE item_id = ?',
        variables: [Variable.withString(itemId)],
      )
      .getSingleOrNull();
  if (existing != null && existing.read<String>('search_text') == searchText) {
    return;
  }
  await db.customStatement('DELETE FROM items_fts WHERE item_id = ?', [itemId]);
  await db.customStatement(
    'INSERT INTO items_fts(item_id, search_text) VALUES (?, ?)',
    [itemId, searchText],
  );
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
