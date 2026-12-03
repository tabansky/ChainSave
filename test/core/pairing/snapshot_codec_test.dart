import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chainsave/core/pairing/snapshot_codec.dart';
import 'package:chainsave/core/repositories/chat_repository.dart';
import 'package:chainsave/core/repositories/item_repository.dart';
import 'package:chainsave/core/storage/stored_blob.dart';
import 'package:chainsave/core/sync/canonical_json.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:chainsave/core/time/hlc.dart';
import 'package:crypto/crypto.dart' as sha;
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

  Uint8List frame(List<int> blob, {required String pairingId}) {
    const chunkSize = 1024 * 1024;
    final chunks = [
      for (var offset = 0; offset < blob.length; offset += chunkSize)
        blob.sublist(
          offset,
          offset + chunkSize > blob.length ? blob.length : offset + chunkSize,
        ),
    ];
    final chunkKey = crypto.deriveSubkey(
      masterKey: sessionKey,
      context: 'psmsnap1',
    );
    final sealed = [
      for (var i = 0; i < chunks.length; i++)
        crypto.seal(
          key: chunkKey,
          plaintext: chunks[i],
          domain: 'psm/v1/snapshot-chunk\n$pairingId\n$i\n${chunks.length}',
        ),
    ];
    final out = BytesBuilder();
    final header = ByteData(4)..setUint32(0, sealed.length, Endian.big);
    out.add(header.buffer.asUint8List());
    for (final chunk in sealed) {
      final length = ByteData(4)..setUint32(0, chunk.length, Endian.big);
      out
        ..add(length.buffer.asUint8List())
        ..add(chunk);
    }
    return out.toBytes();
  }

  test('export encodes and decodes with the same manifest hash', () async {
    final archive = await seedArchive();
    final codec = SnapshotCodec(crypto);

    expect(archive.spaceId, identity.spaceId);
    expect(archive.seq, 3);
    expect(archive.entities.any((e) => e.type == 'attachment'), isTrue);
    expect(archive.entities.any((e) => e.type == 'chat'), isTrue);
    expect(archive.entities.any((e) => e.type == 'item'), isTrue);

    final bytes = codec.encode(
      archive,
      sessionKey: sessionKey,
      pairingId: 'p1',
    );
    final decoded = codec.decode(
      bytes,
      sessionKey: sessionKey,
      pairingId: 'p1',
      spaceHashKey: identity.spaceHashKey,
      expectedSeq: 3,
      expectedEpoch: 0,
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
      final bytes = codec.encode(
        archive,
        sessionKey: sessionKey,
        pairingId: 'p1',
      );

      final tampered = Uint8List.fromList(bytes);
      tampered[0] ^= 1;
      expect(
        () => codec.decode(
          tampered,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 3,
          expectedEpoch: 0,
        ),
        throwsA(isA<SnapshotException>()),
      );

      expect(
        () => codec.decode(
          bytes,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 4,
          expectedEpoch: 0,
        ),
        throwsA(isA<SnapshotException>()),
      );

      expect(
        () => codec.decode(
          bytes,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 3,
          expectedEpoch: 1,
        ),
        throwsA(isA<SnapshotException>()),
      );

      final wrongKey = List<int>.filled(32, 9);
      expect(
        () => codec.decode(
          bytes,
          sessionKey: wrongKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 3,
          expectedEpoch: 0,
        ),
        throwsA(isA<SnapshotException>()),
      );

      expect(
        () => codec.decode(
          bytes,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: List<int>.filled(32, 9),
          expectedSeq: 3,
          expectedEpoch: 0,
        ),
        throwsA(isA<SnapshotException>()),
      );

      final canonical = canonicalJson({
        'format': 'psm/v1/snapshot',
        'spaceId': archive.spaceId,
        'epoch': archive.epoch,
        'schemaVersion': archive.schemaVersion,
        'seq': archive.seq,
        'manifest': archive.manifest.state,
        'entities': [
          for (final entity in archive.entities)
            {'type': entity.type, 'id': entity.id, 'payload': entity.payload},
        ],
      });
      final compressed = gzip.encode(utf8.encode(canonical));
      final wrongDigest = sha.sha256.convert(compressed).bytes.toList();
      wrongDigest[0] ^= 1;
      final digestBytes = frame([
        ...wrongDigest,
        ...compressed,
      ], pairingId: 'p1');
      expect(
        () => codec.decode(
          digestBytes,
          sessionKey: sessionKey,
          pairingId: 'p1',
          spaceHashKey: identity.spaceHashKey,
          expectedSeq: 3,
          expectedEpoch: 0,
        ),
        throwsA(isA<SnapshotException>()),
      );
    },
  );
}
