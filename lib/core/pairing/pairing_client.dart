import 'dart:convert';
import 'dart:typed_data';

import '../sync/identity.dart';
import '../sync/signed_http.dart';

class PairingCreated {
  const PairingCreated({
    required this.pairingId,
    required this.code,
    required this.expiresAt,
  });

  factory PairingCreated.fromJson(Map<String, Object?> json) => PairingCreated(
    pairingId: json['pairingId'] as String,
    code: json['code'] as String,
    expiresAt: json['expiresAt'] as int,
  );

  final String pairingId;
  final String code;
  final int expiresAt;
}

class TargetDevice {
  const TargetDevice({
    required this.deviceId,
    required this.deviceSignPub,
    required this.deviceWrapPub,
    required this.ephemeralPub,
    this.deviceName,
    this.platform,
    this.targetProbe,
  });

  factory TargetDevice.fromJson(Map<String, Object?> json) => TargetDevice(
    deviceId: json['deviceId'] as String,
    deviceSignPub: json['deviceSignPub'] as String,
    deviceWrapPub: json['deviceWrapPub'] as String,
    ephemeralPub: json['ephemeralPub'] as String,
    deviceName: json['deviceName'] as String?,
    platform: json['platform'] as String?,
    targetProbe: json['targetProbe'] as String?,
  );

  final String deviceId;
  final String deviceSignPub;
  final String deviceWrapPub;
  final String ephemeralPub;
  final String? deviceName;
  final String? platform;
  final String? targetProbe;
}

class PairingJoin {
  const PairingJoin({
    required this.pairingId,
    required this.spaceId,
    required this.state,
    required this.target,
    required this.expiresAt,
  });

  factory PairingJoin.fromJson(Map<String, Object?> json) => PairingJoin(
    pairingId: json['pairingId'] as String,
    spaceId: json['spaceId'] as String,
    state: json['state'] as String,
    target: TargetDevice.fromJson(json['target'] as Map<String, Object?>),
    expiresAt: json['expiresAt'] as int,
  );

  final String pairingId;
  final String spaceId;
  final String state;
  final TargetDevice target;
  final int expiresAt;
}

class PairingPoll {
  const PairingPoll({
    required this.state,
    required this.spaceId,
    required this.sourceDeviceId,
    required this.sourceEphemeralPub,
    required this.sourceProbe,
    required this.targetDeviceId,
    required this.cert,
    required this.snapshotSeq,
    required this.expiresAt,
  });

  factory PairingPoll.fromJson(Map<String, Object?> json) {
    final cert = json['cert'];
    return PairingPoll(
      state: json['state'] as String,
      spaceId: json['spaceId'] as String?,
      sourceDeviceId: json['sourceDeviceId'] as String?,
      sourceEphemeralPub: json['sourceEphemeralPub'] as String?,
      sourceProbe: json['sourceProbe'] as String?,
      targetDeviceId: json['targetDeviceId'] as String,
      cert: cert is Map<String, Object?> ? DeviceCert.fromJson(cert) : null,
      snapshotSeq: json['snapshotSeq'] as int?,
      expiresAt: json['expiresAt'] as int,
    );
  }

  final String state;
  final String? spaceId;
  final String? sourceDeviceId;
  final String? sourceEphemeralPub;
  final String? sourceProbe;
  final String targetDeviceId;
  final DeviceCert? cert;
  final int? snapshotSeq;
  final int expiresAt;
}

class PairingStatus {
  const PairingStatus({
    required this.state,
    required this.target,
    required this.expiresAt,
  });

  factory PairingStatus.fromJson(Map<String, Object?> json) => PairingStatus(
    state: json['state'] as String,
    target: TargetDevice.fromJson(json['target'] as Map<String, Object?>),
    expiresAt: json['expiresAt'] as int,
  );

  final String state;
  final TargetDevice target;
  final int expiresAt;
}

class SnapshotMeta {
  const SnapshotMeta({
    required this.seq,
    required this.epoch,
    required this.schemaVersion,
    required this.stateHash,
  });

