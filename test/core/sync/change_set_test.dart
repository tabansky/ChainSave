import 'dart:convert';
import 'dart:typed_data';

import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/storage/stored_blob.dart';
import 'package:favourites/core/sync/canonical_json.dart';
import 'package:favourites/core/sync/change_set.dart';
import 'package:favourites/core/sync/identity.dart';
import 'package:favourites/core/sync/manifest.dart';
import 'package:favourites/core/sync/sync_crypto.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';

void main() {
  final spaceHashKey = List.generate(32, (i) => i);
  final emptyStateHash = const SyncManifest(
    spaceId: 'space-1',
    epoch: 0,
    schemaVersion: 1,
    entities: [],
    blobs: [],
  ).stateHash(spaceHashKey);
  final identity = IdentityState(
    spaceId: 'space-1',
    epoch: 0,
    deviceId: 'device-a',
    deviceSignSeed: List.filled(32, 1),
    deviceWrapSecret: List.filled(32, 2),
    spaceHashKey: spaceHashKey,
    spaceKeys: {0: List.filled(32, 3)},
    ownerSignPub: List.filled(32, 4),
  );

  late AppDatabase db;
  late SyncCrypto crypto;
  late ChatRepository chats;
  late ItemRepository items;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  setUp(() async {
    db = await createTestDatabase();
    final clock = HlcClock(deviceId: identity.deviceId);
    chats = ChatRepository(db, clock);
    items = ItemRepository(db, clock);
  });

  Future<ChangeSet> build() => buildChangeSet(
    db,
    identity: identity,
    crypto: crypto,
    baseStateHash: emptyStateHash,
  );

  Future<List<String>> dirtyTypes() async {
    final rows = await db.select(db.syncDirty).get();
    return [for (final row in rows) '${row.entityType}:${row.entityId}'];
  }

  test('builds one encrypted signed change set per dirty entity', () async {
    final chat = await chats.create('Разработка');
    final item = await items.add(
      chatId: chat.id,
      text: 'Привет 👋',
      tags: ['flutter'],
    );
    final set = await buildChangeSet(
      db,
      identity: identity,
      crypto: crypto,
      baseStateHash: emptyStateHash,
    );
    expect(set.senderDeviceId, 'device-a');
    expect(set.deltaEntities.map((e) => e.type), ['chat', 'item']);
    expect(set.entities, hasLength(2));
    expect(set.signature, hasLength(64));
    expect(set.newStateHash, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(
      crypto.verify(
        publicKey: crypto.signPublicKey(identity.deviceSignSeed),
        message: utf8.encode(canonicalJson(set.toPayload())),
        signature: set.signature,
      ),
      isTrue,
    );
    expect(set.deltaEntities.any((e) => e.id == item.id), isTrue);
  });

  test('encrypts entities and lists dirty live blobs', () async {
    final chat = await chats.create('Dev');
    await items.add(
      chatId: chat.id,
      text: 'file',
      attachments: [
        StoredBlob(
          id: 'blob-z',
          fileName: 'z.bin',
          path: 'z.bin',
          sizeBytes: 3,
          sha256: 'ab' * 32,
          key: Uint8List.fromList(List.filled(32, 7)),
        ),
      ],
    );
    final set = await build();

    expect(set.blobs.map((b) => b.id), ['blob-z']);
    expect(set.blobs.single.size, 3);

    final entityKey = crypto.deriveSubkey(
      masterKey: identity.spaceKey(0),
      context: SyncCrypto.entityContext,
    );
    final attachmentIndex = set.deltaEntities.indexWhere(
      (e) => e.type == 'attachment',
    );
    final plaintext = crypto.open(
      key: entityKey,
      sealed: set.entities[attachmentIndex],
      domain: SyncCrypto.entityDomain('attachment'),
    );
    final decoded = jsonDecode(utf8.decode(plaintext)) as Map<String, Object?>;
    expect(decoded['type'], 'attachment');
    expect((decoded['payload'] as Map<String, Object?>)['blobId'], 'blob-z');

    final manifestKey = crypto.deriveSubkey(
      masterKey: identity.spaceKey(0),
      context: SyncCrypto.manifestContext,
    );
    final delta = jsonDecode(
      utf8.decode(
        crypto.open(
          key: manifestKey,
          sealed: set.manifestDelta,
          domain: SyncCrypto.manifestDomain,
        ),
      ),
    ) as Map<String, Object?>;
    expect(delta['entities'], hasLength(set.deltaEntities.length));
  });

  test('fromJson round-trips a built change set', () async {
    final chat = await chats.create('Dev');
    await items.add(chatId: chat.id, text: 'hello');
    final original = await build();
    final parsed = ChangeSet.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, Object?>,
    );
    expect(parsed.changeId, original.changeId);
    expect(parsed.newStateHash, original.newStateHash);
    expect(parsed.entities, original.entities);
    expect(parsed.manifestDelta, original.manifestDelta);
    expect(parsed.signature, original.signature);
    expect(parsed.deltaEntities, isEmpty);
  });

  test('fromJson rejects malformed base64 and signatures', () async {
    final original = await build();
    final json =
        jsonDecode(jsonEncode(original.toJson())) as Map<String, Object?>;
    json['entities'] = ['***'];
    expect(() => ChangeSet.fromJson(json), throwsA(isA<ChangeSetCorrupted>()));

    final badSig =
        jsonDecode(jsonEncode(original.toJson())) as Map<String, Object?>;
    badSig['signature'] = base64Encode([1, 2]);
    expect(
      () => ChangeSet.fromJson(badSig),
      throwsA(isA<ChangeSetCorrupted>()),
    );
  });

  test('fromJson parses blobs', () async {
    final chat = await chats.create('Dev');
    await items.add(
      chatId: chat.id,
      text: 'file',
      attachments: [
        StoredBlob(
          id: 'blob-z',
          fileName: 'z.bin',
          path: 'z.bin',
          sizeBytes: 3,
          sha256: 'ab' * 32,
          key: Uint8List.fromList(List.filled(32, 7)),
        ),
      ],
    );
    final original = await build();
    final parsed = ChangeSet.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, Object?>,
    );
    expect(parsed.blobs.single.id, original.blobs.single.id);
    expect(parsed.blobs.single.hash, original.blobs.single.hash);
    expect(parsed.blobs.single.size, original.blobs.single.size);
  });

  test('markSynced clears rows whose hlc did not change', () async {
    final chat = await chats.create('Dev');
    await items.add(chatId: chat.id, text: 'x');
    final set = await build();

    await markChangeSetSynced(db, set);

    expect(await dirtyTypes(), isEmpty);
  });

  test('markSynced keeps a newer edit dirty', () async {
    final chat = await chats.create('Dev');
    final set = await build();
    await chats.rename(chat.id, 'Dev 2');
    await markChangeSetSynced(db, set);
    expect(await dirtyTypes(), contains('chat:${chat.id}'));
  });

  test('missing blob metadata fails the build', () async {
    final chat = await chats.create('Dev');
    final item = await items.add(chatId: chat.id, text: 'x');
    await db
        .into(db.attachments)
        .insert(
          AttachmentsCompanion.insert(
            id: 'attachment-a',
            itemId: item.id,
            kind: 'file',
            fileName: 'a.bin',
            sizeBytes: 1,
            blobId: 'missing-blob',
            hlc: '0000000000001-000000-device-a',
            createdAt: 0,
          ),
        );
    await db
        .into(db.syncDirty)
        .insertOnConflictUpdate(
          SyncDirtyCompanion.insert(
            entityType: 'attachment',
            entityId: 'attachment-a',
          ),
        );

    await expectLater(build(), throwsA(isA<MissingBlobMeta>()));
  });
}
