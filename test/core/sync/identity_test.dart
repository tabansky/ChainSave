import 'dart:convert';

import 'package:favourites/core/crypto/key_manager.dart';
import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/sync/identity.dart';
import 'package:favourites/core/sync/sync_crypto.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late MemorySecretStore store;
  late KeyManager keyManager;
  late SyncCrypto crypto;
  late SyncIdentity identity;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  setUp(() async {
    db = await createTestDatabase();
    store = MemorySecretStore();
    keyManager = KeyManager(store: store);
    identity = SyncIdentity(db: db, keyManager: keyManager, crypto: crypto);
  });

  test('begin, confirm and backfill existing data', () async {
    final artifacts = await identity.beginEnable();
    expect(artifacts.recoverySecret, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(await store.read('favourites.sync.space_hash_key'), isNotNull);
    expect(await store.read('favourites.sync.space_key.0'), isNotNull);
    expect(await store.read('favourites.sync.device_sign_seed'), isNotNull);
    expect(await store.read('favourites.sync.device_wrap_secret'), isNotNull);
    expect(await identity.load(), isNull); // unconfirmed
    await identity.confirmEnable();
    final state = await identity.load();
    expect(state, isNotNull);
    expect(state!.ownerSignPub, hasLength(32));
    expect(await db.select(db.recoveryBundles).get(), hasLength(1));
    expect(await db.select(db.keyEnvelopes).get(), hasLength(1));
    expect(await db.select(db.devicesCache).get(), hasLength(1));
    final dirty = await db.select(db.syncDirty).get();
    expect(dirty.map((d) => d.entityType), containsAll(['chat']));
  });

  test('recovery bundle decrypts only with the issued secret', () async {
    final artifacts = await identity.beginEnable();
    final bundle = decryptRecoveryBundle(
      recoverySecret: artifacts.recoverySecret!,
      ciphertext: artifacts.recoveryBundleCiphertext,
      crypto: crypto,
    );
    expect(bundle.spaceHashKey, artifacts.identity.spaceHashKey);
    expect(bundle.ownerSignSeed, hasLength(32));
    expect(
      () => decryptRecoveryBundle(
        recoverySecret: '00' * 32,
        ciphertext: artifacts.recoveryBundleCiphertext,
        crypto: crypto,
      ),
      throwsA(isA<RecoverySecretWrong>()),
    );
  });

  test('unconfirmed setup rolls back on the next begin', () async {
    final old = await identity.beginEnable();
    final next = await SyncIdentity(
      db: db,
      keyManager: keyManager,
      crypto: crypto,
    ).beginEnable();
    expect(next.recoverySecret, isNot(old.recoverySecret));
    expect(
      () => decryptRecoveryBundle(
        recoverySecret: old.recoverySecret!,
        ciphertext: next.recoveryBundleCiphertext,
        crypto: crypto,
      ),
      throwsA(isA<RecoverySecretWrong>()),
    );
  });

  test('confirm without begin throws SetupNotStarted', () async {
    await expectLater(
      identity.confirmEnable(),
      throwsA(isA<SetupNotStarted>()),
    );
  });

  test('partial key state without a pending marker is inconsistent', () async {
    await store.write('favourites.sync.space_hash_key', '00' * 32);
    await expectLater(identity.load(), throwsA(isA<InconsistentIdentity>()));
  });

  test('cert and envelope verify', () async {
    final artifacts = await identity.beginEnable();
    expect(
      verifyDeviceCert(
        artifacts.cert,
        crypto: crypto,
        issuerPublicKey: artifacts.identity.ownerSignPub,
      ),
      isTrue,
    );
    expect(
      () => upsertTrustedDevice(
        db,
        artifacts.cert,
        crypto: crypto,
        issuerPublicKey: const [1, 2, 3],
      ),
      throwsA(isA<IdentityException>()),
    );
    final envelope = await db.select(db.keyEnvelopes).getSingle();
    final opened = crypto.openSealed(
      publicKey: artifacts.cert.wrapPub,
      secretKey: artifacts.identity.deviceWrapSecret,
      ciphertext: envelope.envelope,
    );
    expect(utf8.decode(opened), contains('psm/v1/key-envelope'));
  });

  test('abortEnable removes keys and artifacts of a pending setup', () async {
    await identity.beginEnable();
    await identity.abortEnable();
    expect(await identity.load(), isNull);
    expect(await store.read('favourites.sync.space_hash_key'), isNull);
    expect(await store.read('favourites.sync.pending_enable'), isNull);
    expect(await db.select(db.recoveryBundles).get(), isEmpty);
    expect(await db.select(db.devicesCache).get(), isEmpty);
  });

  test('abortEnable is a no-op when nothing is pending', () async {
    await identity.abortEnable();
    expect(await identity.load(), isNull);
  });

  test('markAllDirty queues existing chats, items and attachments', () async {
    final chat = await ChatRepository(db, HlcClock(deviceId: 'd')).create('Dev');
    await ItemRepository(db, HlcClock(deviceId: 'd')).add(
      chatId: chat.id,
      text: 'x',
    );
    await identity.beginEnable();
    await identity.markAllDirty();
    final dirty = await db.select(db.syncDirty).get();
    expect(dirty.map((r) => r.entityType), containsAll(['chat', 'item']));
  });
}
