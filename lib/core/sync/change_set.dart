import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../ids/ids.dart';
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
