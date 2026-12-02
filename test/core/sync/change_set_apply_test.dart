import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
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
}
