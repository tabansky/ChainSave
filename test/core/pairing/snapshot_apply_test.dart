import 'dart:typed_data';

import 'package:chainsave/core/crypto/key_manager.dart';
import 'package:chainsave/core/pairing/snapshot_codec.dart';
import 'package:chainsave/core/repositories/chat_repository.dart';
import 'package:chainsave/core/repositories/item_repository.dart';
import 'package:chainsave/core/storage/stored_blob.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:chainsave/core/time/hlc.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';

void main() {
  final ownerSeed = List<int>.filled(32, 20);
  late SyncCrypto crypto;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  String hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  test('apply replaces local state and rebuilds fts', () async {
    final source = await createTestDatabase();
    final sourceIdentity = IdentityState(
      spaceId: 'space-snapshot',
      epoch: 0,
      deviceId: 'source-device',
      deviceSignSeed: List<int>.filled(32, 21),
      deviceWrapSecret: List<int>.filled(32, 22),
      spaceHashKey: List.generate(32, (i) => i),
      spaceKeys: {0: List<int>.filled(32, 23)},
      ownerSignPub: crypto.signPublicKey(ownerSeed),
    );
    final sourceClock = HlcClock(deviceId: sourceIdentity.deviceId);
    final sourceChats = ChatRepository(source, sourceClock);
    final sourceItems = ItemRepository(source, sourceClock);
    final chat = await sourceChats.create('Dev');
    final liveItem = await sourceItems.add(
      chatId: chat.id,
      text: 'Flutter snapshot',
      tags: ['snap', 'tag'],
      attachments: [
        StoredBlob(
          id: 'blob-1',
          fileName: 'photo.png',
          path: 'blob-1.bin',
          sizeBytes: 3,
          sha256: 'ab' * 32,
          key: Uint8List.fromList(List.filled(32, 1)),
        ),
      ],
    );
    final tombstone = await sourceItems.add(
      chatId: chat.id,
      text: 'gone',
      tags: ['old'],
    );
    await sourceItems.delete(tombstone.id);
    expect(await source.select(source.items).get(), hasLength(2));

    final target = await createTestDatabase();
    final targetStore = MemorySecretStore();
    final keyManager = KeyManager(store: targetStore);
    final targetIdentity = IdentityState(
      spaceId: sourceIdentity.spaceId,
      epoch: 0,
      deviceId: await keyManager.deviceId(),
      deviceSignSeed: List<int>.filled(32, 24),
      deviceWrapSecret: List<int>.filled(32, 25),
      spaceHashKey: sourceIdentity.spaceHashKey,
      spaceKeys: {0: List<int>.filled(32, 26)},
      ownerSignPub: sourceIdentity.ownerSignPub,
    );
    final identityRepository = SyncIdentity(
      db: target,
      keyManager: keyManager,
      crypto: crypto,
    );
    final sourceCert = createPeerCert(
      spaceId: sourceIdentity.spaceId,
      deviceId: sourceIdentity.deviceId,
      issuerDeviceId: null,
      issuerSeed: ownerSeed,
      signPub: crypto.signPublicKey(sourceIdentity.deviceSignSeed),
      wrapPub: List<int>.filled(32, 27),
      issuedAt: 1000,
      crypto: crypto,
    );
    final targetCert = createPeerCert(
      spaceId: targetIdentity.spaceId,
      deviceId: targetIdentity.deviceId,
      issuerDeviceId: sourceIdentity.deviceId,
      issuerSeed: sourceIdentity.deviceSignSeed,
      signPub: crypto.signPublicKey(targetIdentity.deviceSignSeed),
      wrapPub: List<int>.filled(32, 28),
      issuedAt: 1001,
      crypto: crypto,
    );

    // A stale local item and FTS row must disappear with the replacement.
    final targetChat = (await target.select(target.chats).get()).single;
    final targetItems = ItemRepository(
      target,
      HlcClock(deviceId: targetIdentity.deviceId),
    );
    final stale = await targetItems.add(
      chatId: targetChat.id,
      text: 'stale local item',
    );

    final codec = SnapshotCodec(crypto);
    final archive = await codec.export(
      source,
      identity: sourceIdentity,
      seq: 5,
    );
    await codec.apply(
      target,
      archive,
      identityRepository: identityRepository,
      identity: targetIdentity,
      ownCert: targetCert,
      serverUrl: 'https://srv.test',
      roster: [sourceCert, targetCert],
    );

    final targetItemRows = await target.select(target.items).get();
    expect(targetItemRows, hasLength(2));
    expect(
      targetItemRows.map((row) => row.id),
      unorderedEquals([liveItem.id, tombstone.id]),
    );
    expect(targetItemRows.any((row) => row.id == stale.id), isFalse);

    final fts = await target
        .customSelect(
          'SELECT search_text FROM items_fts WHERE item_id = ?',
          variables: [Variable.withString(liveItem.id)],
        )
        .get();
    expect(fts, isNotEmpty);
    expect(fts.single.read<String>('search_text'), contains('flutter'));
    expect(fts.single.read<String>('search_text'), contains('snap'));
    expect(fts.single.read<String>('search_text'), contains('photo.png'));

    final tombstoneFts = await target
        .customSelect(
          'SELECT search_text FROM items_fts WHERE item_id = ?',
          variables: [Variable.withString(tombstone.id)],
        )
        .get();
    expect(tombstoneFts, isEmpty);
    final staleFts = await target
        .customSelect(
          'SELECT search_text FROM items_fts WHERE item_id = ?',
          variables: [Variable.withString(stale.id)],
        )
        .get();
    expect(staleFts, isEmpty);

    final targetChats = await target.select(target.chats).get();
    final sourceChatIds = (await source.select(source.chats).get()).map(
      (row) => row.id,
    );
    expect(targetChats.map((row) => row.id), unorderedEquals(sourceChatIds));

    final tags = await (target.select(
      target.itemTags,
    )..where((row) => row.itemId.equals(liveItem.id))).get();
    expect(tags.map((row) => row.tagName), unorderedEquals(['snap', 'tag']));

    final attachments = await target.select(target.attachments).get();
    expect(attachments, hasLength(1));
    expect(attachments.single.deleted, isFalse);
    final blobs = await target.select(target.blobMeta).get();
    expect(blobs.single.id, 'blob-1');
    expect(blobs.single.sha256, 'ab' * 32);
    expect(hex(blobs.single.key), hex(List.filled(32, 1)));

    final space = (await target.select(target.spaceConfigs).get()).single;
    expect(space.spaceId, sourceIdentity.spaceId);
    expect(space.ownerSignPub, hex(sourceIdentity.ownerSignPub));
    expect(space.primaryRelayUrl, 'https://srv.test');

    final cursor = (await target.select(target.relayCursors).get()).single;
    expect(cursor.relayUrl, 'https://srv.test');
    expect(cursor.lastPulledSeq, 5);
    expect(cursor.lastAckSeq, 5);
    expect(cursor.epoch, 0);
    expect(
      cursor.stateHash,
      archive.manifest.stateHash(sourceIdentity.spaceHashKey),
    );

    final roster = await target.select(target.devicesCache).get();
    expect(
      roster.map((row) => row.deviceId),
      unorderedEquals([sourceIdentity.deviceId, targetIdentity.deviceId]),
    );
    expect(await target.select(target.syncDirty).get(), isEmpty);
    expect(await target.select(target.recoveryBundles).get(), isEmpty);
    expect(await target.select(target.keyEnvelopes).get(), isEmpty);

    final loaded = await identityRepository.load();
    expect(loaded, isNotNull);
    expect(loaded!.spaceId, sourceIdentity.spaceId);
    expect(loaded.deviceId, targetIdentity.deviceId);
  });
}
