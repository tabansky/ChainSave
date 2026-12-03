import '../db/app_database.dart';
import 'entity_payload.dart';
import 'hashing.dart';

const syncSchemaVersion = 1;

class ManifestEntity {
  const ManifestEntity({
    required this.type,
    required this.id,
    required this.hlc,
    required this.deleted,
    required this.versionHash,
  });

  final String type;
  final String id;
  final String hlc;
  final bool deleted;
  final String versionHash;

  Map<String, Object?> toJson() => {
    'deleted': deleted,
    'hlc': hlc,
    'id': id,
    'type': type,
    'versionHash': versionHash,
  };
}

class ManifestBlob {
  const ManifestBlob({
    required this.id,
    required this.hash,
    required this.size,
  });

  final String id;
  final String hash;
  final int size;

  Map<String, Object?> toJson() => {'hash': hash, 'id': id, 'size': size};
}

/// Canonical current state (spec §9.1). `epoch` and `spaceId` are transport
/// metadata and are excluded from the state hash.
class SyncManifest {
  const SyncManifest({
    required this.spaceId,
    required this.epoch,
    required this.schemaVersion,
    required this.entities,
    required this.blobs,
  });

  final String spaceId;
  final int epoch;
  final int schemaVersion;
  final List<ManifestEntity> entities;
  final List<ManifestBlob> blobs;

  Map<String, Object?> get state => {
    'blobs': [for (final blob in blobs) blob.toJson()],
    'entities': [for (final entity in entities) entity.toJson()],
    'schemaVersion': schemaVersion,
  };

  String stateHash(List<int> spaceHashKey) =>
      manifestStateHash(spaceHashKey: spaceHashKey, state: state);
}

Future<SyncManifest> buildSyncManifest(
  AppDatabase db, {
  required String spaceId,
  required List<int> spaceHashKey,
  int epoch = 0,
  int schemaVersion = syncSchemaVersion,
}) => db.transaction(
  () => buildSyncManifestInTransaction(
    db,
    spaceId: spaceId,
    spaceHashKey: spaceHashKey,
    epoch: epoch,
    schemaVersion: schemaVersion,
  ),
);

/// Same as [buildSyncManifest] but assumes the caller already holds a
/// transaction, so apply can rebuild the manifest without nesting.
Future<SyncManifest> buildSyncManifestInTransaction(
  AppDatabase db, {
  required String spaceId,
  required List<int> spaceHashKey,
  int epoch = 0,
  int schemaVersion = syncSchemaVersion,
}) async => (await buildSyncStateInTransaction(
  db,
  spaceId: spaceId,
  spaceHashKey: spaceHashKey,
  epoch: epoch,
  schemaVersion: schemaVersion,
)).manifest;

/// Builds the manifest plus the full entity payloads it hashes. Snapshot
/// export needs both from one consistent view of the database.
Future<({SyncManifest manifest, List<SyncEntity> entities})>
buildSyncStateInTransaction(
  AppDatabase db, {
  required String spaceId,
  required List<int> spaceHashKey,
  int epoch = 0,
  int schemaVersion = syncSchemaVersion,
}) async {
  final chats = await db.select(db.chats).get();
  final items = await db.select(db.items).get();
  final attachments = await db.select(db.attachments).get();
  final tags = await db.select(db.itemTags).get();
  final blobMeta = await db.select(db.blobMeta).get();

  final tagsByItem = <String, List<ItemTagRow>>{};
  for (final tag in tags) {
    (tagsByItem[tag.itemId] ??= []).add(tag);
  }
  final blobsById = {for (final row in blobMeta) row.id: row};

  final entities =
      <SyncEntity>[
        for (final row in chats) chatSyncEntity(row),
        for (final row in items)
          itemSyncEntity(row, tags: tagsByItem[row.id] ?? const []),
        for (final row in attachments)
          attachmentSyncEntity(
            row,
            blob:
                blobsById[row.blobId] ??
                (throw StateError(
                  'Attachment ${row.id} has no blob metadata for ${row.blobId}',
                )),
          ),
      ]..sort((a, b) {
        final byType = a.type.compareTo(b.type);
        return byType != 0 ? byType : a.id.compareTo(b.id);
      });

  // Canonical blob refs come from blob metadata, not the local download
  // cache: a device that has not fetched the bytes must produce the same
  // state hash. A deleted attachment no longer contributes its blob.
  final liveBlobIds = {
    for (final row in attachments)
      if (!row.deleted) row.blobId,
  };
  final manifestBlobs = [
    for (final row in blobMeta)
      if (liveBlobIds.contains(row.id))
        ManifestBlob(id: row.id, hash: row.sha256, size: row.sizeBytes),
  ]..sort((a, b) => a.id.compareTo(b.id));

  return (
    manifest: SyncManifest(
      spaceId: spaceId,
      epoch: epoch,
      schemaVersion: schemaVersion,
      entities: [for (final entity in entities) _entry(entity, spaceHashKey)],
      blobs: manifestBlobs,
    ),
    entities: entities,
  );
}

ManifestEntity _entry(SyncEntity entity, List<int> key) => ManifestEntity(
  type: entity.type,
  id: entity.id,
  hlc: entity.hlc,
  deleted: entity.deleted,
  versionHash: entity.versionHash(key),
);
