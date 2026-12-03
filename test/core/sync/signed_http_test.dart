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

  test('signs the request and posts the exact body', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response('{"ok":true}', 200);
    });
    final response =
        await SignedHttp(
          baseUrl: Uri.parse('https://relay.test'),
          identity: identity,
          crypto: crypto,
          httpClient: client,
        ).send('POST', Uri.parse('https://relay.test/v1/relay/s/changes'), [
          1,
          2,
          3,
        ]);
    expect(response.statusCode, 200);
    expect(captured.headers['X-PSM-Device'], identity.deviceId);
    expect(captured.headers['X-PSM-Signature'], isNotNull);
    expect(captured.headers['X-PSM-Timestamp'], isNotNull);
    expect(captured.headers['X-PSM-Nonce'], isNotNull);
    expect(captured.headers['Content-Type'], 'application/json');
    expect(captured.bodyBytes, [1, 2, 3]);
  });

  test('uses the given content type for binary bodies', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response('', 204);
    });
    await SignedHttp(
      baseUrl: Uri.parse('https://relay.test'),
      identity: identity,
      crypto: crypto,
      httpClient: client,
    ).send(
      'PUT',
      Uri.parse('https://relay.test/v1/pairing/sessions/p/snapshot/chunks/0'),
      [9, 8, 7],
      contentType: 'application/octet-stream',
    );
    expect(captured.headers['Content-Type'], 'application/octet-stream');
  });

  test('sendPublic does not add device authentication headers', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response('{}', 200);
    });
    await SignedHttp(
      baseUrl: Uri.parse('https://relay.test'),
      identity: identity,
      crypto: crypto,
      httpClient: client,
    ).sendPublic('POST', Uri.parse('https://relay.test/v1/pairing/sessions'), [
      1,
    ]);
    expect(captured.headers.keys, isNot(contains('X-PSM-Device')));
    expect(captured.headers.keys, isNot(contains('X-PSM-Signature')));
    expect(captured.headers['Content-Type'], 'application/json');
    expect(captured.bodyBytes, [1]);
  });

  test('maps 401 to BackendUnauthorized', () async {
    final client = MockClient(
      (_) async => http.Response('{"error":"unauthorized"}', 401),
    );
    await expectLater(
      SignedHttp(
        baseUrl: Uri.parse('https://relay.test'),
        identity: identity,
        crypto: crypto,
        httpClient: client,
      ).send('GET', Uri.parse('https://relay.test/v1/spaces/s'), const []),
      throwsA(isA<BackendUnauthorized>()),
    );
  });

  test('maps status codes to typed exceptions', () async {
    final cases = <(int, Matcher)>[
      (403, isA<BackendForbidden>()),
      (404, isA<BackendNotFound>()),
      (409, isA<BackendConflict>()),
      (429, isA<BackendRateLimited>()),
      (500, isA<BackendUnavailable>()),
      (400, isA<BackendProtocolError>()),
    ];
    for (final (status, matcher) in cases) {
      final client = MockClient((_) async => http.Response('{}', status));
      await expectLater(
        SignedHttp(
          baseUrl: Uri.parse('https://relay.test'),
          identity: identity,
          crypto: crypto,
          httpClient: client,
        ).send('GET', Uri.parse('https://relay.test/v1/spaces/s'), const []),
        throwsA(matcher),
        reason: '$status',
      );
    }
  });

  test('maps transport failures to BackendUnavailable', () async {
    final client = MockClient(
      (_) async => throw http.ClientException('connection refused'),
    );
    await expectLater(
      SignedHttp(
        baseUrl: Uri.parse('https://relay.test'),
        identity: identity,
        crypto: crypto,
        httpClient: client,
      ).send('GET', Uri.parse('https://relay.test/v1/spaces/s'), const []),
      throwsA(isA<BackendUnavailable>()),
    );
  });
}
