import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:favourites/core/db/app_database.dart';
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
  final hlc5 = Hlc(5, 0, identity.deviceId).text;

  late SyncCrypto crypto;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    crypto = SyncCrypto(await SodiumInit.init());
  });

  String hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  Future<AppDatabase> bareDatabase({bool enrollSender = true}) async {
    final db = await createTestDatabase();
    await db.delete(db.chats).go();
    await (db.update(db.spaceConfigs)..where((t) => t.id.equals(1))).write(
      SpaceConfigsCompanion(spaceId: const Value('space-1')),
    );
    if (enrollSender) {
      await db
          .into(db.devicesCache)
          .insertOnConflictUpdate(
            DevicesCacheCompanion.insert(
              deviceId: identity.deviceId,
              signPub: Value(hex(crypto.signPublicKey(identity.deviceSignSeed))),
            ),
          );
    }
    return db;
  }

  Future<void> markDirty(AppDatabase db, String type, String id) => db
      .into(db.syncDirty)
      .insertOnConflictUpdate(
        SyncDirtyCompanion.insert(entityType: type, entityId: id),
      );

  Future<void> addChat(
    AppDatabase db, {
    String id = 'chat-1',
    required String hlc,
    bool dirty = true,
  }) async {
    await db
        .into(db.chats)
        .insert(
          ChatsCompanion.insert(
            id: id,
            name: 'Dev',
            nameNormalized: 'dev',
            hlc: hlc,
            fieldHlc: Value(jsonEncode({'name': hlc})),
            createdAt: 5,
            updatedAt: 5,
          ),
        );
    if (dirty) await markDirty(db, 'chat', id);
  }

  Future<void> addItem(
    AppDatabase db, {
    String id = 'item-1',
    required String hlc,
    String? tagHlc,
  }) async {
    await db
        .into(db.items)
        .insert(
          ItemsCompanion.insert(
            id: id,
            chatId: 'chat-1',
            itemText: const Value('text'),
            hlc: hlc,
            fieldHlc: Value(jsonEncode({'text': hlc})),
            createdAt: 5,
            updatedAt: 5,
          ),
        );
    if (tagHlc != null) {
      await db
          .into(db.itemTags)
          .insert(
            ItemTagsCompanion.insert(
              itemId: id,
              tagNormalized: 'alpha',
              tagName: 'alpha',
              hlc: tagHlc,
            ),
          );
    }
    await markDirty(db, 'item', id);
  }

  late AppDatabase senderDb;
  late AppDatabase db;

  setUp(() async {
    senderDb = await bareDatabase();
    db = await bareDatabase();
  });

  Future<ChangeSet> build() => buildChangeSet(
    senderDb,
    identity: identity,
    crypto: crypto,
    baseStateHash: emptyStateHash,
  );

  Future<ApplyResult> apply(
    AppDatabase target,
    ChangeSet changeSet, {
    DateTime? now,
  }) => applyChangeSet(
    target,
    changeSet,
    identity: identity,
    crypto: crypto,
    now: now,
  );

  /// Rebuilds [set] with changed envelope fields and no signature.
  ChangeSet rebuilt(
    ChangeSet set, {
    List<List<int>>? entities,
    List<int>? manifestDelta,
    String? spaceId,
    int? schemaVersion,
    String? newStateHash,
    List<int>? signature,
    List<ManifestEntity>? deltaEntities,
  }) => ChangeSet(
    baseStateHash: set.baseStateHash,
    blobs: set.blobs,
    changeId: set.changeId,
    createdAt: set.createdAt,
    entities: entities ?? set.entities,
    epoch: set.epoch,
    manifestDelta: manifestDelta ?? set.manifestDelta,
    newStateHash: newStateHash ?? set.newStateHash,
    schemaVersion: schemaVersion ?? set.schemaVersion,
    senderDeviceId: set.senderDeviceId,
    spaceId: spaceId ?? set.spaceId,
    signature: signature ?? set.signature,
    deltaEntities: deltaEntities ?? set.deltaEntities,
  );

  /// Signs the rebuilt payload with the sender key, as a malicious sender
  /// would after tampering with the encrypted contents.
  ChangeSet resign(
    ChangeSet set, {
    List<List<int>>? entities,
    List<int>? manifestDelta,
    String? spaceId,
    int? schemaVersion,
    String? newStateHash,
  }) {
    final unsigned = rebuilt(
      set,
      entities: entities,
      manifestDelta: manifestDelta,
      spaceId: spaceId,
      schemaVersion: schemaVersion,
      newStateHash: newStateHash,
      signature: const [],
    );
    final signature = crypto.sign(
      seed: identity.deviceSignSeed,
      message: utf8.encode(canonicalJson(unsigned.toPayload())),
    );
    return rebuilt(unsigned, signature: signature);
  }

  /// Decrypts the first entity, lets [mutate] edit its payload, then re-encrypts
  /// and re-signs the change set.
  ChangeSet mutateFirstEntity(
    ChangeSet set,
    Map<String, Object?> Function(Map<String, Object?> payload) mutate,
  ) {
    final epochKey = identity.spaceKey(set.epoch);
    final entityKey = crypto.deriveSubkey(
      masterKey: epochKey,
      context: SyncCrypto.entityContext,
    );
    final domain = SyncCrypto.entityDomain(set.deltaEntities.first.type);
    final opened = crypto.open(
      key: entityKey,
      sealed: set.entities.first,
      domain: domain,
    );
    final decoded = jsonDecode(utf8.decode(opened)) as Map<String, Object?>;
    decoded['payload'] = mutate(
      decoded['payload'] as Map<String, Object?>,
    );
    final sealed = crypto.seal(
      key: entityKey,
      plaintext: utf8.encode(canonicalJson(decoded)),
      domain: domain,
    );
    return resign(set, entities: [sealed, ...set.entities.skip(1)]);
  }

  test('unknown sender is rejected before any write', () async {
    final freshDb = await bareDatabase(enrollSender: false);
    await addChat(senderDb, hlc: hlc5);
    final set = await build();

    await expectLater(apply(freshDb, set), throwsA(isA<UnknownSender>()));
    expect(await freshDb.select(freshDb.chats).get(), isEmpty);
  });

  test('revoked sender is rejected', () async {
    await addChat(senderDb, hlc: hlc5);
    await (db.update(
      db.devicesCache,
    )..where((t) => t.deviceId.equals(identity.deviceId))).write(
      const DevicesCacheCompanion(revoked: Value(true)),
    );

    await expectLater(apply(db, await build()), throwsA(isA<RevokedSender>()));
    expect(await db.select(db.chats).get(), isEmpty);
  });

  test('bad signature and tampered ciphertext are rejected', () async {
    await addChat(senderDb, hlc: hlc5);
    final set = await build();

    final badSignature = rebuilt(set, signature: List.filled(64, 0));
    await expectLater(
      apply(db, badSignature),
      throwsA(isA<BadSignature>()),
    );

    final tamperedEntities = [...set.entities];
    tamperedEntities[0] = [...tamperedEntities[0]];
    tamperedEntities[0][10] ^= 0xff;
    await expectLater(
      apply(db, resign(set, entities: tamperedEntities)),
      throwsA(isA<ChangeSetCorrupted>()),
    );

    final tamperedManifest = [...set.manifestDelta];
    tamperedManifest[tamperedManifest.length - 1] ^= 0xff;
    await expectLater(
      apply(db, resign(set, manifestDelta: tamperedManifest)),
      throwsA(isA<ChangeSetCorrupted>()),
    );

    expect(await db.select(db.chats).get(), isEmpty);
  });

  test('wrong space, schema and future HLC are rejected', () async {
    await addChat(senderDb, hlc: hlc5);
    final set = await build();

    await expectLater(
      apply(db, resign(set, spaceId: 'other')),
      throwsA(isA<WrongSpace>()),
    );
    await expectLater(
      apply(db, resign(set, schemaVersion: 99)),
      throwsA(isA<SchemaVersionMismatch>()),
    );

    final now = DateTime.now();
    final futureHlc = Hlc(
      now.millisecondsSinceEpoch + 11 * 60 * 1000,
      0,
      identity.deviceId,
    ).text;
    await addChat(senderDb, id: 'chat-2', hlc: futureHlc);
    final futureSet = await build();
    // The unsigned convenience list is not authoritative: the signed payload
    // must still be quarantined when it is empty.
    await expectLater(
      apply(
        db,
        rebuilt(futureSet, deltaEntities: const []),
        now: now,
      ),
      throwsA(isA<FutureHlcQuarantined>()),
    );
    expect(await db.select(db.chats).get(), isEmpty);
  });

  test('malformed tag HLC rejects the change set', () async {
    await addChat(senderDb, hlc: hlc5, dirty: false);
    await addItem(senderDb, hlc: hlc5, tagHlc: 'not-an-hlc');
    final set = await build();

    await expectLater(
      apply(db, set),
      throwsA(isA<ChangeSetCorrupted>()),
    );
    expect(await db.select(db.items).get(), isEmpty);
  });

  test('future tag HLC is quarantined', () async {
    final now = DateTime.now();
    final futureHlc = Hlc(
      now.millisecondsSinceEpoch + 11 * 60 * 1000,
      0,
      identity.deviceId,
    ).text;
    await addChat(senderDb, hlc: hlc5, dirty: false);
    await addItem(senderDb, hlc: hlc5, tagHlc: futureHlc);
    final set = await build();

    await expectLater(
      apply(db, set, now: now),
      throwsA(isA<FutureHlcQuarantined>()),
    );
    expect(await db.select(db.items).get(), isEmpty);
  });

  test('duplicate normalized tags reject the change set', () async {
    await addChat(senderDb, hlc: hlc5, dirty: false);
    await addItem(senderDb, hlc: hlc5, tagHlc: hlc5);
    final set = await build();

    final duplicate = mutateFirstEntity(set, (payload) {
      final tags = [...(payload['tags'] as List)];
      final first = Map<String, Object?>.from(tags.first as Map);
      tags.add({...first, 'name': 'Alpha'});
      payload['tags'] = tags;
      return payload;
    });

    await expectLater(
      apply(db, duplicate),
      throwsA(isA<ChangeSetCorrupted>()),
    );
    expect(await db.select(db.items).get(), isEmpty);
  });
}
