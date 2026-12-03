import 'dart:convert';
import 'dart:typed_data';

import 'identity.dart';
import 'signed_http.dart';
import 'sync_crypto.dart';

/// Public fields of a space.
class SpaceInfo {
  const SpaceInfo({
    required this.spaceId,
    required this.ownerSignPub,
    required this.epoch,
    required this.headSeq,
    required this.schemaVersion,
  });

  factory SpaceInfo.fromJson(Map<String, Object?> json) => SpaceInfo(
    spaceId: json['spaceId'] as String,
    ownerSignPub: json['ownerSignPub'] as String,
    epoch: json['epoch'] as int,
    headSeq: json['headSeq'] as int,
    schemaVersion: json['schemaVersion'] as int,
  );

  final String spaceId;
  final String ownerSignPub;
  final int epoch;
  final int headSeq;
  final int schemaVersion;
}

typedef ControlPlaneClientFactory = ControlPlaneClient Function(
  Uri baseUrl,
  IdentityState identity,
  SyncCrypto crypto,
);

/// Control-plane API: spaces, devices, envelopes, and recovery bundles.
class ControlPlaneClient {
  ControlPlaneClient({required this.http, required this.identity});

  final SignedHttp http;
  final IdentityState identity;

  Future<SpaceInfo> getSpace(String spaceId) async {
    final response = await http.sendPublic(
      'GET',
      _uri(['v1', 'spaces', spaceId]),
      const [],
    );
    return SpaceInfo.fromJson(decodeBackendObject(response));
  }

  Future<void> registerSpace({
    required String spaceId,
    required List<int> ownerSignPub,
    required DeviceCert cert,
  }) async {
    await http.send(
      'POST',
      _uri(['v1', 'spaces']),
      utf8.encode(
        jsonEncode({
          'spaceId': spaceId,
          'ownerSignPub': _hex(ownerSignPub),
          'cert': cert.toJson(),
        }),
      ),
    );
  }

  Future<void> registerDevice({
    required String spaceId,
    required DeviceCert cert,
    required List<int> envelope,
    required int snapshotSeq,
  }) async {
    await http.send(
      'POST',
      _uri(['v1', 'spaces', spaceId, 'devices']),
      utf8.encode(
        jsonEncode({
          'cert': cert.toJson(),
          'envelope': base64Encode(envelope),
          'snapshotSeq': snapshotSeq,
        }),
      ),
    );
  }

  Future<List<DeviceCert>> roster(String spaceId) async {
    final response = await http.send(
      'GET',
      _uri(['v1', 'spaces', spaceId, 'devices']),
      const [],
    );
    final devices = decodeBackendObject(response)['devices'];
    if (devices is! List) {
      throw BackendProtocolError('Roster response has no devices');
    }
    return [
      for (final entry in devices)
        if (entry is Map<String, Object?> &&
            entry['cert'] is Map<String, Object?>)
          DeviceCert.fromJson(entry['cert'] as Map<String, Object?>)
        else
          throw BackendProtocolError('Roster device is malformed'),
    ];
  }

  Future<Uint8List> envelope(String spaceId) async {
    final response = await http.send(
      'GET',
      _uri(['v1', 'spaces', spaceId, 'key-envelopes', identity.deviceId]),
      const [],
    );
    final envelope = decodeBackendObject(response)['envelope'];
    if (envelope is! String) {
      throw BackendProtocolError('Envelope response has no envelope');
    }
    return base64Decode(envelope);
  }

  Future<void> putRecoveryBundle({
    required String spaceId,
    required List<int> ciphertext,
    required int version,
  }) async {
    await http.send(
      'PUT',
      _uri(['v1', 'spaces', spaceId, 'recovery-bundle']),
      utf8.encode(
        jsonEncode({
          'ciphertext': base64Encode(ciphertext),
          'version': version,
        }),
      ),
    );
  }

  /// Registers an owner device idempotently; joined devices are skipped.
  Future<void> ensureOwnerRegistration({
    required String spaceId,
    required List<int> ownerSignPub,
    required DeviceCert cert,
    required List<int> envelope,
    required List<int> recoveryBundle,
  }) async {
    if (cert.issuerDeviceId != null) return;
    await registerSpace(
      spaceId: spaceId,
      ownerSignPub: ownerSignPub,
      cert: cert,
    );
    await registerDevice(
      spaceId: spaceId,
      cert: cert,
      envelope: envelope,
      snapshotSeq: 0,
    );
    await putRecoveryBundle(
      spaceId: spaceId,
      ciphertext: recoveryBundle,
      version: 1,
    );
  }

  Uri _uri(List<String> segments) {
    final base = http.baseUrl.pathSegments.where((part) => part.isNotEmpty);
    return http.baseUrl.replace(
      pathSegments: [...base, ...segments],
      queryParameters: null,
    );
  }
}

String _hex(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
