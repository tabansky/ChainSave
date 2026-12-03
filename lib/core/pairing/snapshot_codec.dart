import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;

import '../db/app_database.dart';
import '../sync/canonical_json.dart';
import '../sync/hashing.dart';
import '../sync/identity.dart';
import '../sync/manifest.dart';
import '../sync/sync_crypto.dart';
import 'snapshot_apply.dart';

export 'snapshot_apply.dart'
    show
        SnapshotArchive,
        SnapshotEntity,
        SnapshotException,
        applySnapshotArchive;

const _format = 'psm/v1/snapshot';
const _snapshotContext = 'psmsnap1';
const _chunkBytes = 1024 * 1024;
const _maxDecompressedBytes = 512 * 1024 * 1024;

/// Framed, encrypted snapshot plus the values the pairing finalize call needs.
class EncodedSnapshot {
  const EncodedSnapshot({
    required this.bytes,
    required this.chunkCount,
    required this.plaintextDigest,
  });

  final Uint8List bytes;
  final int chunkCount;

  /// Lowercase hex SHA-256 of the gzipped plaintext.
  final String plaintextDigest;
}

class SnapshotCodec {
  SnapshotCodec(this.crypto);

  final SyncCrypto crypto;

  Future<SnapshotArchive> export(
    AppDatabase db, {
    required IdentityState identity,
    required int seq,
  }) => db.transaction(() async {
    final state = await buildSyncStateInTransaction(
      db,
      spaceId: identity.spaceId,
      spaceHashKey: identity.spaceHashKey,
      epoch: identity.epoch,
    );
    return SnapshotArchive(
      spaceId: identity.spaceId,
      epoch: identity.epoch,
      schemaVersion: syncSchemaVersion,
      seq: seq,
      manifest: state.manifest,
      entities: [
        for (final entity in state.entities)
          SnapshotEntity(
            type: entity.type,
            id: entity.id,
            payload: entity.payload,
          ),
      ],
    );
  });

  EncodedSnapshot encode(
    SnapshotArchive archive, {
    required List<int> sessionKey,
    required String pairingId,
  }) {
    final plaintext = utf8.encode(
      canonicalJson({
        'format': _format,
        'spaceId': archive.spaceId,
        'epoch': archive.epoch,
        'schemaVersion': archive.schemaVersion,
        'seq': archive.seq,
        'manifest': archive.manifest.state,
        'entities': [
          for (final entity in archive.entities)
            {'type': entity.type, 'id': entity.id, 'payload': entity.payload},
        ],
      }),
    );
    final compressed = Uint8List.fromList(gzip.encode(plaintext));
    final digest = sha256.convert(compressed).toString();

    final chunkKey = crypto.deriveSubkey(
      masterKey: sessionKey,
      context: _snapshotContext,
    );
    final count = (compressed.length + _chunkBytes - 1) ~/ _chunkBytes;
    final out = BytesBuilder();
    final header = ByteData(4)..setUint32(0, count, Endian.big);
    out.add(header.buffer.asUint8List());
    for (var index = 0; index < count; index++) {
      final start = index * _chunkBytes;
      final end = start + _chunkBytes > compressed.length
          ? compressed.length
          : start + _chunkBytes;
      final sealed = crypto.seal(
        key: chunkKey,
        plaintext: Uint8List.sublistView(compressed, start, end),
        domain: _chunkDomain(pairingId, index, count),
      );
      final length = ByteData(4)..setUint32(0, sealed.length, Endian.big);
      out
        ..add(length.buffer.asUint8List())
        ..add(sealed);
    }
    return EncodedSnapshot(
      bytes: out.toBytes(),
      chunkCount: count,
      plaintextDigest: digest,
    );
  }

  SnapshotArchive decode(
    Uint8List bytes, {
    required List<int> sessionKey,
    required String pairingId,
    required List<int> spaceHashKey,
    required int expectedSeq,
    required int expectedEpoch,
    required String expectedPlaintextDigest,
  }) {
    try {
      return _decode(
        bytes,
        sessionKey: sessionKey,
        pairingId: pairingId,
        spaceHashKey: spaceHashKey,
        expectedSeq: expectedSeq,
        expectedEpoch: expectedEpoch,
        expectedPlaintextDigest: expectedPlaintextDigest,
      );
    } on SnapshotException {
      rethrow;
    } on Object catch (error) {
      throw SnapshotException('Snapshot is corrupted: $error');
    }
  }

