import 'dart:convert';
import 'dart:typed_data';

import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

void main() {
  late SyncCrypto crypto;
  final master = List<int>.generate(32, (i) => i);
  final key = List<int>.filled(32, 7);
  final seed = List<int>.generate(32, (i) => (i * 3) % 256);

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  test('derives different subkeys per context', () {
    final a = crypto.deriveSubkey(
      masterKey: master,
      context: SyncCrypto.entityContext,
    );
    final b = crypto.deriveSubkey(
      masterKey: master,
      context: SyncCrypto.manifestContext,
    );
    expect(a, hasLength(32));
    expect(a, isNot(b));
  });

  test('rejects a master key that is not 32 bytes', () {
    expect(
      () => crypto.deriveSubkey(
        masterKey: const [1, 2],
        context: SyncCrypto.entityContext,
      ),
      throwsA(isA<SyncCryptoException>()),
    );
  });

  test('seal/open round-trips and rejects tampering or the wrong domain', () {
    final sealed = crypto.seal(
      key: key,
      plaintext: utf8.encode('Привет 👋'),
      domain: SyncCrypto.entityDomain('item'),
    );
    expect(
      utf8.decode(
        crypto.open(
          key: key,
          sealed: sealed,
          domain: SyncCrypto.entityDomain('item'),
        ),
      ),
      'Привет 👋',
    );
    expect(
      () => crypto.open(
        key: key,
        sealed: sealed,
        domain: SyncCrypto.entityDomain('chat'),
      ),
      throwsA(isA<SyncCryptoException>()),
    );
    final bad = Uint8List.fromList(sealed)..[sealed.length - 1] ^= 0xff;
    expect(
      () => crypto.open(
        key: key,
        sealed: bad,
        domain: SyncCrypto.entityDomain('item'),
      ),
      throwsA(isA<SyncCryptoException>()),
    );
  });

  test('open rejects a truncated sealed payload', () {
    expect(
      () => crypto.open(
        key: key,
        sealed: const [1, 2, 3],
        domain: SyncCrypto.changeSetDomain,
      ),
      throwsA(isA<SyncCryptoException>()),
    );
  });

  test('sign/verify and sealed box round-trip', () {
    final publicKey = crypto.signPublicKey(seed);
    final signature = crypto.sign(seed: seed, message: utf8.encode('m'));
    expect(
      crypto.verify(
        publicKey: publicKey,
        message: utf8.encode('m'),
        signature: signature,
      ),
      isTrue,
    );
    expect(
      crypto.verify(
        publicKey: publicKey,
        message: utf8.encode('x'),
        signature: signature,
      ),
      isFalse,
    );

    final pair = crypto.generateWrapKeyPair();
    final sealed = crypto.sealTo(
      publicKey: pair.publicKey,
      message: utf8.encode('k'),
    );
    expect(
      crypto.openSealed(
        publicKey: pair.publicKey,
        secretKey: pair.secretKey,
        ciphertext: sealed,
      ),
      utf8.encode('k'),
    );
  });

  test('boxEasy/boxOpenEasy round-trips and rejects tampering', () {
    final a = crypto.generateWrapKeyPair();
    final b = crypto.generateWrapKeyPair();
    final nonce = List<int>.generate(24, (i) => i);
    final cipherText = crypto.boxEasy(
      message: utf8.encode('hello'),
      nonce: nonce,
      publicKey: b.publicKey,
      secretKey: a.secretKey,
    );
    expect(
      crypto.boxOpenEasy(
        cipherText: cipherText,
        nonce: nonce,
        publicKey: a.publicKey,
        secretKey: b.secretKey,
      ),
      utf8.encode('hello'),
    );
    final bad = Uint8List.fromList(cipherText)..[0] ^= 0xff;
    expect(
      () => crypto.boxOpenEasy(
        cipherText: bad,
        nonce: nonce,
        publicKey: a.publicKey,
        secretKey: b.secretKey,
      ),
      throwsA(isA<SyncCryptoException>()),
    );
  });

  test('openSealed rejects tampered ciphertext', () {
    final pair = crypto.generateWrapKeyPair();
    final sealed = crypto.sealTo(
      publicKey: pair.publicKey,
      message: utf8.encode('k'),
    );
    final bad = Uint8List.fromList(sealed)..[sealed.length - 1] ^= 0xff;
    expect(
      () => crypto.openSealed(
        publicKey: pair.publicKey,
        secretKey: pair.secretKey,
        ciphertext: bad,
      ),
      throwsA(isA<SyncCryptoException>()),
    );
  });
}
