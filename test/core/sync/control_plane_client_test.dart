import 'dart:convert';

import 'package:chainsave/core/sync/control_plane_client.dart';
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
      spaceId: 's',
      epoch: 0,
      deviceId: 'device-a',
      deviceSignSeed: List.filled(32, 1),
      deviceWrapSecret: List.filled(32, 2),
      spaceHashKey: List.filled(32, 3),
      spaceKeys: {0: List.filled(32, 4)},
      ownerSignPub: List.filled(32, 1),
    );
  });

  ControlPlaneClient client(http.Client mock) => ControlPlaneClient(
    http: SignedHttp(
      baseUrl: Uri.parse('https://srv.test'),
      identity: identity,
      crypto: crypto,
      httpClient: mock,
    ),
    identity: identity,
  );

  test('registerSpace posts spaceId, ownerSignPub, and cert', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response('{"spaceId":"s"}', 200);
    });
    await client(mock).registerSpace(
      spaceId: 's',
      ownerSignPub: List<int>.filled(32, 1),
      cert: _cert(),
    );
    expect(captured.method, 'POST');
    expect(captured.url.toString(), 'https://srv.test/v1/spaces');
    final body = jsonDecode(captured.body) as Map<String, Object?>;
    expect(body['spaceId'], 's');
    expect(body['ownerSignPub'], hasLength(64));
    final cert = body['cert'] as Map<String, Object?>;
    expect(cert['deviceId'], identity.deviceId);
  });

  test('getSpace parses the public space fields', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'spaceId': 's',
          'ownerSignPub': 'ab' * 32,
          'epoch': 0,
          'headSeq': 9,
          'schemaVersion': 1,
        }),
        200,
      ),
    );
    final space = await client(mock).getSpace('s');
    expect(space.spaceId, 's');
    expect(space.ownerSignPub, 'ab' * 32);
    expect(space.headSeq, 9);
    expect(space.schemaVersion, 1);
  });

  test('registerDevice posts envelope and snapshotSeq', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response('{"deviceId":"device-a"}', 200);
    });
    await client(mock).registerDevice(
      spaceId: 's',
      cert: _cert(),
      envelope: const [1, 2, 3, 4],
      snapshotSeq: 7,
    );
    expect(captured.method, 'POST');
    expect(captured.url.toString(), 'https://srv.test/v1/spaces/s/devices');
    final body = jsonDecode(captured.body) as Map<String, Object?>;
    expect(body['envelope'], base64Encode(const [1, 2, 3, 4]));
    expect(body['snapshotSeq'], 7);
    expect((body['cert'] as Map<String, Object?>)['deviceId'], 'device-a');
  });

  test('roster parses DeviceCert list', () async {
    final mock = MockClient((request) async {
      expect(request.url.toString(), 'https://srv.test/v1/spaces/s/devices');
      return http.Response(
        jsonEncode({
          'devices': [
            {'deviceId': 'a', 'cert': _certJson('a')},
            {'deviceId': 'b', 'cert': _certJson('b')},
          ],
        }),
        200,
      );
    });
    final roster = await client(mock).roster('s');
    expect(roster, hasLength(2));
    expect(roster.first.deviceId, 'a');
    expect(roster.last.deviceId, 'b');
    expect(roster.first.signPub, hasLength(32));
  });

  test('envelope decodes base64 for the own device', () async {
    final mock = MockClient((request) async {
      expect(
        request.url.toString(),
        'https://srv.test/v1/spaces/s/key-envelopes/device-a',
      );
      return http.Response(
        jsonEncode({
          'epoch': 0,
          'envelope': base64Encode(const [4, 5, 6]),
        }),
        200,
      );
    });
    final envelope = await client(mock).envelope('s');
    expect(envelope, [4, 5, 6]);
  });

  test('putRecoveryBundle posts base64 ciphertext and version', () async {
    late http.Request captured;
    final mock = MockClient((request) async {
      captured = request;
      return http.Response('{}', 200);
    });
    await client(
      mock,
    ).putRecoveryBundle(spaceId: 's', ciphertext: const [7, 8, 9], version: 1);
    expect(captured.method, 'PUT');
    expect(
      captured.url.toString(),
      'https://srv.test/v1/spaces/s/recovery-bundle',
    );
    final body = jsonDecode(captured.body) as Map<String, Object?>;
    expect(body['ciphertext'], base64Encode(const [7, 8, 9]));
    expect(body['version'], 1);
  });

  test('ensureOwnerRegistration registers an owner only', () async {
    final requests = <http.Request>[];
    final mock = MockClient((request) async {
      requests.add(request);
      return switch (request.method) {
        'PUT' => http.Response('{}', 200),
        'POST' when request.url.path == '/v1/spaces' => http.Response(
          '{"spaceId":"s"}',
          200,
        ),
        _ => http.Response('{"deviceId":"device-a"}', 200),
      };
    });
    final control = client(mock);

    await control.ensureOwnerRegistration(
      spaceId: 's',
      ownerSignPub: List<int>.filled(32, 1),
      cert: _cert(issuerDeviceId: null),
      envelope: const [1],
      recoveryBundle: const [2],
    );
    expect(requests.map((request) => request.url.path), [
      '/v1/spaces',
      '/v1/spaces/s/devices',
      '/v1/spaces/s/recovery-bundle',
    ]);

    requests.clear();
    await control.ensureOwnerRegistration(
      spaceId: 's',
      ownerSignPub: List<int>.filled(32, 1),
      cert: _cert(issuerDeviceId: 'source'),
      envelope: const [1],
      recoveryBundle: const [2],
    );
    expect(requests, isEmpty);
  });

  test('404 maps to BackendNotFound', () async {
    final mock = MockClient((_) async => http.Response('{}', 404));
    await expectLater(
      client(mock).getSpace('missing'),
      throwsA(isA<BackendNotFound>()),
    );
  });
}

DeviceCert _cert({String? issuerDeviceId = 'source'}) => DeviceCert(
  spaceId: 's',
  deviceId: 'device-a',
  admin: true,
  issuedAt: 1,
  issuerDeviceId: issuerDeviceId,
  signPub: List.filled(32, 2),
  wrapPub: List.filled(32, 3),
  signature: base64Encode(List.filled(64, 4)),
);

Map<String, Object?> _certJson(String deviceId) => {
  'spaceId': 's',
  'deviceId': deviceId,
  'admin': true,
  'issuedAt': 1,
  'issuerDeviceId': 'device-a',
  'signPub': '02' * 32,
  'wrapPub': '03' * 32,
  'signature': base64Encode(List.filled(64, 4)),
};
