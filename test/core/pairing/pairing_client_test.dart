import 'dart:convert';

import 'package:chainsave/core/pairing/pairing_client.dart';
import 'package:chainsave/core/sync/identity.dart';
import 'package:chainsave/core/sync/signed_http.dart';
import 'package:chainsave/core/sync/sync_crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sodium/sodium.dart';

void main() {
  late SyncCrypto crypto;
  late IdentityState identity;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  setUp(() {
    identity = IdentityState(
      spaceId: 'space-1',
      epoch: 0,
      deviceId: 'device-a',
      deviceSignSeed: List.filled(32, 1),
      deviceWrapSecret: List.filled(32, 2),
      spaceHashKey: List.filled(32, 3),
      spaceKeys: {0: List.filled(32, 4)},
      ownerSignPub: List.filled(32, 5),
    );
  });

  HttpPairingClient client(http.Client mock) => HttpPairingClient(
    http: SignedHttp(
      baseUrl: Uri.parse('https://srv.test'),
      identity: identity,
      crypto: crypto,
      httpClient: mock,
    ),
  );

  test('create posts target keys without device auth headers', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        '{"pairingId":"p1","code":"ABCDE-FGHJK","expiresAt":99}',
        201,
      );
    });
    final created = await client(mock).create(
      deviceId: 'device-t',
      deviceSignPub: List.filled(32, 1),
      deviceWrapPub: List.filled(32, 2),
      ephemeralPub: List.filled(32, 3),
      deviceName: 'Laptop',
      platform: 'linux',
    );
    expect(created.pairingId, 'p1');
    expect(created.code, 'ABCDE-FGHJK');
    expect(created.expiresAt, 99);
    expect(captured.method, 'POST');
    expect(captured.url.toString(), 'https://srv.test/v1/pairing/sessions');
    expect(captured.headers.keys, isNot(contains('X-PSM-Device')));
    final body = jsonDecode(captured.body) as Map<String, Object?>;
    expect(body['deviceId'], 'device-t');
    expect(body['deviceSignPub'], '01' * 32);
    expect(body['deviceWrapPub'], '02' * 32);
    expect(body['ephemeralPub'], '03' * 32);
    expect(body['deviceName'], 'Laptop');
    expect(body['platform'], 'linux');
  });

  test('join is signed and parses the target', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'pairingId': 'p1',
          'spaceId': 'space-1',
          'state': 'joined',
          'target': _targetJson(),
          'expiresAt': 99,
        }),
        200,
      );
    });
    final join = await client(mock)
        .join(code: 'ABCDE-FGHJK', ephemeralPub: List.filled(32, 7));
    expect(join.pairingId, 'p1');
    expect(join.spaceId, 'space-1');
    expect(join.state, 'joined');
    expect(join.target.deviceId, 'device-t');
    expect(join.target.deviceName, 'Laptop');
    expect(captured.method, 'POST');
    expect(
      captured.url.toString(),
      'https://srv.test/v1/pairing/sessions/join',
    );
    expect(captured.headers['X-PSM-Device'], identity.deviceId);
    final body = jsonDecode(captured.body) as Map<String, Object?>;
    expect(body['code'], 'ABCDE-FGHJK');
    expect(body['ephemeralPub'], '07' * 32);
  });

  test('putSourceProbe is signed, putTargetProbe is bearer', () async {
    final requests = <http.Request>[];
    final mock = MockClient((request) async {
      requests.add(request);
      return http.Response('', 200);
    });
    final pairing = client(mock);

    await pairing.putSourceProbe(pairingId: 'p1', probe: const [1, 2]);
    expect(requests[0].method, 'PUT');
    expect(
      requests[0].url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/probe/source',
    );
    expect(requests[0].headers['X-PSM-Device'], identity.deviceId);
    expect(jsonDecode(requests[0].body) as Map<String, Object?>, {
      'probe': base64Encode(const [1, 2]),
    });

    await pairing.putTargetProbe(pairingId: 'p1', probe: const [3, 4]);
    expect(requests[1].method, 'PUT');
    expect(
      requests[1].url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/probe/target',
    );
    expect(requests[1].headers.keys, isNot(contains('X-PSM-Device')));
    expect(jsonDecode(requests[1].body) as Map<String, Object?>, {
      'probe': base64Encode(const [3, 4]),
    });
  });

  test('poll is bearer and parses cert and snapshot sequence', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'state': 'authorized',
          'spaceId': 'space-1',
          'sourceDeviceId': 'device-a',
          'sourceEphemeralPub': '06' * 32,
          'sourceProbe': base64Encode(const [1, 2, 3]),
          'targetDeviceId': 'device-t',
          'cert': _certJson(),
          'snapshotSeq': 4,
          'expiresAt': 99,
        }),
        200,
      );
    });
    final poll = await client(mock).poll('p1');
    expect(poll.state, 'authorized');
    expect(poll.spaceId, 'space-1');
    expect(poll.sourceDeviceId, 'device-a');
    expect(poll.sourceEphemeralPub, '06' * 32);
    expect(poll.sourceProbe, base64Encode(const [1, 2, 3]));
    expect(poll.targetDeviceId, 'device-t');
    expect(poll.cert?.deviceId, 'device-t');
    expect(poll.snapshotSeq, 4);
    expect(poll.expiresAt, 99);
    expect(captured.method, 'GET');
    expect(captured.url.toString(), 'https://srv.test/v1/pairing/sessions/p1');
    expect(captured.headers.keys, isNot(contains('X-PSM-Device')));
  });

  test('poll accepts absent cert and snapshotSeq', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'state': 'joined',
          'spaceId': null,
          'sourceDeviceId': null,
          'sourceEphemeralPub': null,
          'sourceProbe': null,
          'targetDeviceId': 'device-t',
          'cert': null,
          'snapshotSeq': null,
          'expiresAt': 99,
        }),
        200,
      ),
    );
    final poll = await client(mock).poll('p1');
    expect(poll.spaceId, isNull);
    expect(poll.cert, isNull);
    expect(poll.snapshotSeq, isNull);
  });

  test('status is signed and parses the target probe', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'state': 'probes_ready',
          'target': {
            ..._targetJson(),
            'targetProbe': base64Encode(const [5, 6]),
          },
          'expiresAt': 99,
        }),
        200,
      );
    });
    final status = await client(mock).status('p1');
    expect(status.state, 'probes_ready');
    expect(status.target.targetProbe, base64Encode(const [5, 6]));
    expect(
      captured.url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/status',
    );
    expect(captured.headers['X-PSM-Device'], identity.deviceId);
  });

  test('authorize posts cert, envelope, and snapshotSeq', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response('{"deviceId":"device-t"}', 200);
    });
    await client(mock).authorize(
      pairingId: 'p1',
      cert: DeviceCert(
        spaceId: 'space-1',
        deviceId: 'device-t',
        admin: true,
        issuedAt: 1,
        issuerDeviceId: 'device-a',
        signPub: List.filled(32, 1),
        wrapPub: List.filled(32, 2),
        signature: base64Encode(List.filled(64, 3)),
      ),
      envelope: const [7, 8],
      snapshotSeq: 12,
    );
    expect(captured.method, 'POST');
    expect(
      captured.url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/authorize',
    );
    expect(captured.headers['X-PSM-Device'], identity.deviceId);
    final body = jsonDecode(captured.body) as Map<String, Object?>;
    expect(body['envelope'], base64Encode(const [7, 8]));
    expect(body['snapshotSeq'], 12);
    expect((body['cert'] as Map<String, Object?>)['deviceId'], 'device-t');
  });

  test('uploadChunk sends octet-stream bytes to the next index', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response('', 200);
    });
    await client(mock)
        .uploadChunk(pairingId: 'p1', index: 3, chunk: const [10, 11, 12]);
    expect(captured.method, 'PUT');
    expect(
      captured.url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/snapshot/chunks/3',
    );
    expect(captured.headers['Content-Type'], 'application/octet-stream');
    expect(captured.headers['X-PSM-Device'], identity.deviceId);
    expect(captured.bodyBytes, [10, 11, 12]);
  });

  test('finalize posts the manifest metadata', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response('', 200);
    });
    await client(mock).finalize(
      pairingId: 'p1',
      chunkCount: 2,
      plaintextDigest: 'ab' * 32,
      snapshot: SnapshotMeta(
        seq: 4,
        epoch: 0,
        schemaVersion: 1,
        stateHash: 'cd' * 32,
      ),
    );
    expect(captured.method, 'POST');
    expect(
      captured.url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/snapshot/finalize',
    );
    final body = jsonDecode(captured.body) as Map<String, Object?>;
    expect(body['chunkCount'], 2);
    expect(body['plaintextDigest'], 'ab' * 32);
    final snapshot = body['snapshot'] as Map<String, Object?>;
    expect(snapshot['seq'], 4);
    expect(snapshot['epoch'], 0);
    expect(snapshot['schemaVersion'], 1);
    expect(snapshot['stateHash'], 'cd' * 32);
  });

  test('snapshotManifest parses chunk count and metadata', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'chunkCount': 2,
          'plaintextDigest': 'ab' * 32,
          'snapshot': {
            'seq': 4,
            'epoch': 0,
            'schemaVersion': 1,
            'stateHash': 'cd' * 32,
          },
        }),
        200,
      );
    });
    final manifest = await client(mock).snapshotManifest('p1');
    expect(manifest.chunkCount, 2);
    expect(manifest.plaintextDigest, 'ab' * 32);
    expect(manifest.snapshot.seq, 4);
    expect(manifest.snapshot.stateHash, 'cd' * 32);
    expect(
      captured.url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/snapshot',
    );
    expect(captured.headers['X-PSM-Device'], identity.deviceId);
  });

  test('downloadChunk returns the raw bytes', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response.bytes(const [1, 2, 3], 200);
    });
    final chunk = await client(mock).downloadChunk(pairingId: 'p1', index: 0);
    expect(chunk, [1, 2, 3]);
    expect(
      captured.url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/snapshot/chunks/0',
    );
    expect(captured.headers['X-PSM-Device'], identity.deviceId);
  });

  test('complete posts the target completion', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response('', 204);
    });
    await client(mock).complete('p1');
    expect(captured.method, 'POST');
    expect(
      captured.url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/snapshot/complete',
    );
    expect(captured.headers['X-PSM-Device'], identity.deviceId);
  });

  test('cancel deletes the source session or the target bearer', () async {
    final requests = <http.Request>[];
    final mock = MockClient((request) async {
      requests.add(request);
      return http.Response('', 204);
    });
    final pairing = client(mock);

    await pairing.cancel('p1');
    expect(requests[0].method, 'DELETE');
    expect(
      requests[0].url.toString(),
      'https://srv.test/v1/pairing/sessions/p1',
    );
    expect(requests[0].headers['X-PSM-Device'], identity.deviceId);

    await pairing.cancel('p1', asTarget: true);
    expect(requests[1].method, 'DELETE');
    expect(
      requests[1].url.toString(),
      'https://srv.test/v1/pairing/sessions/p1/target',
    );
    expect(requests[1].headers.keys, isNot(contains('X-PSM-Device')));
  });
}

Map<String, Object?> _targetJson() => {
  'deviceId': 'device-t',
  'deviceSignPub': '01' * 32,
  'deviceWrapPub': '02' * 32,
  'ephemeralPub': '03' * 32,
  'deviceName': 'Laptop',
  'platform': 'linux',
};

Map<String, Object?> _certJson() => {
  'spaceId': 'space-1',
  'deviceId': 'device-t',
  'admin': true,
  'issuedAt': 1,
  'issuerDeviceId': 'device-a',
  'signPub': '01' * 32,
  'wrapPub': '02' * 32,
  'signature': base64Encode(List.filled(64, 3)),
};