  factory SnapshotMeta.fromJson(Map<String, Object?> json) => SnapshotMeta(
    seq: json['seq'] as int,
    epoch: json['epoch'] as int,
    schemaVersion: json['schemaVersion'] as int,
    stateHash: json['stateHash'] as String,
  );

  final int seq;
  final int epoch;
  final int schemaVersion;
  final String stateHash;

  Map<String, Object?> toJson() => {
    'seq': seq,
    'epoch': epoch,
    'schemaVersion': schemaVersion,
    'stateHash': stateHash,
  };
}

class SnapshotManifest {
  const SnapshotManifest({
    required this.chunkCount,
    required this.plaintextDigest,
    required this.snapshot,
  });

  factory SnapshotManifest.fromJson(Map<String, Object?> json) =>
      SnapshotManifest(
        chunkCount: json['chunkCount'] as int,
        plaintextDigest: json['plaintextDigest'] as String,
        snapshot: SnapshotMeta.fromJson(
          json['snapshot'] as Map<String, Object?>,
        ),
      );

  final int chunkCount;
  final String plaintextDigest;
  final SnapshotMeta snapshot;
}

abstract interface class PairingClient {
  Future<PairingCreated> create({
    required String deviceId,
    required List<int> deviceSignPub,
    required List<int> deviceWrapPub,
    required List<int> ephemeralPub,
    String? deviceName,
    String? platform,
  });

  Future<PairingJoin> join({
    required String code,
    required List<int> ephemeralPub,
  });

  Future<void> putSourceProbe({
    required String pairingId,
    required List<int> probe,
  });

  Future<void> putTargetProbe({
    required String pairingId,
    required List<int> probe,
  });

  Future<PairingPoll> poll(String pairingId);

  Future<PairingStatus> status(String pairingId);

  Future<void> authorize({
    required String pairingId,
    required DeviceCert cert,
    required List<int> envelope,
    required int snapshotSeq,
  });

  Future<void> uploadChunk({
    required String pairingId,
    required int index,
    required List<int> chunk,
  });

  Future<void> finalize({
    required String pairingId,
    required int chunkCount,
    required String plaintextDigest,
    required SnapshotMeta snapshot,
  });

  Future<SnapshotManifest> snapshotManifest(String pairingId);

  Future<Uint8List> downloadChunk({
    required String pairingId,
    required int index,
  });

  Future<void> complete(String pairingId);

  /// Cancels as the source by default, or as the target bearer when [asTarget].
  Future<void> cancel(String pairingId, {bool asTarget = false});
}

class HttpPairingClient implements PairingClient {
  HttpPairingClient({required this.http});

  final SignedHttp http;

  @override
  Future<PairingCreated> create({
    required String deviceId,
    required List<int> deviceSignPub,
    required List<int> deviceWrapPub,
    required List<int> ephemeralPub,
    String? deviceName,
    String? platform,
  }) async {
    final response = await http.sendPublic(
      'POST',
      _uri(['v1', 'pairing', 'sessions']),
      _json({
        'deviceId': deviceId,
        'deviceSignPub': _hex(deviceSignPub),
        'deviceWrapPub': _hex(deviceWrapPub),
        'ephemeralPub': _hex(ephemeralPub),
        'deviceName': deviceName,
        'platform': platform,
      }),
    );
    return PairingCreated.fromJson(decodeBackendObject(response));
  }

  @override
  Future<PairingJoin> join({
    required String code,
    required List<int> ephemeralPub,
  }) async {
    final response = await http.send(
      'POST',
      _uri(['v1', 'pairing', 'sessions', 'join']),
      _json({'code': code, 'ephemeralPub': _hex(ephemeralPub)}),
    );
    return PairingJoin.fromJson(decodeBackendObject(response));
  }

