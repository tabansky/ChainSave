import 'package:chainsave/core/crypto/key_manager.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';

void main() {
  late SyncCrypto crypto;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  test('writeJoinedIdentity persists keys, space config, and cert', () async {
    final store = MemorySecretStore();
    final db = await createTestDatabase();
    final identity = SyncIdentity(
      db: db,
      keyManager: KeyManager(store: store),
      crypto: crypto,
    );
    final cert = createPeerCert(
      spaceId: 'space-1',
      deviceId: 'device-b',
      issuerDeviceId: 'device-a',
      issuerSeed: List<int>.filled(32, 8),
      signPub: List<int>.filled(32, 1),
      wrapPub: List<int>.filled(32, 2),
    );
    await identity.writeJoinedIdentity(
      spaceId: 'space-1',
      ownerSignPub: crypto.signPublicKey(List<int>.filled(32, 7)),
      deviceSignSeed: List<int>.filled(32, 3),
      deviceWrapSecret: List<int>.filled(32, 4),
      spaceHashKey: List<int>.filled(32, 5),
      spaceKeys: {0: List<int>.filled(32, 6)},
      cert: cert,
    );
    final loaded = await identity.load();
    expect(loaded!.spaceId, 'space-1');
    expect(await identity.loadCert(), isNotNull);
    expect(await store.read('chainsave.sync.space_hash_key'), isNotNull);
  });

  test('writeJoinedIdentity rejects a malformed key or epoch', () async {
    final store = MemorySecretStore();
    final db = await createTestDatabase();
    final identity = SyncIdentity(
      db: db,
      keyManager: KeyManager(store: store),
      crypto: crypto,
    );
    final cert = createPeerCert(
      spaceId: 'space-1',
      deviceId: 'device-b',
      issuerDeviceId: 'device-a',
      issuerSeed: List<int>.filled(32, 8),
      signPub: List<int>.filled(32, 1),
      wrapPub: List<int>.filled(32, 2),
    );

    Future<void> write({List<int>? seed, Map<int, List<int>>? spaceKeys}) =>
        identity.writeJoinedIdentity(
          spaceId: 'space-1',
          ownerSignPub: crypto.signPublicKey(List<int>.filled(32, 7)),
          deviceSignSeed: seed ?? List<int>.filled(32, 3),
          deviceWrapSecret: List<int>.filled(32, 4),
          spaceHashKey: List<int>.filled(32, 5),
          spaceKeys: spaceKeys ?? {0: List<int>.filled(32, 6)},
          cert: cert,
        );

    await expectLater(
      write(seed: List<int>.filled(31, 3)),
      throwsA(isA<IdentityException>()),
    );
    await expectLater(
      write(spaceKeys: {1: List<int>.filled(32, 6)}),
      throwsA(isA<IdentityException>()),
    );
  });

  test('verifyCertChain walks device-signed certs to the owner root', () {
    final ownerSeed = List<int>.filled(32, 7);
    final aSeed = List<int>.filled(32, 8);
    final bSeed = List<int>.filled(32, 9);
    final zeros = List<int>.filled(32, 0);
    final a = createPeerCert(
      spaceId: 's',
      deviceId: 'a',
      issuerDeviceId: null,
      issuerSeed: ownerSeed,
      signPub: crypto.signPublicKey(aSeed),
      wrapPub: zeros,
    );
    final b = createPeerCert(
      spaceId: 's',
      deviceId: 'b',
      issuerDeviceId: 'a',
      issuerSeed: aSeed,
      signPub: crypto.signPublicKey(bSeed),
      wrapPub: zeros,
    );
    expect(
      verifyCertChain(
        cert: b,
        ownerSignPub: crypto.signPublicKey(ownerSeed),
        roster: {'a': a},
      ),
      isTrue,
    );
    expect(
      verifyCertChain(
        cert: b,
        ownerSignPub: crypto.signPublicKey(List.filled(32, 0)),
        roster: {'a': a},
      ),
      isFalse,
    );
    expect(
      verifyCertChain(
        cert: b,
        ownerSignPub: crypto.signPublicKey(ownerSeed),
        roster: const {},
      ),
      isFalse,
    );
  });
}
