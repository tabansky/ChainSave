import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../sync/canonical_json.dart';
import '../sync/change_set.dart';
import '../sync/identity.dart';
import '../sync/manifest.dart';

class SnapshotEntity {
  const SnapshotEntity({
    required this.type,
    required this.id,
    required this.payload,
  });

  final String type;
  final String id;
  final Map<String, Object?> payload;
}

class SnapshotArchive {
  const SnapshotArchive({
    required this.spaceId,
    required this.epoch,
    required this.schemaVersion,
    required this.seq,
    required this.manifest,
    required this.entities,
  });

  final String spaceId;
  final int epoch;
  final int schemaVersion;
  final int seq;
  final SyncManifest manifest;
  final List<SnapshotEntity> entities;
}

class SnapshotException implements Exception {
  SnapshotException(this.message);

  final String message;

  @override
  String toString() => 'SnapshotException: $message';
}

/// Bootstrap replacement of every synced local row with [archive].
///
/// The transaction commits before the keyring is written, so a failed keyring
/// write can be retried safely (the database replace is idempotent).
Future<void> applySnapshotArchive(
  AppDatabase db,
  SnapshotArchive archive, {
  required SyncIdentity identityRepository,
  required IdentityState identity,
  required DeviceCert ownCert,
  required String serverUrl,
  required List<DeviceCert> roster,
}) async {
  if (archive.spaceId != identity.spaceId) {
    throw SnapshotException('Snapshot belongs to another space');
  }
  if (archive.spaceId != ownCert.spaceId ||
      ownCert.deviceId != identity.deviceId) {
    throw SnapshotException('Certificate belongs to another space or device');
  }

  final chats = [
    for (final entity in archive.entities)
      if (entity.type == 'chat') entity,
  ];
  final items = [
    for (final entity in archive.entities)
      if (entity.type == 'item') entity,
  ];
  final attachments = [
    for (final entity in archive.entities)
      if (entity.type == 'attachment') entity,
  ];

  await db.transaction(() async {
    // Child tables first, so the foreign keys stay satisfied while deleting.
    await db.delete(db.itemTags).go();
    await db.delete(db.attachments).go();
    await db.delete(db.linkPreviews).go();
    await db.delete(db.items).go();
    await db.delete(db.chats).go();
    await db.delete(db.blobMeta).go();
    await db.delete(db.syncDirty).go();
    await db.delete(db.relayCursors).go();
    await db.delete(db.devicesCache).go();
    await db.delete(db.recoveryBundles).go();
    await db.delete(db.keyEnvelopes).go();
    await db.customStatement('DELETE FROM items_fts');

    for (final entity in chats) {
      final payload = entity.payload;
      final name = payload['name'] as String;
      await db
          .into(db.chats)
          .insert(
            ChatsCompanion.insert(
              id: entity.id,
              name: name,
              nameNormalized: name.toLowerCase(),
              isSaved: Value(payload['isSaved'] as bool? ?? false),
              hlc: payload['hlc'] as String,
              fieldHlc: Value(_fieldHlcJson(payload['fieldHlc'])),
              deleted: Value(payload['deleted'] as bool? ?? false),
              createdAt: payload['createdAt'] as int,
              updatedAt: payload['updatedAt'] as int,
            ),
          );
    }

    for (final entity in items) {
      final payload = entity.payload;
      await db
          .into(db.items)
          .insert(
            ItemsCompanion.insert(
              id: entity.id,
              chatId: payload['chatId'] as String,
              itemText: Value(payload['text'] as String?),
              url: Value(payload['url'] as String?),
              title: Value(payload['title'] as String?),
              description: Value(payload['description'] as String?),
              domain: Value(payload['domain'] as String?),
              hlc: payload['hlc'] as String,
              fieldHlc: Value(_fieldHlcJson(payload['fieldHlc'])),
              deleted: Value(payload['deleted'] as bool? ?? false),
              createdAt: payload['createdAt'] as int,
              updatedAt: payload['updatedAt'] as int,
            ),
          );
      final tags = payload['tags'];
      if (tags is! List) {
        throw SnapshotException('Item ${entity.id} tags are malformed');
      }
      for (final raw in tags) {
        if (raw is! Map) {
          throw SnapshotException('Item ${entity.id} tag is malformed');
        }
        await db
            .into(db.itemTags)
            .insert(
              ItemTagsCompanion.insert(
                itemId: entity.id,
                tagNormalized: raw['normalized'] as String,
                tagName: raw['name'] as String,
                present: Value(raw['present'] as bool? ?? true),
                hlc: raw['hlc'] as String,
              ),
            );
      }
    }

    for (final entity in attachments) {
      final payload = entity.payload;
      final blobId = payload['blobId'] as String;
      await db
          .into(db.blobMeta)
          .insertOnConflictUpdate(
            BlobMetaCompanion.insert(
              id: blobId,
              sha256: payload['blobSha256'] as String,
              sizeBytes: payload['sizeBytes'] as int,
              key: _decodeHex(payload['blobKey'] as String),
              originDeviceId: Value(payload['originDeviceId'] as String?),
            ),
          );
      await db
          .into(db.attachments)
          .insert(
            AttachmentsCompanion.insert(
              id: entity.id,
              itemId: payload['itemId'] as String,
              kind: payload['kind'] as String,
              fileName: payload['fileName'] as String,
              mimeType: Value(payload['mimeType'] as String?),
              sizeBytes: payload['sizeBytes'] as int,
              blobId: blobId,
              width: Value(payload['width'] as int?),
              height: Value(payload['height'] as int?),
              durationMs: Value(payload['durationMs'] as int?),
              hlc: payload['hlc'] as String,
              deleted: Value(payload['deleted'] as bool? ?? false),
              createdAt: payload['createdAt'] as int,
            ),
          );
    }

    final updated =
        await (db.update(
          db.spaceConfigs,
        )..where((table) => table.id.equals(1))).write(
          SpaceConfigsCompanion(
            spaceId: Value(archive.spaceId),
            ownerSignPub: Value(_hex(identity.ownerSignPub)),
            primaryRelayUrl: Value(serverUrl),
          ),
        );
    if (updated != 1) {
      throw SnapshotException('Space config row is missing');
    }

    for (final cert in [...roster, ownCert]) {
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

    await db
        .into(db.relayCursors)
        .insertOnConflictUpdate(
          RelayCursorsCompanion.insert(
            relayUrl: serverUrl,
            lastPulledSeq: Value(archive.seq),
            lastAckSeq: Value(archive.seq),
            stateHash: Value(archive.manifest.stateHash(identity.spaceHashKey)),
            epoch: Value(archive.epoch),
          ),
        );

    for (final entity in items) {
      if (entity.payload['deleted'] == true) continue;
      await rebuildItemFts(db, entity.id);
    }
  });

  await identityRepository.writeJoinedIdentity(
    spaceId: archive.spaceId,
    ownerSignPub: identity.ownerSignPub,
    deviceSignSeed: identity.deviceSignSeed,
    deviceWrapSecret: identity.deviceWrapSecret,
    spaceHashKey: identity.spaceHashKey,
    spaceKeys: identity.spaceKeys,
    cert: ownCert,
  );
}

String _fieldHlcJson(Object? raw) =>
    raw is String ? raw : jsonEncode(raw ?? const <String, Object?>{});

Uint8List _decodeHex(String hex) {
  if (hex.length.isOdd) {
    throw SnapshotException('Blob key is not valid hex');
  }
  final out = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < hex.length; i += 2) {
    final byte = int.tryParse(hex.substring(i, i + 2), radix: 16);
    if (byte == null) throw SnapshotException('Blob key is not valid hex');
    out[i ~/ 2] = byte;
  }
  return out;
}

String _hex(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
