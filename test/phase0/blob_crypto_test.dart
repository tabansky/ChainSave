import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

const _chunkSize = 64 * 1024;

Future<Uint8List> _encrypt(Sodium sodium, SecureKey key, Uint8List plain) async {
  final chunks = await sodium.crypto.secretStream
      .pushChunked(
        messageStream: Stream.value(plain),
        key: key,
        chunkSize: _chunkSize,
      )
      .toList();
  return Uint8List.fromList(chunks.expand((c) => c).toList());
}

Future<Uint8List> _decrypt(Sodium sodium, SecureKey key, Uint8List cipher) async {
  final chunks = await sodium.crypto.secretStream
      .pullChunked(
        cipherStream: Stream.value(cipher),
        key: key,
        chunkSize: _chunkSize,
      )
      .toList();
  return Uint8List.fromList(chunks.expand((c) => c).toList());
}

void main() {
  late Sodium sodium;

  setUpAll(() async => sodium = await SodiumInit.init());

  test('secretstream file round-trip and tamper detection', () async {
    final key = sodium.crypto.secretStream.keygen();
    final plain = Uint8List.fromList(
      List<int>.generate(300000, (i) => (i * 31) % 256),
    );
    final cipher = await _encrypt(sodium, key, plain);

    final dir = Directory.systemTemp.createTempSync('phase0_blob_');
    addTearDown(() => dir.deleteSync(recursive: true));

    final file = File('${dir.path}/blob.bin')..writeAsBytesSync(cipher);
    final decrypted = await _decrypt(sodium, key, file.readAsBytesSync());

    expect(decrypted, plain);
    expect(sha256.convert(decrypted), sha256.convert(plain));

    final tampered = Uint8List.fromList(cipher);
    tampered[tampered.length ~/ 2] ^= 0xff;
    await expectLater(_decrypt(sodium, key, tampered), throwsA(anything));
  });
}
