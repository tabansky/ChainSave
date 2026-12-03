import 'dart:convert';

import 'package:favourites/core/sync/identity.dart';
import 'package:favourites/core/sync/relay_auth.dart';
import 'package:favourites/core/sync/sync_crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium.dart';

void main() {
  late SyncCrypto crypto;

  setUpAll(() async {
    crypto = SyncCrypto(await SodiumInit.init());
  });

  test('auth message and signature are stable', () {
    final identity = IdentityState(
      spaceId: 'space',
      epoch: 0,
      deviceId: 'device-a',
      deviceSignSeed: List.filled(32, 1),
      deviceWrapSecret: List.filled(32, 2),
      spaceHashKey: List.filled(32, 3),
      spaceKeys: {0: List.filled(32, 4)},
      ownerSignPub: List.filled(32, 5),
    );
    final message = relayAuthMessage(
      method: 'POST',
      requestUri: Uri.parse('https://relay.example/v1/relay/space/changes?x=1'),
      body: utf8.encode('{"a":1}'),
      timestamp: 1700000000000,
      nonce: '00112233445566778899aabbccddeeff',
    );
    expect(
      message,
      'POST\n/v1/relay/space/changes?x=1\n'
      '015abd7f5cc57a2dd94b7590f04ad8084273905ee33ec5cebeae62276a97f862\n'
      '1700000000000\n00112233445566778899aabbccddeeff',
    );
    final headers = buildRelayAuthHeaders(
      identity: identity,
      crypto: crypto,
      method: 'POST',
      requestUri: Uri.parse('https://relay.example/v1/relay/space/changes?x=1'),
      body: utf8.encode('{"a":1}'),
      now: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      nonceBytes: List.generate(16, (i) => i * 0x11),
    );
    expect(headers['X-PSM-Device'], 'device-a');
    expect(headers['X-PSM-Timestamp'], '1700000000000');
    expect(headers['X-PSM-Nonce'], '00112233445566778899aabbccddeeff');
    expect(base64Decode(headers['X-PSM-Signature']!), hasLength(64));
  });

  test('signature verifies against the device key', () {
    final identity = IdentityState(
      spaceId: 'space',
      epoch: 0,
      deviceId: 'device-a',
      deviceSignSeed: List.filled(32, 1),
      deviceWrapSecret: List.filled(32, 2),
      spaceHashKey: List.filled(32, 3),
      spaceKeys: {0: List.filled(32, 4)},
      ownerSignPub: List.filled(32, 5),
    );
    final headers = buildRelayAuthHeaders(
      identity: identity,
      crypto: crypto,
      method: 'GET',
      requestUri: Uri.parse('https://relay.example/v1/relay/space/manifest'),
      body: const [],
    );
    expect(headers['X-PSM-Nonce'], matches(RegExp(r'^[0-9a-f]{32}$')));
    final message = relayAuthMessage(
      method: 'GET',
      requestUri: Uri.parse('https://relay.example/v1/relay/space/manifest'),
      body: const [],
      timestamp: int.parse(headers['X-PSM-Timestamp']!),
      nonce: headers['X-PSM-Nonce']!,
    );
    expect(
      crypto.verify(
        publicKey: crypto.signPublicKey(identity.deviceSignSeed),
        message: utf8.encode(message),
        signature: base64Decode(headers['X-PSM-Signature']!),
      ),
      isTrue,
    );
  });
}
