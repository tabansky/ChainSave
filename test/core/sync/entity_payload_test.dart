import 'dart:typed_data';

import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/sync/entity_payload.dart';
import 'package:favourites/core/sync/hashing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final key = Uint8List.fromList(List.generate(32, (i) => i));

  ChatRow chat() => const ChatRow(
    id: 'chat-1',
    name: 'Development',
    nameNormalized: 'development',
    isSaved: false,
    hlc: '0000000000001-000000-device-a',
    fieldHlc: '{"name":"0000000000001-000000-device-a"}',
    deleted: false,
    createdAt: 1000,
    updatedAt: 2000,
  );

  ItemRow item() => const ItemRow(
    id: 'item-1',
    chatId: 'chat-1',
    itemText: 'Flutter',
    url: 'https://flutter.dev',
    title: 'Flutter',
    description: null,
    domain: 'flutter.dev',
    metadataJson: '{"favicon":"x"}',
    searchText: 'flutter https://flutter.dev',
    hlc: '0000000000002-000000-device-a',
    fieldHlc: '{"text":"0000000000002-000000-device-a"}',
    deleted: false,
    createdAt: 1000,
    updatedAt: 2000,
  );

  ItemTagRow tag(String normalized, {String? name, bool present = true}) =>
      ItemTagRow(
        itemId: 'item-1',
        tagNormalized: normalized,
        tagName: name ?? normalized,
        present: present,
        hlc: '0000000000003-000000-device-a',
      );

  AttachmentRow attachment() => const AttachmentRow(
    id: 'att-1',
    itemId: 'item-1',
    kind: 'image',
    fileName: 'photo.png',
    mimeType: 'image/png',
    sizeBytes: 3,
    blobId: 'blob-1',
    width: 10,
    height: 20,
    durationMs: null,
    hlc: '0000000000004-000000-device-a',
    deleted: false,
    createdAt: 1000,
  );

  BlobMetaRow blobMeta({String sha256 = 'ab', String? origin = 'device-a'}) =>
      BlobMetaRow(
        id: 'blob-1',
        sha256: sha256,
        sizeBytes: 3,
        key: Uint8List.fromList(List.filled(32, 7)),
        originDeviceId: origin,
      );

  test('chat payload omits the derived normalized name', () {
    final entity = chatSyncEntity(chat());
    expect(entity.type, 'chat');
    expect(entity.id, 'chat-1');
    expect(entity.payload['name'], 'Development');
    expect(entity.payload.containsKey('nameNormalized'), isFalse);
  });

  test('item payload carries tags sorted by normalized name', () {
    final entity = itemSyncEntity(item(), tags: [tag('zeta'), tag('alpha')]);
    final tags = entity.payload['tags'] as List;
    expect(tags.map((t) => (t as Map)['normalized']), ['alpha', 'zeta']);
    expect(entity.payload['text'], 'Flutter');
    expect(entity.payload.containsKey('searchText'), isFalse);
    expect(entity.payload.containsKey('metadataJson'), isFalse);
  });

  test('item version hash changes when a tag changes', () {
    final before = itemSyncEntity(
      item(),
      tags: [tag('alpha')],
    ).versionHash(key);
    final renamed = itemSyncEntity(
      item(),
      tags: [tag('alpha', name: 'Alpha')],
    ).versionHash(key);
    final removed = itemSyncEntity(
      item(),
      tags: [tag('alpha', present: false)],
    ).versionHash(key);
    expect(renamed, isNot(before));
    expect(removed, isNot(before));
  });

  test('payload order does not change the version hash', () {
    final entity = chatSyncEntity(chat());
    final reordered = Map<String, Object?>.fromEntries(
      entity.payload.entries.toList().reversed,
    );
    expect(
      entityVersionHash(spaceHashKey: key, type: 'chat', payload: reordered),
      entity.versionHash(key),
    );
  });

  test('attachment payload carries blob key, hash and origin', () {
    final entity = attachmentSyncEntity(attachment(), blob: blobMeta());
    expect(entity.type, 'attachment');
    expect(entity.id, 'att-1');
    expect(entity.payload['blobId'], 'blob-1');
    expect(entity.payload['mimeType'], 'image/png');
    expect(entity.payload['blobSha256'], 'ab');
    expect(entity.payload['blobKey'], List.filled(32, '07').join());
    expect(entity.payload['originDeviceId'], 'device-a');
  });

  test('blob metadata changes the attachment version hash', () {
    final before = attachmentSyncEntity(
      attachment(),
      blob: blobMeta(),
    ).versionHash(key);
    final changed = attachmentSyncEntity(
      attachment(),
      blob: blobMeta(sha256: 'cd'),
    ).versionHash(key);
    expect(changed, isNot(before));
  });

  test('malformed field_hlc JSON is rejected', () {
    expect(
      () => chatSyncEntity(
        const ChatRow(
          id: 'c',
          name: 'C',
          nameNormalized: 'c',
          isSaved: false,
          hlc: 'h',
          fieldHlc: 'not json',
          deleted: false,
          createdAt: 0,
          updatedAt: 0,
        ),
      ),
      throwsFormatException,
    );
  });
}
