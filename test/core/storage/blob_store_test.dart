import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:favourites/core/settings/storage_limits.dart';
import 'package:favourites/core/storage/blob_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

void main() {
  late Sodium sodium;
  late Directory root;
  late Directory sources;
  late Directory temps;

  setUpAll(() async => sodium = await SodiumInit.init());
  setUp(() {
    root = Directory.systemTemp.createTempSync('fav_blobs_');
    sources = Directory.systemTemp.createTempSync('fav_blob_sources_');
    temps = Directory.systemTemp.createTempSync('fav_blob_temps_');
  });
  tearDown(() {
    root.deleteSync(recursive: true);
    sources.deleteSync(recursive: true);
    temps.deleteSync(recursive: true);
  });

  BlobStore store([StorageLimits limits = const StorageLimits()]) =>
      BlobStore(root: root, tempRoot: temps, limits: limits, sodium: sodium);

  test('round-trips a file and verifies the hash', () async {
    final source = File('${sources.path}/source.bin')
      ..writeAsBytesSync(List<int>.generate(200000, (i) => (i * 31) % 256));
    final blob = await store().importFile(
      source: source,
      fileName: 'source.bin',
    );
    expect(blob.sha256, hasLength(64));
    expect(blob.sha256, sha256.convert(source.readAsBytesSync()).toString());
    expect(
      File('${root.path}/${blob.path}').readAsBytesSync().take(4),
      utf8.encode('FAV1'),
    );
    final opened = await store().decryptToTemp(blob);
    expect(opened.readAsBytesSync(), source.readAsBytesSync());
  });

  test('round-trips an empty file', () async {
    final source = File('${sources.path}/empty.bin')..writeAsBytesSync([]);
    final blob = await store().importFile(
      source: source,
      fileName: 'empty.bin',
    );
    expect(blob.sizeBytes, 0);
    final opened = await store().decryptToTemp(blob);
    expect(opened.readAsBytesSync(), isEmpty);
  });

  test('tampered blob fails and leaves no plaintext temp', () async {
    final source = File('${sources.path}/source.bin')
      ..writeAsBytesSync([1, 2, 3, 4, 5]);
    final blob = await store().importFile(
      source: source,
      fileName: 'source.bin',
    );
    final file = File('${root.path}/${blob.path}');
    final bytes = file.readAsBytesSync();
    bytes[bytes.length - 1] ^= 0xff;
    file.writeAsBytesSync(bytes);
    await expectLater(
      store().decryptToTemp(blob),
      throwsA(isA<BlobCorruptedException>()),
    );
    expect(
      Directory(root.path)
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.tmp')),
      isEmpty,
    );
    expect(temps.listSync(), isEmpty);
  });

  test('a crafted path cannot read outside the blob root', () async {
    final source = File('${sources.path}/secret.bin')
      ..writeAsBytesSync([7, 8, 9]);
    final blob = await store().importFile(
      source: source,
      fileName: 'secret.bin',
    );
    final name = 'fav_escape_${DateTime.now().microsecondsSinceEpoch}.bin';
    final outside = File('${root.parent.path}/$name')
      ..writeAsBytesSync(File('${root.path}/${blob.path}').readAsBytesSync());
    addTearDown(() {
      if (outside.existsSync()) outside.deleteSync();
    });
    final crafted = StoredBlob(
      id: 'crafted',
      fileName: blob.fileName,
      path: '../$name',
      sizeBytes: blob.sizeBytes,
      sha256: blob.sha256,
      key: blob.key,
    );
    await expectLater(
      store().decryptToTemp(crafted),
      throwsA(isA<BlobMissingException>()),
    );
    expect(outside.existsSync(), isTrue);
  });

  test('rejects a blob with a bad magic or version', () async {
    final source = File('${sources.path}/source.bin')
      ..writeAsBytesSync([1, 2, 3, 4, 5]);
    final blob = await store().importFile(
      source: source,
      fileName: 'source.bin',
    );
    final file = File('${root.path}/${blob.path}');
    final bytes = file.readAsBytesSync();
    bytes[3] ^= 0xff;
    file.writeAsBytesSync(bytes);
    await expectLater(
      store().decryptToTemp(blob),
      throwsA(isA<BlobCorruptedException>()),
    );
  });

  test('reports missing blobs and deletes stored files', () async {
    final source = File('${sources.path}/gone.bin')
      ..writeAsBytesSync([1, 2, 3]);
    final blob = await store().importFile(source: source, fileName: 'gone.bin');
    expect(await store().usageBytes(), greaterThan(0));
    await store().deleteFile(blob);
    expect(await store().usageBytes(), 0);
    await expectLater(
      store().decryptToTemp(blob),
      throwsA(isA<BlobMissingException>()),
    );
  });

  test('rejects files above maxFileBytes and storage full', () async {
    final source = File('${sources.path}/big.bin')
      ..writeAsBytesSync(List.filled(11, 7));
    await expectLater(
      store(const StorageLimits(maxFileBytes: 10))
          .importFile(source: source, fileName: 'big.bin'),
      throwsA(isA<BlobTooLargeException>()),
    );
    await expectLater(
      store(const StorageLimits(maxStorageBytes: 10))
          .importFile(source: source, fileName: 'big.bin'),
      throwsA(isA<StorageLimitException>()),
    );
  });

  test('removes interrupted .tmp files and decrypted temps', () async {
    File('${root.path}/left.tmp').writeAsBytesSync([1]);
    File('${temps.path}/leftover.txt').writeAsBytesSync([2]);
    await store().cleanupTemp();
    expect(File('${root.path}/left.tmp').existsSync(), isFalse);
    expect(temps.listSync(), isEmpty);
  });

  test('removes an older temp for the same blob before decrypting', () async {
    final source = File('${sources.path}/note.txt')
      ..writeAsStringSync('fresh');
    final blob = await store().importFile(source: source, fileName: 'note.txt');
    final stale = File('${temps.path}/${blob.id}-1.txt')
      ..writeAsStringSync('stale');

    final opened = await store().decryptToTemp(blob);

    expect(stale.existsSync(), isFalse);
    expect(opened.readAsStringSync(), 'fresh');
  });

  test('decrypted temp keeps the extension and does not count as usage', () async {
    final source = File('${sources.path}/photo.png')
      ..writeAsBytesSync([1, 2, 3]);
    final blob = await store().importFile(source: source, fileName: 'photo.png');
    final storedBytes = await store().usageBytes();

    final opened = await store().decryptToTemp(blob);

    expect(opened.path, endsWith('.png'));
    expect(opened.readAsBytesSync(), [1, 2, 3]);
    expect(await store().usageBytes(), storedBytes);

    await store().cleanupTemp();
    expect(opened.existsSync(), isFalse);
  });
}
