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

  test('two sides derive the same DH proof, session key and SAS', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final aProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      deviceSignPub: signPub,
      deviceWrapPub: wrapPub,
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
    );
    final bProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'target',
      deviceSignPub: signPub,
      deviceWrapPub: wrapPub,
      ownSecret: b.secretKey,
      peerPublic: a.publicKey,
    );
    final sourceProbe = pairing.openProbe(
      pairingId: 'p1',
      role: 'target',
      ownSecret: b.secretKey,
      peerPublic: a.publicKey,
      probe: aProbe,
    );
    expect(sourceProbe.deviceSignPub, signPub);
    expect(sourceProbe.deviceWrapPub, wrapPub);
    expect(
      pairing
          .openProbe(
            pairingId: 'p1',
            role: 'source',
            ownSecret: a.secretKey,
            peerPublic: b.publicKey,
            probe: bProbe,
          )
          .deviceSignPub,
      signPub,
    );

    final sourceProof = pairing.dhProof(
      pairingId: 'p1',
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
    );
    final targetProof = pairing.dhProof(
      pairingId: 'p1',
      ownSecret: b.secretKey,
      peerPublic: a.publicKey,
    );
    expect(sourceProof, targetProof);
    final sourceKey = pairing.sessionKey(
      pairingId: 'p1',
      proof: sourceProof,
      sourceEphemeralPub: a.publicKey,
      targetEphemeralPub: b.publicKey,
    );
    final targetKey = pairing.sessionKey(
      pairingId: 'p1',
      proof: targetProof,
      sourceEphemeralPub: b.publicKey,
      targetEphemeralPub: a.publicKey,
    );
    expect(sourceKey, targetKey);
    expect(
      pairing.sas(
        pairingId: 'p1',
        proof: sourceProof,
        sourceEphemeralPub: a.publicKey,
        targetEphemeralPub: b.publicKey,
      ),
      pairing.sas(
        pairingId: 'p1',
        proof: targetProof,
        sourceEphemeralPub: b.publicKey,
        targetEphemeralPub: a.publicKey,
      ),
    );
    expect(
      pairing.sas(
        pairingId: 'p1',
        proof: sourceProof,
        sourceEphemeralPub: a.publicKey,
        targetEphemeralPub: b.publicKey,
      ),
      matches(RegExp(r'^\d{3} \d{3}$')),
    );
  });

  test('an active MITM with substituted ephemeral keys is detected by SAS', () {
    final source = pairing.generateEphemeral();
    final target = pairing.generateEphemeral();
    final serverForSource = pairing.generateEphemeral();
    final serverForTarget = pairing.generateEphemeral();

    // The server replaces the peer keys each side sees with its own keys, so
    // the two sides no longer compute the same DH secret or transcript.
    final sourceProof = pairing.dhProof(
      pairingId: 'p1',
      ownSecret: source.secretKey,
      peerPublic: serverForSource.publicKey,
    );
    final targetProof = pairing.dhProof(
      pairingId: 'p1',
      ownSecret: target.secretKey,
      peerPublic: serverForTarget.publicKey,
    );

    expect(
      pairing.sas(
        pairingId: 'p1',
        proof: sourceProof,
        sourceEphemeralPub: source.publicKey,
        targetEphemeralPub: serverForSource.publicKey,
      ),
      isNot(
        pairing.sas(
          pairingId: 'p1',
          proof: targetProof,
          sourceEphemeralPub: serverForTarget.publicKey,
          targetEphemeralPub: target.publicKey,
        ),
      ),
    );
    expect(
      pairing.sessionKey(
        pairingId: 'p1',
        proof: sourceProof,
        sourceEphemeralPub: source.publicKey,
        targetEphemeralPub: serverForSource.publicKey,
      ),
      isNot(
        pairing.sessionKey(
          pairingId: 'p1',
          proof: targetProof,
          sourceEphemeralPub: serverForTarget.publicKey,
          targetEphemeralPub: target.publicKey,
        ),
      ),
    );
  });

  test('the same proof with different transcripts changes key and SAS', () {
    // This is the correlated-substitution case: the server can force both
    // proofs to match, but the transcript each side holds still differs.
    final proof = List<int>.generate(48, (i) => i);
    final a = List<int>.generate(32, (i) => i);
    final b = List<int>.generate(32, (i) => i + 32);
    final c = List<int>.generate(32, (i) => i + 64);

    expect(
      pairing.sessionKey(
        pairingId: 'p1',
        proof: proof,
        sourceEphemeralPub: a,
        targetEphemeralPub: b,
      ),
      isNot(
        pairing.sessionKey(
          pairingId: 'p1',
          proof: proof,
          sourceEphemeralPub: a,
          targetEphemeralPub: c,
        ),
      ),
    );
    expect(
      pairing.sas(
        pairingId: 'p1',
        proof: proof,
        sourceEphemeralPub: a,
        targetEphemeralPub: b,
      ),
      isNot(
        pairing.sas(
          pairingId: 'p1',
          proof: proof,
          sourceEphemeralPub: a,
          targetEphemeralPub: c,
        ),
      ),
    );
  });

  test('a substituted probe does not decrypt', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final aProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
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
    final proof = List<int>.generate(48, (i) => i);
    final sourcePub = List<int>.generate(32, (i) => i);
    final targetPub = List<int>.generate(32, (i) => i + 32);
    final key = pairing.sessionKey(
      pairingId: 'p1',
      proof: proof,
      sourceEphemeralPub: sourcePub,
      targetEphemeralPub: targetPub,
    );
    expect(key, hasLength(32));
    expect(
      pairing.sessionKey(
        pairingId: 'p2',
        proof: proof,
        sourceEphemeralPub: sourcePub,
        targetEphemeralPub: targetPub,
      ),
      isNot(key),
    );
    expect(
      pairing.sas(
        pairingId: 'p1',
        proof: proof,
        sourceEphemeralPub: sourcePub,
        targetEphemeralPub: targetPub,
      ),
      isNot(
        pairing.sas(
          pairingId: 'p2',
          proof: proof,
          sourceEphemeralPub: sourcePub,
          targetEphemeralPub: targetPub,
        ),
      ),
    );
  });

  test('session key and SAS reject a malformed proof', () {
    final sourcePub = List<int>.generate(32, (i) => i);
    final targetPub = List<int>.generate(32, (i) => i + 32);
    for (final proof in [List<int>.filled(47, 0), List<int>.filled(49, 0)]) {
      expect(
        () => pairing.sessionKey(
          pairingId: 'p1',
          proof: proof,
          sourceEphemeralPub: sourcePub,
          targetEphemeralPub: targetPub,
        ),
        throwsA(isA<PairingCryptoException>()),
      );
      expect(
        () => pairing.sas(
          pairingId: 'p1',
          proof: proof,
          sourceEphemeralPub: sourcePub,
          targetEphemeralPub: targetPub,
        ),
        throwsA(isA<PairingCryptoException>()),
      );
    }
  });

  test('session key and SAS match the protocol vectors', () {
    final proof = List<int>.generate(48, (i) => i);
    final sourcePub = List<int>.generate(32, (i) => i);
    final targetPub = List<int>.generate(32, (i) => i + 32);
    expect(
      pairing
          .sessionKey(
            pairingId: 'p1',
            proof: proof,
            sourceEphemeralPub: sourcePub,
            targetEphemeralPub: targetPub,
          )
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join(),
      '021e4aaa7cc6444bbbfcce75b6eb36bf02ad15779620be5e8cb83aa4f60c89f0',
    );
    expect(
      pairing.sas(
        pairingId: 'p1',
        proof: proof,
        sourceEphemeralPub: sourcePub,
        targetEphemeralPub: targetPub,
      ),
      '915 123',
    );
  });

  test('probing with a fixed nonce is deterministic', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final nonce = List<int>.generate(24, (i) => i + 1);
    Uint8List probe() => pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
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

  test('the probe plaintext carries the device keys', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final probe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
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
      '${signPub.map((x) => x.toRadixString(16).padLeft(2, '0')).join()}\n'
      '${wrapPub.map((x) => x.toRadixString(16).padLeft(2, '0')).join()}',
    );
  });
}
