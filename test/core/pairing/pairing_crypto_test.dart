import 'dart:convert';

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

  test('two sides derive the same session key and SAS', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final aProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
    );
    final bProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'target',
      ownSecret: b.secretKey,
      peerPublic: a.publicKey,
    );
    expect(
      pairing.openProbe(
        pairingId: 'p1',
        role: 'target',
        ownSecret: b.secretKey,
        peerPublic: a.publicKey,
        probe: aProbe,
      ),
      utf8.encode('psm/v1/pairing-probe\nsource\np1'),
    );
    expect(
      pairing.sessionKey(
        pairingId: 'p1',
        sourceProbe: aProbe,
        targetProbe: bProbe,
      ),
      pairing.sessionKey(
        pairingId: 'p1',
        sourceProbe: aProbe,
        targetProbe: bProbe,
      ),
    );
    expect(
      pairing.sas(pairingId: 'p1', sourceProbe: aProbe, targetProbe: bProbe),
      matches(RegExp(r'^\d{3} \d{3}$')),
    );
  });

  test('a substituted probe does not decrypt', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final aProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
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
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final aProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
    );
    final bProbe = pairing.makeProbe(
      pairingId: 'p1',
      role: 'target',
      ownSecret: b.secretKey,
      peerPublic: a.publicKey,
    );
    final key = pairing.sessionKey(
      pairingId: 'p1',
      sourceProbe: aProbe,
      targetProbe: bProbe,
    );
    expect(key, hasLength(32));
    expect(
      pairing.sessionKey(
        pairingId: 'p2',
        sourceProbe: aProbe,
        targetProbe: bProbe,
      ),
      isNot(key),
    );
    expect(
      pairing.sas(pairingId: 'p1', sourceProbe: aProbe, targetProbe: bProbe),
      isNot(
        pairing.sas(pairingId: 'p2', sourceProbe: aProbe, targetProbe: bProbe),
      ),
    );
  });

  test('session key and SAS match the protocol vectors', () {
    expect(
      pairing
          .sessionKey(
            pairingId: 'p1',
            sourceProbe: const [1, 2, 3],
            targetProbe: const [4, 5, 6],
          )
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join(),
      '91dc32ff9f887e352c164094587469f91f544f4ac9e597579a6c057e31256d80',
    );
    expect(
      pairing.sas(
        pairingId: 'p1',
        sourceProbe: const [1, 2, 3],
        targetProbe: const [4, 5, 6],
      ),
      '063 657',
    );
  });

  test('probing with a fixed nonce is deterministic', () {
    final a = pairing.generateEphemeral();
    final b = pairing.generateEphemeral();
    final nonce = List<int>.generate(24, (i) => i + 1);
    final first = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
      nonce: nonce,
    );
    final second = pairing.makeProbe(
      pairingId: 'p1',
      role: 'source',
      ownSecret: a.secretKey,
      peerPublic: b.publicKey,
      nonce: nonce,
    );
    expect(first.sublist(0, 24), nonce);
    expect(first, second);
  });
}
