import 'dart:convert';
import 'dart:typed_data';

import 'package:chainsave/core/pairing/pairing_crypto.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

void main() {
  late SyncCrypto crypto;
  late PairingCrypto pairing;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
    pairing = PairingCrypto(crypto);
  });

  final signPub = List<int>.generate(32, (i) => i + 1);
  final wrapPub = List<int>.generate(32, (i) => i + 65);

  test('two sides derive the same session key and SAS', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final sourceSeed = List<int>.generate(32, (i) => i);
    final targetSeed = List<int>.generate(32, (i) => i + 32);
    final aProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      seed: sourceSeed,
      deviceSignPub: signPub,
      deviceWrapPub: wrapPub,
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
    );
    final bProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'target',
      seed: targetSeed,
      deviceSignPub: signPub,
      deviceWrapPub: wrapPub,
      ownSecret: b.secretKey,
      peerPublic: a.publicKey,
    );
    final opened = pairing.openProbe(
      pairingId: 'p1',
      role: 'target',
      ownSecret: b.secretKey,
      peerPublic: a.publicKey,
      probe: aProbe,
    );
    expect(opened.seed, sourceSeed);
    expect(opened.deviceSignPub, signPub);
    expect(opened.deviceWrapPub, wrapPub);
    expect(
      pairing.sessionKey(
        pairingId: 'p1',
        sourceSeed: sourceSeed,
        targetSeed: targetSeed,
      ),
      pairing.sessionKey(
        pairingId: 'p1',
        sourceSeed: sourceSeed,
        targetSeed: targetSeed,
      ),
    );
    expect(
      pairing.sas(
        pairingId: 'p1',
        sourceSeed: sourceSeed,
        targetSeed: targetSeed,
      ),
      matches(RegExp(r'^\d{3} \d{3}$')),
    );
    // Both sides open the other probe and derive the same values.
    expect(
      pairing
          .openProbe(
            pairingId: 'p1',
            role: 'source',
            ownSecret: a.secretKey,
            peerPublic: b.publicKey,
            probe: bProbe,
          )
          .seed,
      targetSeed,
    );
  });

  test('a substituted probe does not decrypt', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final aProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      seed: List<int>.filled(32, 1),
      deviceSignPub: signPub,
      deviceWrapPub: wrapPub,
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
    );
    expect(
      () => pairing.openProbe(
        pairingId: 'p2',
        role: 'target',
        ownSecret: b.secretKey,
        peerPublic: a.publicKey,
        probe: aProbe,
      ),
      throwsA(isA<PairingCryptoException>()),
    );
  });

  test('a probe for another role is rejected', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final aProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      seed: List<int>.filled(32, 1),
      deviceSignPub: signPub,
      deviceWrapPub: wrapPub,
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
    );
    expect(
      () => pairing.openProbe(
        pairingId: 'p1',
        role: 'source',
        ownSecret: a.secretKey,
        peerPublic: b.publicKey,
        probe: aProbe,
      ),
      throwsA(isA<PairingCryptoException>()),
    );
  });

  test('session key is 32 bytes and bound to the pairing id', () {
    final sourceSeed = List<int>.generate(32, (i) => i);
    final targetSeed = List<int>.generate(32, (i) => i + 32);
    final key = pairing.sessionKey(
      pairingId: 'p1',
      sourceSeed: sourceSeed,
      targetSeed: targetSeed,
    );
    expect(key, hasLength(32));
    expect(
      pairing.sessionKey(
        pairingId: 'p2',
        sourceSeed: sourceSeed,
        targetSeed: targetSeed,
      ),
      isNot(key),
    );
    expect(
      pairing.sas(
        pairingId: 'p1',
        sourceSeed: sourceSeed,
        targetSeed: targetSeed,
      ),
      isNot(
        pairing.sas(
          pairingId: 'p2',
          sourceSeed: sourceSeed,
          targetSeed: targetSeed,
        ),
      ),
    );
  });

  test('session key and SAS match the protocol vectors', () {
    final sourceSeed = List<int>.generate(32, (i) => i);
    final targetSeed = List<int>.generate(32, (i) => i + 32);
    expect(
      pairing
          .sessionKey(
            pairingId: 'p1',
            sourceSeed: sourceSeed,
            targetSeed: targetSeed,
          )
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join(),
      'c6578197f9b5ebed64701d85a36baaca2810a69230dd61a601c3e8ff83f52a2d',
    );
    expect(
      pairing.sas(
        pairingId: 'p1',
        sourceSeed: sourceSeed,
        targetSeed: targetSeed,
      ),
      '613 264',
    );
  });

  test('probing with a fixed nonce is deterministic', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final nonce = List<int>.generate(24, (i) => i + 1);
    Uint8List probe() => pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      seed: List<int>.filled(32, 1),
      deviceSignPub: signPub,
      deviceWrapPub: wrapPub,
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
      nonce: nonce,
    );
    final first = probe();
    final second = probe();
    expect(first.sublist(0, 24), nonce);
    expect(first, second);
  });

  test('the probe plaintext carries the seed and device keys', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final seed = List<int>.filled(32, 9);
    final probe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      seed: seed,
      deviceSignPub: signPub,
      deviceWrapPub: wrapPub,
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
    );
    final plaintext = utf8.decode(
      crypto.boxOpenEasy(
        cipherText: probe.sublist(24),
        nonce: probe.sublist(0, 24),
        publicKey: a.publicKey,
        secretKey: b.secretKey,
      ),
    );
    expect(
      plaintext,
      'psm/v1/pairing-probe\nsource\np1\n'
      '${seed.map((x) => x.toRadixString(16).padLeft(2, '0')).join()}\n'
      '${signPub.map((x) => x.toRadixString(16).padLeft(2, '0')).join()}\n'
      '${wrapPub.map((x) => x.toRadixString(16).padLeft(2, '0')).join()}',
    );
  });
}
