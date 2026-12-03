import 'dart:convert';
import 'dart:io';

import 'package:favourites/core/sync/manifest.dart';
import 'package:favourites/core/sync/relay_auth.dart';
import 'package:favourites/core/sync/sync_crypto.dart';

/// One change stored by [FakeRelayServer]. [payload] stays mutable so engine
/// tests can tamper with a stored change set.
class FakeRelayEntry {
  FakeRelayEntry(this.seq, this.payload);

  final int seq;
  Map<String, Object?> payload;
}

/// In-process relay implementing the frozen wire contract for tests.
class FakeRelayServer {
  FakeRelayServer({required this.crypto});

  final SyncCrypto crypto;
  final List<FakeRelayEntry> changes = [];
  final Map<String, List<int>> _devices = {};
  final Set<String> _usedNonces = {};

  HttpServer? _server;
  int? _failNextStatus;

  Uri get baseUri {
    final server = _server;
    if (server == null) throw StateError('FakeRelayServer is not started');
    return Uri(scheme: 'http', host: '127.0.0.1', port: server.port);
  }

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server!.listen(_handle);
  }

  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
  }

  void registerDevice(String deviceId, List<int> signPub) {
    _devices[deviceId] = signPub;
  }

  /// Makes the next request fail with [status], before auth or routing.
  void failNextWith(int status) {
    _failNextStatus = status;
  }

  Future<void> _handle(HttpRequest request) async {
    final body = <int>[];
    await for (final chunk in request) {
      body.addAll(chunk);
    }

    final fail = _failNextStatus;
    if (fail != null) {
      _failNextStatus = null;
      _writeError(request, fail);
      return;
    }

    final deviceId = request.headers.value(relayDeviceHeader);
    final registered = deviceId == null ? null : _devices[deviceId];
    if (registered == null || !_authorized(request, registered, body)) {
      _writeError(request, 401);
      return;
    }

    final segments = request.uri.pathSegments;
    if (segments.length != 4 || segments[0] != 'v1' || segments[1] != 'relay') {
      _writeError(request, 404);
      return;
    }
    final suffix = segments[3];
    if (suffix == 'changes' && request.method == 'POST') {
      _push(request, body);
    } else if (suffix == 'changes' && request.method == 'GET') {
      _pull(request);
    } else if (suffix == 'acks' && request.method == 'POST') {
      _ack(request, body);
    } else if (suffix == 'heads' && request.method == 'GET') {
      _heads(request);
    } else {
      _writeError(request, 404);
    }
  }

  bool _authorized(HttpRequest request, List<int> signPub, List<int> body) {
    final deviceId = request.headers.value(relayDeviceHeader)!;
    final timestamp = int.tryParse(
      request.headers.value(relayTimestampHeader) ?? '',
    );
    final nonce = request.headers.value(relayNonceHeader);
    final signature = request.headers.value(relaySignatureHeader);
    if (timestamp == null || nonce == null || signature == null) return false;
    if ((DateTime.now().millisecondsSinceEpoch - timestamp).abs() >
        const Duration(minutes: 5).inMilliseconds) {
      return false;
    }
    final nonceKey = '$deviceId:$nonce';
    if (_usedNonces.contains(nonceKey)) return false;

    final List<int> signatureBytes;
    try {
      signatureBytes = base64Decode(signature);
    } on FormatException {
      return false;
    }
    final valid = crypto.verify(
      publicKey: signPub,
      message: utf8.encode(
        relayAuthMessage(
          method: request.method,
          requestUri: request.uri,
          body: body,
          timestamp: timestamp,
          nonce: nonce,
        ),
      ),
      signature: signatureBytes,
    );
    if (valid) _usedNonces.add(nonceKey);
    return valid;
  }

  void _push(HttpRequest request, List<int> body) {
    final payload = _jsonBody(request, body);
    if (payload == null) return;
    final changeId = payload['changeId'];
    for (final entry in changes) {
      if (entry.payload['changeId'] == changeId) {
        _writeJson(request, 200, {'seq': entry.seq, 'changeId': changeId});
        return;
      }
    }
    final seq = changes.isEmpty ? 1 : changes.last.seq + 1;
    changes.add(FakeRelayEntry(seq, payload));
    _writeJson(request, 200, {'seq': seq, 'changeId': changeId});
  }

  void _pull(HttpRequest request) {
    final since = int.tryParse(request.uri.queryParameters['since'] ?? '') ?? 0;
    final limit =
        int.tryParse(request.uri.queryParameters['limit'] ?? '') ?? 100;
    final page = changes.where((entry) => entry.seq > since).take(limit);
    _writeJson(request, 200, {
      'changes': [
        for (final entry in page) {'seq': entry.seq, 'payload': entry.payload},
      ],
    });
  }

  void _ack(HttpRequest request, List<int> body) {
    final payload = _jsonBody(request, body);
    if (payload == null) return;
    if (payload['seq'] is! int) {
      _writeError(request, 400);
      return;
    }
    request.response.statusCode = 204;
    request.response.close();
  }

  void _heads(HttpRequest request) {
    final last = changes.isEmpty ? null : changes.last;
    final payload = last?.payload;
    _writeJson(request, 200, {
      'seq': last?.seq ?? 0,
      'stateHash': payload?['newStateHash'],
      'epoch': payload?['epoch'] is int ? payload!['epoch'] : 0,
      'schemaVersion': payload?['schemaVersion'] is int
          ? payload!['schemaVersion']
          : syncSchemaVersion,
    });
  }

  Map<String, Object?>? _jsonBody(HttpRequest request, List<int> body) {
    try {
      return jsonDecode(utf8.decode(body)) as Map<String, Object?>;
    } on Object {
      _writeError(request, 400);
      return null;
    }
  }

  void _writeJson(HttpRequest request, int status, Object? body) {
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(body));
    request.response.close();
  }

  void _writeError(HttpRequest request, int status) {
    _writeJson(request, status, {'error': _errorCode(status)});
  }

  String _errorCode(int status) => switch (status) {
    400 => 'bad_request',
    401 || 403 => 'unauthorized',
    404 => 'not_found',
    409 => 'snapshot_required',
    413 => 'payload_too_large',
    426 => 'update_required',
    507 => 'quota_exceeded',
    _ => 'error',
  };
}