  Future<void> apply(
    AppDatabase db,
    SnapshotArchive archive, {
    required SyncIdentity identityRepository,
    required IdentityState identity,
    required DeviceCert ownCert,
    required String serverUrl,
    required List<DeviceCert> roster,
  }) => applySnapshotArchive(
    db,
    archive,
    identityRepository: identityRepository,
    identity: identity,
    ownCert: ownCert,
    serverUrl: serverUrl,
    roster: roster,
  );

  SnapshotArchive _decode(
    Uint8List bytes, {
    required List<int> sessionKey,
    required String pairingId,
    required List<int> spaceHashKey,
    required int expectedSeq,
    required int expectedEpoch,
    required String expectedPlaintextDigest,
  }) {
    if (bytes.length < 4) {
      throw SnapshotException('Snapshot is truncated');
    }
    final count = _readUint32(bytes, 0);
    if (count == 0 || count > (bytes.length - 4) ~/ 8) {
      throw SnapshotException('Snapshot chunk count is invalid');
    }

    final chunkKey = crypto.deriveSubkey(
      masterKey: sessionKey,
      context: _snapshotContext,
    );
    var offset = 4;
    final chunks = <List<int>>[];
    for (var index = 0; index < count; index++) {
      if (offset + 4 > bytes.length) {
        throw SnapshotException('Snapshot chunk length is truncated');
      }
      final length = _readUint32(bytes, offset);
      offset += 4;
      if (length == 0 || offset + length > bytes.length) {
        throw SnapshotException('Snapshot chunk $index is truncated');
      }
      chunks.add(
        crypto.open(
          key: chunkKey,
          sealed: Uint8List.sublistView(bytes, offset, offset + length),
          domain: _chunkDomain(pairingId, index, count),
        ),
      );
      offset += length;
    }
    if (offset != bytes.length) {
      throw SnapshotException('Snapshot has trailing bytes');
    }

    final blob = _concat(chunks);
    final actualDigest = sha256.convert(blob).toString();
    if (actualDigest != expectedPlaintextDigest.toLowerCase()) {
      throw SnapshotException('Snapshot digest does not match');
    }

    final decoded = jsonDecode(utf8.decode(_gunzipLimited(blob)));
    if (decoded is! Map) {
      throw SnapshotException('Snapshot JSON is not an object');
    }
    final map = Map<String, Object?>.from(decoded);
    if (map['format'] != _format) {
      throw SnapshotException('Unsupported snapshot format');
    }
    final spaceId = map['spaceId'];
    final epoch = map['epoch'];
    final schemaVersion = map['schemaVersion'];
    final seq = map['seq'];
    if (spaceId is! String ||
        epoch is! int ||
        schemaVersion is! int ||
        seq is! int) {
      throw SnapshotException('Snapshot metadata is malformed');
    }
    if (seq != expectedSeq) {
      throw SnapshotException('Snapshot seq $seq does not match $expectedSeq');
    }
    if (epoch != expectedEpoch) {
      throw SnapshotException(
        'Snapshot epoch $epoch does not match $expectedEpoch',
      );
    }
    if (schemaVersion != syncSchemaVersion) {
      throw SnapshotException('Unsupported snapshot schema $schemaVersion');
    }

    final rawManifest = map['manifest'];
    final rawEntities = map['entities'];
    if (rawManifest is! Map || rawEntities is! List) {
      throw SnapshotException('Snapshot manifest or entities are malformed');
    }
    final manifest = _manifestFrom(
      Map<String, Object?>.from(rawManifest),
      spaceId: spaceId,
      epoch: epoch,
      schemaVersion: schemaVersion,
    );
    final entities = <SnapshotEntity>[];
    for (final raw in rawEntities) {
      if (raw is! Map) {
        throw SnapshotException('Snapshot entity is malformed');
      }
      final entity = Map<String, Object?>.from(raw);
      final type = entity['type'];
      final id = entity['id'];
      final payload = entity['payload'];
      if (type is! String || id is! String || payload is! Map) {
        throw SnapshotException('Snapshot entity is malformed');
      }
      entities.add(
        SnapshotEntity(
          type: type,
          id: id,
          payload: Map<String, Object?>.from(payload),
        ),
      );
    }

    if (entities.length != manifest.entities.length) {
      throw SnapshotException('Snapshot entity count does not match manifest');
    }
    final byKey = {
      for (final entity in entities) '${entity.type}\u0000${entity.id}': entity,
    };
    if (byKey.length != entities.length) {
      throw SnapshotException('Snapshot has duplicate entities');
    }
    for (final entry in manifest.entities) {
      final entity = byKey['${entry.type}\u0000${entry.id}'];
      if (entity == null ||
          entity.payload['hlc'] != entry.hlc ||
          entity.payload['deleted'] != entry.deleted) {
        throw SnapshotException('Snapshot entity does not match manifest');
      }
      final versionHash = entityVersionHash(
        spaceHashKey: spaceHashKey,
        type: entry.type,
        payload: entity.payload,
      );
      if (versionHash != entry.versionHash) {
        throw SnapshotException('Snapshot entity hash does not match manifest');
      }
    }

    return SnapshotArchive(
      spaceId: spaceId,
      epoch: epoch,
      schemaVersion: schemaVersion,
      seq: seq,
      manifest: manifest,
      entities: entities,
    );
  }
}

