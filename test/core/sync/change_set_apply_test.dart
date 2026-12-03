import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/ids/ids.dart';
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
  final hlc5 = Hlc(5, 0, 'device-a').text;
  final hlc10 = Hlc(10, 0, 'device-a').text;
  final hlc11 = Hlc(11, 0, 'device-a').text;

  late SyncCrypto crypto;

  setUpAll(() async {
    // Two file databases per test produce an expected Drift warning.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    crypto = SyncCrypto(await SodiumInit.init());
  });

  String hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  /// A database with the same space, an empty entity baseline and the sender
  /// enrolled, so change sets from [identity] can be applied to it.
  Future<AppDatabase> bareDatabase() async {
    final db = await createTestDatabase();
    await db.delete(db.chats).go();
    await (db.update(db.spaceConfigs)..where((t) => t.id.equals(1))).write(
      SpaceConfigsCompanion(spaceId: const Value('space-1')),
    );
    await db
        .into(db.devicesCache)
        .insertOnConflictUpdate(
          DevicesCacheCompanion.insert(
            deviceId: identity.deviceId,
            signPub: Value(hex(crypto.signPublicKey(identity.deviceSignSeed))),
          ),
        );
    return db;
  }

  Future<ApplyResult> apply(AppDatabase db, ChangeSet changeSet) =>
      applyChangeSet(db, changeSet, identity: identity, crypto: crypto);

  Future<void> markDirty(AppDatabase db, String type, String id) => db
      .into(db.syncDirty)
      .insertOnConflictUpdate(
        SyncDirtyCompanion.insert(entityType: type, entityId: id),
      );

  Future<ChangeSet> build(AppDatabase db, {required String baseStateHash}) =>
      buildChangeSet(
        db,
        identity: identity,
        crypto: crypto,
        baseStateHash: baseStateHash,
      );

  late AppDatabase senderDb;
  late AppDatabase receiverDb;
  late ChatRepository senderChats;
  late ItemRepository senderItems;

  setUp(() async {
    senderDb = await bareDatabase();
    receiverDb = await bareDatabase();
    final clock = HlcClock(deviceId: identity.deviceId);
    senderChats = ChatRepository(senderDb, clock);
    senderItems = ItemRepository(senderDb, clock);
  });

  /// One chat and one item at a fixed HLC baseline that both sides share.
  Future<ChangeSet> applyBase() async {
    await senderDb
        .into(senderDb.chats)
        .insert(
          ChatsCompanion.insert(
            id: 'chat-1',
            name: 'Dev',
            nameNormalized: 'dev',
            hlc: hlc5,
            fieldHlc: Value(jsonEncode({'name': hlc5})),
            createdAt: 5,
            updatedAt: 5,
          ),
        );
    await senderDb
        .into(senderDb.items)
        .insert(
          ItemsCompanion.insert(
            id: 'item-1',
            chatId: 'chat-1',
            itemText: const Value('base text'),
            url: const Value('https://base.example'),
            hlc: hlc5,
            fieldHlc: Value(jsonEncode({'text': hlc5, 'url': hlc5})),
            createdAt: 5,
            updatedAt: 5,
          ),
        );
    await markDirty(senderDb, 'chat', 'chat-1');
    await markDirty(senderDb, 'item', 'item-1');
    final base = await build(senderDb, baseStateHash: emptyStateHash);
    final result = await apply(receiverDb, base);
    expect(result.mergedStateHash, base.newStateHash);
    return base;
  }

  test('applies a chat and item and reaches the sender state hash', () async {
    final chat = await senderChats.create('Dev');
    await senderItems.add(chatId: chat.id, text: 'Привет 👋');

    final set = await build(senderDb, baseStateHash: emptyStateHash);
    final result = await apply(receiverDb, set);

    expect(result.mergedStateHash, set.newStateHash);
    expect(result.changed, isTrue);
    final item = await receiverDb.select(receiverDb.items).getSingle();
    expect(item.itemText, 'Привет 👋');
    final chatRow = await receiverDb.select(receiverDb.chats).getSingle();
    expect(chatRow.name, 'Dev');
    expect(chatRow.nameNormalized, 'dev');
  });

  test('per-field LWW keeps the newer edit', () async {
    final base = await applyBase();

    await (senderDb.update(
      senderDb.items,
    )..where((t) => t.id.equals('item-1'))).write(
      ItemsCompanion(
        itemText: const Value('sender text'),
        hlc: Value(hlc10),
        fieldHlc: Value(jsonEncode({'text': hlc10, 'url': hlc5})),
        updatedAt: const Value(10),
      ),
    );
    await markDirty(senderDb, 'item', 'item-1');

    await (receiverDb.update(
      receiverDb.items,
    )..where((t) => t.id.equals('item-1'))).write(
      ItemsCompanion(
        url: const Value('https://receiver.example'),
        hlc: Value(hlc11),
        fieldHlc: Value(jsonEncode({'text': hlc5, 'url': hlc11})),
        updatedAt: const Value(11),
      ),
    );

    final set = await build(senderDb, baseStateHash: base.newStateHash);
    final result = await apply(receiverDb, set);

    expect(result.mergedStateHash, isNot(set.newStateHash));
    final row = await (receiverDb.select(
      receiverDb.items,
    )..where((t) => t.id.equals('item-1'))).getSingle();
    expect(row.itemText, 'sender text');
    expect(row.url, 'https://receiver.example');
    final fields = jsonDecode(row.fieldHlc) as Map<String, Object?>;
    expect(fields['text'], hlc10);
    expect(fields['url'], hlc11);
  });

  test('delete wins over a concurrent edit', () async {
    final base = await applyBase();

    await (senderDb.update(
      senderDb.items,
    )..where((t) => t.id.equals('item-1'))).write(
      ItemsCompanion(
        deleted: const Value(true),
        hlc: Value(hlc10),
        updatedAt: const Value(10),
      ),
    );
    await markDirty(senderDb, 'item', 'item-1');

    await (receiverDb.update(
      receiverDb.items,
    )..where((t) => t.id.equals('item-1'))).write(
      ItemsCompanion(
        itemText: const Value('receiver edit'),
        hlc: Value(hlc11),
        fieldHlc: Value(jsonEncode({'text': hlc11, 'url': hlc5})),
        updatedAt: const Value(11),
      ),
    );

    final set = await build(senderDb, baseStateHash: base.newStateHash);
    await apply(receiverDb, set);

    final row = await (receiverDb.select(
      receiverDb.items,
    )..where((t) => t.id.equals('item-1'))).getSingle();
    expect(row.deleted, isTrue);
    expect(row.hlc, hlc11);
  });

  test('an incoming live edit does not resurrect a local tombstone', () async {
    final base = await applyBase();

    await (receiverDb.update(
      receiverDb.items,
    )..where((t) => t.id.equals('item-1'))).write(
      ItemsCompanion(
        deleted: const Value(true),
        hlc: Value(hlc10),
        updatedAt: const Value(10),
      ),
    );

    await (senderDb.update(
      senderDb.items,
    )..where((t) => t.id.equals('item-1'))).write(
      ItemsCompanion(
        itemText: const Value('live edit'),
        hlc: Value(hlc11),
        fieldHlc: Value(jsonEncode({'text': hlc11, 'url': hlc5})),
        updatedAt: const Value(11),
      ),
    );
    await markDirty(senderDb, 'item', 'item-1');

    final set = await build(senderDb, baseStateHash: base.newStateHash);
    await apply(receiverDb, set);

    final row = await (receiverDb.select(
      receiverDb.items,
    )..where((t) => t.id.equals('item-1'))).getSingle();
    expect(row.deleted, isTrue);
    expect(row.itemText, 'live edit');
    expect(row.hlc, hlc11);
  });

  test('delete-vs-edit converges fields, field HLCs and tags both ways', () async {
    final base = await applyBase();

    // A tombstones at HLC 10 without touching fields or tags.
    await (senderDb.update(
      senderDb.items,
    )..where((t) => t.id.equals('item-1'))).write(
      ItemsCompanion(
        deleted: const Value(true),
        hlc: Value(hlc10),
        updatedAt: const Value(10),
      ),
    );
    await markDirty(senderDb, 'item', 'item-1');
    final aSet = await build(senderDb, baseStateHash: base.newStateHash);

    // B edits text and adds a tag at HLC 11.
    await (receiverDb.update(
      receiverDb.items,
    )..where((t) => t.id.equals('item-1'))).write(
      ItemsCompanion(
        itemText: const Value('B edit'),
        hlc: Value(hlc11),
        fieldHlc: Value(jsonEncode({'text': hlc11, 'url': hlc5})),
        updatedAt: const Value(11),
      ),
    );
    await receiverDb
        .into(receiverDb.itemTags)
        .insert(
          ItemTagsCompanion.insert(
            itemId: 'item-1',
            tagNormalized: 'beta',
            tagName: 'beta',
            hlc: hlc11,
          ),
        );
    await markDirty(receiverDb, 'item', 'item-1');
    final bSet = await build(receiverDb, baseStateHash: base.newStateHash);

    final toB = await apply(receiverDb, aSet);
    final toA = await apply(senderDb, bSet);

    expect(toB.mergedStateHash, toA.mergedStateHash);
    final aItem = await (senderDb.select(
      senderDb.items,
    )..where((t) => t.id.equals('item-1'))).getSingle();
    final bItem = await (receiverDb.select(
      receiverDb.items,
    )..where((t) => t.id.equals('item-1'))).getSingle();
    expect(aItem.deleted, isTrue);
    expect(bItem.deleted, isTrue);
    expect(aItem.itemText, 'B edit');
    expect(bItem.itemText, 'B edit');
    expect(aItem.hlc, hlc11);
    expect(bItem.hlc, hlc11);
    expect(aItem.fieldHlc, bItem.fieldHlc);
    final aTag = await senderDb.select(senderDb.itemTags).getSingle();
    final bTag = await receiverDb.select(receiverDb.itemTags).getSingle();
    expect(aTag.tagNormalized, 'beta');
    expect(aTag.present, isTrue);
    expect(bTag.tagNormalized, 'beta');
    expect(bTag.present, isTrue);

    // A repeat tombstone apply is still a no-op after the field/tag merge.
    final again = await apply(receiverDb, aSet);
    expect(again.changed, isFalse);
    expect(again.mergedStateHash, toB.mergedStateHash);
  });

  test('chat rename-vs-rename keeps the newer name and normalized form', () async {
    final base = await applyBase();

    await (senderDb.update(
      senderDb.chats,
    )..where((t) => t.id.equals('chat-1'))).write(
      ChatsCompanion(
        name: const Value('Sender Name'),
        nameNormalized: const Value('sender name'),
        hlc: Value(hlc10),
        fieldHlc: Value(jsonEncode({'name': hlc10})),
        updatedAt: const Value(10),
      ),
    );
    await markDirty(senderDb, 'chat', 'chat-1');

    await (receiverDb.update(
      receiverDb.chats,
    )..where((t) => t.id.equals('chat-1'))).write(
      ChatsCompanion(
        name: const Value('Receiver Name'),
        nameNormalized: const Value('receiver name'),
        hlc: Value(hlc11),
        fieldHlc: Value(jsonEncode({'name': hlc11})),
        updatedAt: const Value(11),
      ),
    );

    final set = await build(senderDb, baseStateHash: base.newStateHash);
    await apply(receiverDb, set);

    final row = await (receiverDb.select(
      receiverDb.chats,
    )..where((t) => t.id.equals('chat-1'))).getSingle();
    expect(row.name, 'Receiver Name');
    expect(row.nameNormalized, 'receiver name');
    expect(row.hlc, hlc11);
  });

  test('a diverged receiver merges and does not throw', () async {
    final senderChat = await senderChats.create('Sender chat');
    final receiverChats = ChatRepository(
      receiverDb,
      HlcClock(deviceId: identity.deviceId),
    );
    await receiverChats.create('Receiver chat');

    final set = await build(senderDb, baseStateHash: emptyStateHash);
    final result = await apply(receiverDb, set);

    expect(result.mergedStateHash, isNot(set.newStateHash));
    final chats = await receiverDb.select(receiverDb.chats).get();
    expect(chats.map((c) => c.id), contains(senderChat.id));
    expect(chats, hasLength(2));
  });

  test('same-base mismatch rolls back', () async {
    final chat = await senderChats.create('Dev');
    await senderItems.add(chatId: chat.id, text: 'Привет 👋');
    final set = await build(senderDb, baseStateHash: emptyStateHash);

    ChangeSet withNewHash(List<int> signature) => ChangeSet(
      baseStateHash: set.baseStateHash,
      blobs: set.blobs,
      changeId: set.changeId,
      createdAt: set.createdAt,
      entities: set.entities,
      epoch: set.epoch,
      manifestDelta: set.manifestDelta,
      newStateHash: '0'.padRight(64, '0'),
      schemaVersion: set.schemaVersion,
      senderDeviceId: set.senderDeviceId,
      spaceId: set.spaceId,
      signature: signature,
      deltaEntities: set.deltaEntities,
    );
    final signature = crypto.sign(
      seed: identity.deviceSignSeed,
      message: utf8.encode(canonicalJson(withNewHash(const []).toPayload())),
    );

    await expectLater(
      apply(receiverDb, withNewHash(signature)),
      throwsA(isA<StateHashMismatch>()),
    );
    expect(await receiverDb.select(receiverDb.items).get(), isEmpty);
    expect(await receiverDb.select(receiverDb.chats).get(), isEmpty);
  });

  test('tag remove-vs-add merges by HLC and keeps tombstones', () async {
    final base = await applyBase();
    Future<void> addAlpha(AppDatabase db) => db
        .into(db.itemTags)
        .insert(
          ItemTagsCompanion.insert(
            itemId: 'item-1',
            tagNormalized: 'alpha',
            tagName: 'alpha',
            hlc: hlc5,
          ),
        );

    await addAlpha(senderDb);
    await addAlpha(receiverDb);

    // The receiver renames at 11, after the sender's removal at 10.
    await (receiverDb.update(
      receiverDb.itemTags,
    )..where((t) => t.itemId.equals('item-1'))).write(
      ItemTagsCompanion(tagName: const Value('Alpha'), hlc: Value(hlc11)),
    );
    await (senderDb.update(
      senderDb.itemTags,
    )..where((t) => t.itemId.equals('item-1'))).write(
      ItemTagsCompanion(present: const Value(false), hlc: Value(hlc10)),
    );
    await markDirty(senderDb, 'item', 'item-1');

    final set = await build(senderDb, baseStateHash: base.newStateHash);
    final result = await apply(receiverDb, set);

    expect(result.mergedStateHash, isNot(set.newStateHash));
    final kept = await receiverDb.select(receiverDb.itemTags).getSingle();
    expect(kept.present, isTrue);
    expect(kept.tagName, 'Alpha');
    expect(kept.hlc, hlc11);

    // A receiver that only sees the removal keeps the row as a tombstone.
    final plain = await bareDatabase();
    await apply(plain, base);
    await addAlpha(plain);
    final plainResult = await apply(plain, set);

    expect(plainResult.mergedStateHash, set.newStateHash);
    final tombstone = await plain.select(plain.itemTags).getSingle();
    expect(tombstone.present, isFalse);
    expect(tombstone.tagName, 'alpha');
  });

  test('attachment metadata applies without downloading bytes', () async {
    final chat = await senderChats.create('Files');
    final blob = StoredBlob(
      id: 'blob-1',
      fileName: 'holiday-photo.png',
      path: 'holiday-photo.png',
      sizeBytes: 3,
      sha256: 'ab' * 32,
      key: Uint8List.fromList(List.filled(32, 7)),
    );
    final item = await senderItems.add(chatId: chat.id, attachments: [blob]);

    final set = await build(senderDb, baseStateHash: emptyStateHash);
    final result = await apply(receiverDb, set);

    expect(result.mergedStateHash, set.newStateHash);
    final meta = await receiverDb.select(receiverDb.blobMeta).getSingle();
    expect(meta.id, 'blob-1');
    expect(meta.sha256, 'ab' * 32);
    expect(meta.key, List.filled(32, 7));
    expect(meta.originDeviceId, identity.deviceId);
    expect(await receiverDb.select(receiverDb.blobs).get(), isEmpty);
    final attachment = await receiverDb
        .select(receiverDb.attachments)
        .getSingle();
    expect(attachment.itemId, item.id);
    expect(attachment.deleted, isFalse);
    final fts = await receiverDb
        .customSelect(
          'SELECT search_text FROM items_fts WHERE item_id = ?',
          variables: [Variable.withString(item.id)],
        )
        .getSingle();
    expect(fts.read<String>('search_text'), contains('holiday-photo.png'));
  });

  test('chat tombstone cascades to items and attachments', () async {
    final chat = await senderChats.create('Dev');
    final item = await senderItems.add(
      chatId: chat.id,
      text: 'x',
      attachments: [
        StoredBlob(
          id: 'blob-1',
          fileName: 'a.bin',
          path: 'a.bin',
          sizeBytes: 1,
          sha256: 'ab' * 32,
          key: Uint8List.fromList(List.filled(32, 7)),
        ),
      ],
    );
    final base = await build(senderDb, baseStateHash: emptyStateHash);
    expect((await apply(receiverDb, base)).mergedStateHash, base.newStateHash);

    await senderChats.delete(chat.id);
    // Send only the chat entity: the receiver must mirror the sender cascade.
    await (senderDb.delete(senderDb.syncDirty)..where(
          (t) =>
              t.entityType.equals('item') | t.entityType.equals('attachment'),
        ))
        .go();
    final set = await build(senderDb, baseStateHash: base.newStateHash);
    expect(set.deltaEntities.map((e) => e.type), ['chat']);

    final result = await apply(receiverDb, set);

    expect(result.mergedStateHash, set.newStateHash);
    final itemRow = await (receiverDb.select(
      receiverDb.items,
    )..where((t) => t.id.equals(item.id))).getSingle();
    expect(itemRow.deleted, isTrue);
    final attachment = await receiverDb
        .select(receiverDb.attachments)
        .getSingle();
    expect(attachment.deleted, isTrue);
    final fts = await receiverDb
        .customSelect(
          'SELECT item_id FROM items_fts WHERE item_id = ?',
          variables: [Variable.withString(item.id)],
        )
        .get();
    expect(fts, isEmpty);
  });

  test('applying the same change set twice is a no-op', () async {
    final chat = await senderChats.create('Dev');
    await senderItems.add(
      chatId: chat.id,
      text: 'Привет 👋',
      tags: ['flutter'],
      attachments: [
        StoredBlob(
          id: 'blob-1',
          fileName: 'a.bin',
          path: 'a.bin',
          sizeBytes: 1,
          sha256: 'ab' * 32,
          key: Uint8List.fromList(List.filled(32, 7)),
        ),
      ],
    );
    final set = await build(senderDb, baseStateHash: emptyStateHash);

    final first = await apply(receiverDb, set);
    final second = await apply(receiverDb, set);

    expect(first.changed, isTrue);
    expect(await receiverDb.select(receiverDb.syncDirty).get(), isEmpty);
    expect(second.changed, isFalse);
    expect(second.mergedStateHash, first.mergedStateHash);
  });

  test('cyrillic and emoji text is searchable after apply', () async {
    final chat = await senderChats.create('Dev');
    await senderItems.add(chatId: chat.id, text: 'Привет 👋');
    final set = await build(senderDb, baseStateHash: emptyStateHash);
    await apply(receiverDb, set);

    final items = ItemRepository(
      receiverDb,
      HlcClock(deviceId: identity.deviceId),
    );
    final found = await items.search(chat.id, 'привет');
    expect(found.single.text, 'Привет 👋');
  });

  test('apply advances the shared clock past a remote HLC', () async {
    final receiverClock = HlcClock(deviceId: identity.deviceId);
    await senderDb
        .into(senderDb.chats)
        .insert(
          ChatsCompanion.insert(
            id: 'future-chat',
            name: 'Future',
            nameNormalized: 'future',
            hlc: Hlc(
              DateTime.now()
                  .add(const Duration(minutes: 5))
                  .millisecondsSinceEpoch,
              0,
              identity.deviceId,
            ).text,
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    await markDirty(senderDb, 'chat', 'future-chat');
    final set = await build(senderDb, baseStateHash: emptyStateHash);
    await applyChangeSet(
      receiverDb,
      set,
      identity: identity,
      crypto: crypto,
      clock: receiverClock,
    );
    expect(
      receiverClock.next().text.compareTo(set.deltaEntities.single.hlc),
      greaterThan(0),
    );
  });

  test('seeded Saved chats converge through a backfilled change set', () async {
    // UUIDv5 needs a UUID namespace input; the value only has to be shared.
    const seedSpace = '00000000-0000-4000-8000-000000000001';
    final savedId = Ids().savedChatId(seedSpace);

    Future<AppDatabase> seededSpace() async {
      final db = await createTestDatabase();
      final saved = await (db.select(
        db.chats,
      )..where((t) => t.isSaved.equals(true))).getSingle();
      await (db.update(db.spaceConfigs)..where((t) => t.id.equals(1))).write(
        SpaceConfigsCompanion(spaceId: const Value('space-1')),
      );
      // Same deterministic row apart from `createdAt`, which the seed owns.
      await (db.update(
        db.chats,
      )..where((t) => t.id.equals(saved.id))).write(
        ChatsCompanion(
          id: Value(savedId),
          hlc: Value(hlc5),
          updatedAt: const Value(5),
        ),
      );
      await db
          .into(db.devicesCache)
          .insertOnConflictUpdate(
            DevicesCacheCompanion.insert(
              deviceId: identity.deviceId,
              signPub: Value(
                hex(crypto.signPublicKey(identity.deviceSignSeed)),
              ),
            ),
          );
      return db;
    }

    final sender = await seededSpace();
    final receiver = await seededSpace();
    expect(
      (await (sender.select(
        sender.chats,
      )..where((t) => t.id.equals(savedId))).getSingle()).createdAt,
      0,
    );
    expect(
      (await (receiver.select(
        receiver.chats,
      )..where((t) => t.id.equals(savedId))).getSingle()).createdAt,
      0,
    );

    await markDirty(sender, 'chat', savedId);
    final set = await buildChangeSet(
      sender,
      identity: identity,
      crypto: crypto,
      baseStateHash: emptyStateHash,
    );
    final result = await apply(receiver, set);

    expect(result.changed, isFalse);
    expect(result.mergedStateHash, set.newStateHash);
  });
}
