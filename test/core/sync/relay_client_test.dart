import 'package:favourites/core/sync/change_set.dart';
import 'package:favourites/core/sync/identity.dart';
import 'package:favourites/core/sync/manifest.dart';
import 'package:favourites/core/sync/relay_client.dart';
import 'package:favourites/core/sync/sync_crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

import '../../support/fake_relay_server.dart';

void main() {
  late SyncCrypto crypto;
  late FakeRelayServer relay;
  late IdentityState identityA;
  late IdentityState identityB;
  late HttpRelayClient client;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  setUp(() async {
    relay = FakeRelayServer(crypto: crypto);
    await relay.start();
    identityA = _identity('device-a', 7);
    identityB = _identity('device-b', 8);
    relay.registerDevice(
      identityA.deviceId,
      crypto.signPublicKey(identityA.deviceSignSeed),
    );
    relay.registerDevice(
      identityB.deviceId,
      crypto.signPublicKey(identityB.deviceSignSeed),
    );
    client = HttpRelayClient(
      baseUrl: relay.baseUri,
      identity: identityA,
      crypto: crypto,
    );
  });

  tearDown(() => relay.close());

  test('normalizeRelayUrl accepts https and loopback http', () {
    expect(
      normalizeRelayUrl('https://relay.example/'),
      'https://relay.example',
    );
    expect(normalizeRelayUrl('http://127.0.0.1:8080'), 'http://127.0.0.1:8080');
    expect(
      normalizeRelayUrl('http://localhost:8080/'),
      'http://localhost:8080',
    );
    expect(normalizeRelayUrl('http://relay.example'), isNull);
    expect(normalizeRelayUrl('ftp://relay.example'), isNull);
    expect(normalizeRelayUrl('relay.example'), isNull);
  });

  test('normalizeRelayUrl keeps a base path and rejects credentials', () {
    expect(
      normalizeRelayUrl(' https://relay.example/base/ '),
      'https://relay.example/base',
    );
    expect(normalizeRelayUrl('http://[::1]:8080/'), 'http://[::1]:8080');
    expect(normalizeRelayUrl('https://user@relay.example'), isNull);
    expect(normalizeRelayUrl('https://relay.example/?x=1'), isNull);
    expect(normalizeRelayUrl('https://relay.example/#frag'), isNull);
  });

  test('push, pull, ack and heads round-trip through the relay', () async {
    final changeSet = _changeSet();

    expect(await client.push(changeSet), 1);
    expect(await client.push(changeSet), 1);

    final pulled = await client.pull(since: 0);
    expect(pulled, hasLength(1));
    expect(pulled.single.seq, 1);
    expect(pulled.single.changeSet.changeId, 'change-1');
    expect(pulled.single.changeSet.newStateHash, 'hash-1');
    expect(pulled.single.changeSet.signature, changeSet.signature);

    expect(await client.pull(since: 1), isEmpty);

    await client.ack(1);

    final head = await client.heads();
    expect(head.seq, 1);
    expect(head.stateHash, 'hash-1');
    expect(head.epoch, 0);
    expect(head.schemaVersion, syncSchemaVersion);
  });

  test('HTTP failures map to typed exceptions', () async {
    final cases = <(int, Matcher)>[
      (507, isA<RelayQuotaExceeded>()),
      (426, isA<RelayUpdateRequired>()),
      (401, isA<RelayAuthRejected>()),
      (409, isA<RelaySnapshotRequired>()),
      (413, isA<RelayPayloadTooLarge>()),
      (500, isA<RelayProtocolError>()),
    ];
    for (final (status, matcher) in cases) {
      relay.failNextWith(status);
      await expectLater(client.heads(), throwsA(matcher), reason: '$status');
    }
  });

  test('a stopped server maps to RelayUnavailable', () async {
    final stopped = FakeRelayServer(crypto: crypto);
    await stopped.start();
    final stoppedClient = HttpRelayClient(
      baseUrl: stopped.baseUri,
      identity: identityA,
      crypto: crypto,
    );
    await stopped.close();

    await expectLater(stoppedClient.heads(), throwsA(isA<RelayUnavailable>()));
  });

  test('an unregistered device is rejected', () async {
    final stranger = _identity('device-c', 9);
    final strangerClient = HttpRelayClient(
      baseUrl: relay.baseUri,
      identity: stranger,
      crypto: crypto,
    );

    await expectLater(
      strangerClient.heads(),
      throwsA(isA<RelayAuthRejected>()),
    );
  });
}

IdentityState _identity(String deviceId, int seedByte) => IdentityState(
  spaceId: 'space-1',
  epoch: 0,
  deviceId: deviceId,
  deviceSignSeed: List.filled(32, seedByte),
  deviceWrapSecret: List.filled(32, seedByte + 1),
  spaceHashKey: List.filled(32, seedByte + 2),
  spaceKeys: {0: List.filled(32, seedByte + 3)},
  ownerSignPub: List.filled(32, seedByte + 4),
);

ChangeSet _changeSet() => ChangeSet(
  baseStateHash: '',
  blobs: const [],
  changeId: 'change-1',
  createdAt: 1700000000000,
  entities: const [],
  epoch: 0,
  manifestDelta: const [1, 2, 3],
  newStateHash: 'hash-1',
  schemaVersion: syncSchemaVersion,
  senderDeviceId: 'device-a',
  spaceId: 'space-1',
  signature: List.filled(64, 7),
);