SyncManifest _manifestFrom(
  Map<String, Object?> map, {
  required String spaceId,
  required int epoch,
  required int schemaVersion,
}) {
  final rawSchema = map['schemaVersion'];
  if (rawSchema != schemaVersion) {
    throw SnapshotException('Manifest schema does not match snapshot');
  }
  final rawEntities = map['entities'];
  final rawBlobs = map['blobs'];
  if (rawEntities is! List || rawBlobs is! List) {
    throw SnapshotException('Manifest is malformed');
  }
  final entities = <ManifestEntity>[];
  for (final raw in rawEntities) {
    if (raw is! Map) throw SnapshotException('Manifest entity is malformed');
    final entity = Map<String, Object?>.from(raw);
    final type = entity['type'];
    final id = entity['id'];
    final hlc = entity['hlc'];
    final deleted = entity['deleted'];
    final versionHash = entity['versionHash'];
    if (type is! String ||
        id is! String ||
        hlc is! String ||
        deleted is! bool ||
        versionHash is! String) {
      throw SnapshotException('Manifest entity is malformed');
    }
    entities.add(
      ManifestEntity(
        type: type,
        id: id,
        hlc: hlc,
        deleted: deleted,
        versionHash: versionHash,
      ),
    );
  }
  final blobs = <ManifestBlob>[];
  for (final raw in rawBlobs) {
    if (raw is! Map) throw SnapshotException('Manifest blob is malformed');
    final blob = Map<String, Object?>.from(raw);
    final id = blob['id'];
    final hash = blob['hash'];
    final size = blob['size'];
    if (id is! String || hash is! String || size is! int) {
      throw SnapshotException('Manifest blob is malformed');
    }
    blobs.add(ManifestBlob(id: id, hash: hash, size: size));
  }
  return SyncManifest(
    spaceId: spaceId,
    epoch: epoch,
    schemaVersion: schemaVersion,
    entities: entities,
    blobs: blobs,
  );
}

String _chunkDomain(String pairingId, int index, int count) =>
    'psm/v1/snapshot-chunk\n$pairingId\n$index\n$count';

int _readUint32(Uint8List bytes, int offset) =>
    ByteData.sublistView(bytes, offset, offset + 4).getUint32(0, Endian.big);

Uint8List _concat(List<List<int>> parts) {
  final length = parts.fold<int>(0, (total, part) => total + part.length);
  final out = Uint8List(length);
  var offset = 0;
  for (final part in parts) {
    out.setRange(offset, offset + part.length, part);
    offset += part.length;
  }
  return out;
}

List<int> _gunzipLimited(List<int> compressed) {
  final sink = _LimitedByteSink(_maxDecompressedBytes);
  final input = gzip.decoder.startChunkedConversion(sink);
  input
    ..add(compressed)
    ..close();
  return sink.bytes;
}

class _LimitedByteSink implements Sink<List<int>> {
  _LimitedByteSink(this.limit);

  final int limit;
  final _builder = BytesBuilder();
  var _length = 0;

  @override
  void add(List<int> data) {
    _length += data.length;
    if (_length > limit) {
      throw SnapshotException('Snapshot exceeds the decompressed size limit');
    }
    _builder.add(data);
  }

  @override
  void close() {}

  Uint8List get bytes => _builder.toBytes();
}
