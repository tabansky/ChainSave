import 'dart:convert';

import '../db/app_database.dart';
import 'hashing.dart';

/// One versioned sync entity. Tags travel inside their item (spec §6.2);
/// attachments are separate entities with their own HLC.
class SyncEntity {
  const SyncEntity({
    required this.type,
    required this.id,
    required this.hlc,
    required this.deleted,
    required this.payload,
  });

  final String type;
  final String id;
  final String hlc;
  final bool deleted;
  final Map<String, Object?> payload;

  String versionHash(List<int> spaceHashKey) => entityVersionHash(
    spaceHashKey: spaceHashKey,
    type: type,
    payload: payload,
  );
}

SyncEntity chatSyncEntity(ChatRow row) => SyncEntity(
  type: 'chat',
  id: row.id,
  hlc: row.hlc,
  deleted: row.deleted,
  payload: {
    'createdAt': row.createdAt,
    'deleted': row.deleted,
    'fieldHlc': _fieldHlc(row.fieldHlc),
    'hlc': row.hlc,
    'id': row.id,
    'isSaved': row.isSaved,
    'name': row.name,
    'updatedAt': row.updatedAt,
  },
);

SyncEntity itemSyncEntity(ItemRow row, {List<ItemTagRow> tags = const []}) {
  final sortedTags = [...tags]
    ..sort((a, b) => a.tagNormalized.compareTo(b.tagNormalized));
  return SyncEntity(
    type: 'item',
    id: row.id,
    hlc: row.hlc,
    deleted: row.deleted,
    payload: {
      'chatId': row.chatId,
      'createdAt': row.createdAt,
      'deleted': row.deleted,
      'description': row.description,
      'domain': row.domain,
      'fieldHlc': _fieldHlc(row.fieldHlc),
      'hlc': row.hlc,
      'id': row.id,
      'tags': [
        for (final tag in sortedTags)
          {
            'hlc': tag.hlc,
            'name': tag.tagName,
            'normalized': tag.tagNormalized,
            'present': tag.present,
          },
      ],
      'text': row.itemText,
      'title': row.title,
      'updatedAt': row.updatedAt,
      'url': row.url,
    },
  );
}

SyncEntity attachmentSyncEntity(
  AttachmentRow row, {
  required BlobMetaRow blob,
}) => SyncEntity(
  type: 'attachment',
  id: row.id,
  hlc: row.hlc,
  deleted: row.deleted,
  payload: {
    'blobId': row.blobId,
    'blobKey': _hex(blob.key),
    'blobSha256': blob.sha256,
    'originDeviceId': blob.originDeviceId,
    'createdAt': row.createdAt,
    'deleted': row.deleted,
    'durationMs': row.durationMs,
    'fileName': row.fileName,
    'height': row.height,
    'hlc': row.hlc,
    'id': row.id,
    'itemId': row.itemId,
    'kind': row.kind,
    'mimeType': row.mimeType,
    'sizeBytes': row.sizeBytes,
    'width': row.width,
  },
);

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Map<String, Object?> _fieldHlc(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map) {
    throw FormatException('field_hlc must be a JSON object', raw);
  }
  final result = <String, Object?>{};
  for (final entry in decoded.entries) {
    if (entry.key is! String || entry.value is! String) {
      throw FormatException('field_hlc must map strings to HLC strings', raw);
    }
    result[entry.key as String] = entry.value as String;
  }
  return result;
}