  @override
  Future<void> putSourceProbe({
    required String pairingId,
    required List<int> probe,
  }) async {
    await http.send(
      'PUT',
      _uri(['v1', 'pairing', 'sessions', pairingId, 'probe', 'source']),
      _json({'probe': base64Encode(probe)}),
    );
  }

  @override
  Future<void> putTargetProbe({
    required String pairingId,
    required List<int> probe,
  }) async {
    await http.sendPublic(
      'PUT',
      _uri(['v1', 'pairing', 'sessions', pairingId, 'probe', 'target']),
      _json({'probe': base64Encode(probe)}),
    );
  }

  @override
  Future<PairingPoll> poll(String pairingId) async {
    final response = await http.sendPublic(
      'GET',
      _uri(['v1', 'pairing', 'sessions', pairingId]),
      const [],
    );
    return PairingPoll.fromJson(decodeBackendObject(response));
  }

  @override
  Future<PairingStatus> status(String pairingId) async {
    final response = await http.send(
      'GET',
      _uri(['v1', 'pairing', 'sessions', pairingId, 'status']),
      const [],
    );
    return PairingStatus.fromJson(decodeBackendObject(response));
  }

  @override
  Future<void> authorize({
    required String pairingId,
    required DeviceCert cert,
    required List<int> envelope,
    required int snapshotSeq,
  }) async {
    await http.send(
      'POST',
      _uri(['v1', 'pairing', 'sessions', pairingId, 'authorize']),
      _json({
        'cert': cert.toJson(),
        'envelope': base64Encode(envelope),
        'snapshotSeq': snapshotSeq,
      }),
    );
  }

  @override
  Future<void> uploadChunk({
    required String pairingId,
    required int index,
    required List<int> chunk,
  }) async {
    await http.send(
      'PUT',
      _uri([
        'v1',
        'pairing',
        'sessions',
        pairingId,
        'snapshot',
        'chunks',
        '$index',
      ]),
      chunk,
      contentType: 'application/octet-stream',
    );
  }

  @override
  Future<void> finalize({
    required String pairingId,
    required int chunkCount,
    required String plaintextDigest,
    required SnapshotMeta snapshot,
  }) async {
    await http.send(
      'POST',
      _uri(['v1', 'pairing', 'sessions', pairingId, 'snapshot', 'finalize']),
      _json({
        'chunkCount': chunkCount,
        'plaintextDigest': plaintextDigest,
        'snapshot': snapshot.toJson(),
      }),
    );
  }

  @override
  Future<SnapshotManifest> snapshotManifest(String pairingId) async {
    final response = await http.send(
      'GET',
      _uri(['v1', 'pairing', 'sessions', pairingId, 'snapshot']),
      const [],
    );
    return SnapshotManifest.fromJson(decodeBackendObject(response));
  }

  @override
  Future<Uint8List> downloadChunk({
    required String pairingId,
    required int index,
  }) async {
    final response = await http.send(
      'GET',
      _uri([
        'v1',
        'pairing',
        'sessions',
        pairingId,
        'snapshot',
        'chunks',
        '$index',
      ]),
      const [],
    );
    return response.bodyBytes;
  }

  @override
  Future<void> complete(String pairingId) async {
    await http.send(
      'POST',
      _uri(['v1', 'pairing', 'sessions', pairingId, 'snapshot', 'complete']),
      const [],
    );
  }

  @override
  Future<void> cancel(String pairingId, {bool asTarget = false}) async {
    final uri = _uri([
      'v1',
      'pairing',
      'sessions',
      pairingId,
      if (asTarget) 'target',
    ]);
    if (asTarget) {
      await http.sendPublic('DELETE', uri, const []);
    } else {
      await http.send('DELETE', uri, const []);
    }
  }

  Uri _uri(List<String> segments) {
    final base = http.baseUrl.pathSegments.where((part) => part.isNotEmpty);
    return http.baseUrl.replace(
      pathSegments: [...base, ...segments],
      queryParameters: null,
    );
  }
}

List<int> _json(Object body) => utf8.encode(jsonEncode(body));

String _hex(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
