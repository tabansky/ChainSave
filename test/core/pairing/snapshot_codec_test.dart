import 'dart:math';
import 'dart:typed_data';

import 'package:chainsave/core/pairing/snapshot_codec.dart';
import 'package:chainsave/core/repositories/chat_repository.dart';
import 'package:chainsave/core/repositories/item_repository.dart';
import 'package:chainsave/core/storage/stored_blob.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:chainsave/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';

void main() {
  final sessionKey = List<int>.filled(32, 1);
  final identity = IdentityState(
    spaceId: 'space-1',
    epoch: 0,
    deviceId: 'device-a',
    deviceSignSeed: List<int>.filled(32, 2),
    deviceWrapSecret: List<int>.filled(32, 3),
    spaceHashKey: List.generate(32, (i) => i),
    spaceKeys: {0: List<int>.filled(32, 4)},
    ownerSignPub: List<int>.filled(32, 5),
  );

  late SyncCrypto crypto;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  Future<SnapshotArchive> seedArchive() async {
    final db = await createTestDatabase();
    final clock = HlcClock(deviceId: identity.deviceId);
    final chats = ChatRepository(db, clock);
    final items = ItemRepository(db, clock);
    final chat = await chats.create('Dev');
    await items.add(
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
    final tombstone = await items.add(chatId: chat.id, text: 'gone');
    await items.delete(tombstone.id);
    return SnapshotCodec(crypto).export(db, identity: identity, seq: 3);
  }

  Future<SnapshotArchive> seedLargeArchive() async {
    final db = await createTestDatabase();
    final clock = HlcClock(deviceId: identity.deviceId);
    final chat = await ChatRepository(db, clock).create('Large');
    final random = Random(42);
    final text = StringBuffer();
    for (var i = 0; i < 3 * 1024 * 1024; i++) {
      text.writeCharCode(33 + random.nextInt(94));
    }
    await ItemRepository(
      db,
      clock,
    ).add(chatId: chat.id, text: text.toString(), tags: ['large']);
    return SnapshotCodec(crypto).export(db, identity: identity, seq: 7);
  }

  test('export encodes and decodes with the same manifest hash', () async {
    final archive = await seedArchive();
    final codec = SnapshotCodec(crypto);

    expect(archive.spaceId, identity.spaceId);
    expect(archive.seq, 3);
    expect(archive.entities.any((e) => e.type == 'attachment'), isTrue);
    expect(archive.entities.any((e) => e.type == 'chat'), isTrue);
    expect(archive.entities.any((e) => e.type == 'item'), isTrue);

    final encoded = codec.encode(
      archive,
      sessionKey: sessionKey,
      pairingId: 'p1',
    );
    expect(encoded.chunkCount, 1);
    expect(encoded.plaintextDigest, matches(RegExp(r'^[0-9a-f]{64}$')));
    final decoded = codec.decode(
      encoded.bytes,
      sessionKey: sessionKey,
      pairingId: 'p1',
      spaceHashKey: identity.spaceHashKey,
      expectedSeq: 3,
      expectedEpoch: 0,
      expectedPlaintextDigest: encoded.plaintextDigest,
    );

    expect(decoded.spaceId, archive.spaceId);
    expect(decoded.epoch, archive.epoch);
    expect(decoded.schemaVersion, archive.schemaVersion);
    expect(decoded.seq, archive.seq);
    expect(
      decoded.manifest.stateHash(identity.spaceHashKey),
      archive.manifest.stateHash(identity.spaceHashKey),
    );
    expect(decoded.entities.length, archive.entities.length);
    for (var i = 0; i < archive.entities.length; i++) {
      expect(decoded.entities[i].type, archive.entities[i].type);
      expect(decoded.entities[i].id, archive.entities[i].id);
      expect(decoded.entities[i].payload, archive.entities[i].payload);
    }
  });

  test('multiple 1 MiB chunks round-trip including the last chunk', () async {
    final archive = await seedLargeArchive();
    final codec = SnapshotCodec(crypto);

    final encoded = codec.encode(
      archive,
      sessionKey: sessionKey,
      pairingId: 'p1',
    );
    expect(encoded.chunkCount, greaterThan(1));
    expect(encoded.plaintextDigest, matches(RegExp(r'^[0-9a-f]{64}$')));

    final decoded = codec.decode(
      encoded.bytes,
      sessionKey: sessionKey,
      pairingId: 'p1',
      spaceHashKey: identity.spaceHashKey,
      expectedSeq: 7,
      expectedEpoch: 0,
      expectedPlaintextDigest: encoded.plaintextDigest,
    );

    expect(
      decoded.manifest.stateHash(identity.spaceHashKey),
      archive.manifest.stateHash(identity.spaceHashKey),
    );
    expect(decoded.entities.length, archive.entities.length);
    final archiveItem = archive.entities.singleWhere((e) => e.type == 'item');
    final decodedItem = decoded.entities.singleWhere((e) => e.type == 'item');
    expect(decodedItem.payload, archiveItem.payload);
    expect((decodedItem.payload['text'] as String).length, 3 * 1024 * 1024);
  });

  test('export includes tombstones and keeps entities sorted', () async {
    final archive = await seedArchive();
    final keys = [
      for (final entity in archive.entities) '${entity.type}\u0000${entity.id}',
    ];

    expect(keys, [...keys]..sort());
    expect(
      archive.entities
          .where(
            (entity) =>
                entity.type == 'item' && entity.payload['deleted'] == true,
          )
          .length,
      1,
    );
  });

  test(
    'tampered bytes, digest, key, seq, epoch, or state hash are rejected',
    () async {
      final archive = await seedArchive();
      final codec = SnapshotCodec(crypto);
      final encoded = codec.encode(
        archive,
        sessionKey: sessionKey,
        pairingId: 'p1',
      );
      final digest = encoded.plaintextDigest;

      final tampered = Uint8List.fromList(encoded.bytes);
      tampered[0] ^= 1;
      expect(
        () => codec.decode(
          tampered,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 3,
          expectedEpoch: 0,
          expectedPlaintextDigest: digest,
        ),
        throwsA(isA<SnapshotException>()),
      );

      expect(
        () => codec.decode(
          encoded.bytes,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 4,
          expectedEpoch: 0,
          expectedPlaintextDigest: digest,
        ),
        throwsA(isA<SnapshotException>()),
      );

      expect(
        () => codec.decode(
          encoded.bytes,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 3,
          expectedEpoch: 1,
          expectedPlaintextDigest: digest,
        ),
        throwsA(isA<SnapshotException>()),
      );

      final wrongKey = List<int>.filled(32, 9);
      expect(
        () => codec.decode(
          encoded.bytes,
          sessionKey: wrongKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 3,
          expectedEpoch: 0,
          expectedPlaintextDigest: digest,
        ),
        throwsA(isA<SnapshotException>()),
      );

      expect(
        () => codec.decode(
          encoded.bytes,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: List<int>.filled(32, 9),
          expectedSeq: 3,
          expectedEpoch: 0,
          expectedPlaintextDigest: digest,
        ),
        throwsA(isA<SnapshotException>()),
      );

      final wrongDigest =
          '${digest.substring(0, 63)}'
          '${digest.endsWith('0') ? '1' : '0'}';
      expect(
        () => codec.decode(
          encoded.bytes,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 3,
          expectedEpoch: 0,
          expectedPlaintextDigest: wrongDigest,
        ),
        throwsA(isA<SnapshotException>()),
      );
    },
  );
}
