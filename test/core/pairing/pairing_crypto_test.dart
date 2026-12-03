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
    expect(
      pairing.sessionKey(pairingId: 'p1', proof: sourceProof),
      pairing.sessionKey(pairingId: 'p1', proof: targetProof),
    );
    expect(
      pairing.sas(pairingId: 'p1', proof: sourceProof),
      pairing.sas(pairingId: 'p1', proof: targetProof),
    );
    expect(
      pairing.sas(pairingId: 'p1', proof: sourceProof),
      matches(RegExp(r'^\d{3} \d{3}$')),
    );
  });

  test('an active MITM with substituted ephemeral keys fails closed', () {
    final source = pairing.generateEphemeral();
    final target = pairing.generateEphemeral();
    final serverForSource = pairing.generateEphemeral();
    final serverForTarget = pairing.generateEphemeral();

    // The server replaces the peer keys each side sees with its own keys, so
    // the two sides no longer compute the same DH secret.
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
      pairing.sas(pairingId: 'p1', proof: sourceProof),
      isNot(pairing.sas(pairingId: 'p1', proof: targetProof)),
    );
    expect(
      pairing.sessionKey(pairingId: 'p1', proof: sourceProof),
      isNot(pairing.sessionKey(pairingId: 'p1', proof: targetProof)),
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
    final key = pairing.sessionKey(pairingId: 'p1', proof: proof);
    expect(key, hasLength(32));
    expect(pairing.sessionKey(pairingId: 'p2', proof: proof), isNot(key));
    expect(
      pairing.sas(pairingId: 'p1', proof: proof),
      isNot(pairing.sas(pairingId: 'p2', proof: proof)),
    );
  });

  test('session key and SAS match the protocol vectors', () {
    final proof = List<int>.generate(48, (i) => i);
    expect(
      pairing
          .sessionKey(pairingId: 'p1', proof: proof)
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join(),
      'ebc3efa07cf4ce103803e41e093e202c83a47d0af3b26fb262c5249c63bc77bb',
    );
    expect(pairing.sas(pairingId: 'p1', proof: proof), '261 971');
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
