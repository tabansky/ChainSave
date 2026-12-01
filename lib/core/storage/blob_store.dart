import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sodium/sodium.dart';
import 'package:uuid/uuid.dart';

import '../settings/storage_limits.dart';
import 'stored_blob.dart';

export 'stored_blob.dart';

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

class BlobStore {
  BlobStore({
    required this._root,
    required this._limits,
    required this._sodium,
    this._tempRoot,
    this.tempTtl = const Duration(minutes: 5),
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  static const magic = 'FAV1';
  static const version = 1;
  static const chunkSize = 64 * 1024;

  final Directory _root;
  final StorageLimits _limits;
  final Sodium _sodium;
  final Directory? _tempRoot;

  /// How long a decrypted file may exist before the store schedules its delete.
  final Duration tempTtl;
  final Uuid _uuid;

  Directory get _plaintextTempRoot =>
      _tempRoot ?? Directory(p.join(_root.path, 'temp'));

  Future<StoredBlob> importFile({
    required File source,
    required String fileName,
  }) async {
    final size = await source.length();
    if (size > _limits.maxFileBytes) {
      throw BlobTooLargeException(size, _limits.maxFileBytes);
    }
    final used = await usageBytes();
    if (used + size > _limits.maxStorageBytes) {
      throw StorageLimitException(used, size, _limits.maxStorageBytes);
    }

    await _root.create(recursive: true);
    final id = _uuid.v7();
    final key = _sodium.crypto.secretStream.keygen();
    final target = File(p.join(_root.path, '$id.bin'));
    final temp = File('${target.path}.tmp');
    final digest = _DigestSink();
    final hash = sha256.startChunkedConversion(digest);
    IOSink? output;

    try {
      output = temp.openWrite();
      output.add(utf8.encode(magic));
      output.add([version]);
      final cipher = _sodium.crypto.secretStream.pushChunked(
        messageStream: source.openRead().map((chunk) {
          hash.add(chunk);
          return chunk;
        }),
        key: key,
        chunkSize: chunkSize,
      );
      await for (final chunk in cipher) {
        output.add(chunk);
      }
      await output.flush();
      await output.close();
      output = null;
      hash.close();
      await temp.rename(target.path);
      return StoredBlob(
        id: id,
        fileName: fileName,
        path: '$id.bin',
        sizeBytes: size,
        sha256: digest.value.toString(),
        key: key.extractBytes(),
      );
    } catch (error, stack) {
      try {
        await output?.close();
      } catch (_) {}
      try {
        if (await temp.exists()) await temp.delete();
      } catch (_) {}
      Error.throwWithStackTrace(error, stack);
    } finally {
      key.dispose();
    }
  }

  Future<File> decryptToTemp(StoredBlob blob) async {
    final source = File(p.join(_root.path, p.basename(blob.path)));
    if (!await source.exists()) throw BlobMissingException(blob.id);
    final tempDir = _plaintextTempRoot;
    await tempDir.create(recursive: true);
    await _chmod(tempDir.path, '700');
    await _removeTempsFor(blob.id);
    if (!await _hasValidHeader(source)) throw BlobCorruptedException(blob.id);
    final extension = p.extension(blob.fileName);
    final suffix = extension.isEmpty ? '.bin' : extension;
    final output = File(
      p.join(
        tempDir.path,
        '${p.basename(blob.id)}-${DateTime.now().microsecondsSinceEpoch}$suffix',
      ),
    );
    await output.create(recursive: true);
    await _chmod(output.path, '600');
    final sink = output.openWrite();
    final digest = _DigestSink();
    final hash = sha256.startChunkedConversion(digest);
    SecureKey? key;
    try {
      key = SecureKey.fromList(_sodium, blob.key);
      final plain = _sodium.crypto.secretStream.pullChunked(
        cipherStream: source.openRead(magic.length + 1),
        key: key,
        chunkSize: chunkSize,
      );
      await for (final chunk in plain) {
        hash.add(chunk);
        sink.add(chunk);
      }
      await sink.flush();
      await sink.close();
      hash.close();
      if (digest.value.toString() != blob.sha256) {
        throw BlobCorruptedException(blob.id);
      }
      return output;
    } catch (error, stack) {
      try {
        await sink.close();
      } catch (_) {}
      try {
        if (await output.exists()) await output.delete();
      } catch (_) {}
      if (error is BlobCorruptedException) {
        Error.throwWithStackTrace(error, stack);
      }
      // Any decryption failure means the ciphertext was altered or truncated.
      Error.throwWithStackTrace(BlobCorruptedException(blob.id), stack);
    } finally {
      key?.dispose();
    }
  }

  Future<void> _removeTempsFor(String id) async {
    final dir = _plaintextTempRoot;
    if (!await dir.exists()) return;
    final prefix = '${p.basename(id)}-';
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File && p.basename(entity.path).startsWith(prefix)) {
        try {
          await entity.delete();
        } on PathNotFoundException {
          // A concurrent cleanup already removed it.
        }
      }
    }
  }

  Future<void> _chmod(String path, String mode) async {
    if (Platform.isWindows) return;
    try {
      await Process.run('chmod', [mode, path]);
    } on ProcessException {
      // The OS temp directory is already private to the user when chmod is
      // unavailable.
    }
  }

  Future<bool> _hasValidHeader(File source) async {
    final prefix = await source
        .openRead(0, magic.length + 1)
        .expand((chunk) => chunk)
        .toList();
    return prefix.length == magic.length + 1 &&
        String.fromCharCodes(prefix.take(magic.length)) == magic &&
        prefix[magic.length] == version;
  }

  Future<void> deleteFile(StoredBlob blob) => deleteById(blob.id);

  Future<void> deleteById(String id) async {
    final file = File(p.join(_root.path, '${p.basename(id)}.bin'));
    try {
      if (await file.exists()) await file.delete();
    } on PathNotFoundException {
      // A concurrent delete already removed it.
    }
  }

  Future<Set<String>> blobIdsOnDisk() async {
    if (!await _root.exists()) return {};
    final ids = <String>{};
    await for (final entity in _root.list(followLinks: false)) {
      if (entity is File && entity.path.endsWith('.bin')) {
        ids.add(p.basenameWithoutExtension(entity.path));
      }
    }
    return ids;
  }

  Future<int> usageBytes() async {
    if (!await _root.exists()) return 0;
    final excluded = {
      p.join(_root.path, 'temp'),
      _plaintextTempRoot.path,
    };
    var total = 0;
    await for (final entity in _root.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is File &&
          !entity.path.endsWith('.tmp') &&
          !excluded.any((dir) => p.isWithin(dir, entity.path))) {
        total += await entity.length();
      }
    }
    return total;
  }

  Future<void> cleanupTemp() async {
    for (final path in {p.join(_root.path, 'temp'), _plaintextTempRoot.path}) {
      final dir = Directory(path);
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          try {
            await entity.delete();
          } on PathNotFoundException {
            // A concurrent cleanup already removed it.
          }
        }
      }
    }
    if (!await _root.exists()) return;
    await for (final entity in _root.list(followLinks: false)) {
      if (entity is File && entity.path.endsWith('.tmp')) {
        try {
          await entity.delete();
        } on PathNotFoundException {
          // A concurrent cleanup already removed it.
        }
      }
    }
  }
}
