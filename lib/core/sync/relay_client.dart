import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'change_set.dart';
import 'identity.dart';
import 'relay_auth.dart';
import 'sync_crypto.dart';

/// Base type for relay client failures.
class RelayException implements Exception {
  RelayException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class RelayUnavailable extends RelayException {
  RelayUnavailable(super.message);
}

class RelayAuthRejected extends RelayException {
  RelayAuthRejected(super.message);
}

class RelaySnapshotRequired extends RelayException {
  RelaySnapshotRequired(super.message);
}

class RelayQuotaExceeded extends RelayException {
  RelayQuotaExceeded(super.message);
}

class RelayUpdateRequired extends RelayException {
  RelayUpdateRequired(super.message);
}

class RelayPayloadTooLarge extends RelayException {
  RelayPayloadTooLarge(super.message);
}

/// The relay returned an unexpected status or a malformed response.
class RelayProtocolError extends RelayException {
  RelayProtocolError(super.message);
}

class RelayChange {
  const RelayChange({required this.seq, required this.changeSet});

  final int seq;
  final ChangeSet changeSet;
}

class RelayHead {
  const RelayHead({
    required this.seq,
    required this.stateHash,
    required this.epoch,
    required this.schemaVersion,
  });

  final int seq;
  final String? stateHash;
  final int epoch;
  final int schemaVersion;
}

abstract interface class RelayClient {
  Future<int> push(ChangeSet changeSet);

  Future<List<RelayChange>> pull({required int since, int limit = 100});

  Future<void> ack(int seq);

  Future<RelayHead> heads();
}

/// Normalizes a user-entered relay base URL, or returns null when invalid.
/// Plain http is allowed only for loopback hosts.
String? normalizeRelayUrl(String input) {
  final trimmed = input.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return null;
  }
  if (uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      uri.hasQuery) {
    return null;
  }
  if (uri.scheme == 'http' && !_isLoopback(uri.host)) return null;
  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  return uri.replace(path: path).toString();
}

const _loopbackHosts = {'localhost', '127.0.0.1', '::1'};

bool _isLoopback(String host) => _loopbackHosts.contains(host.toLowerCase());

class HttpRelayClient implements RelayClient {
  HttpRelayClient({
    required this.baseUrl,
    required this.identity,
    required this.crypto,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 15),
  }) : _httpClient = httpClient ?? http.Client();

  final Uri baseUrl;
  final IdentityState identity;
  final SyncCrypto crypto;
  final http.Client _httpClient;
  final Duration timeout;

  @override
  Future<int> push(ChangeSet changeSet) async {
    final body = utf8.encode(jsonEncode(changeSet.toJson()));
    final response = await _send('POST', _uri('changes'), body);
    _requireSuccess(response);
    final json = _object(response);
    final seq = json['seq'];
    if (seq is! int) throw RelayProtocolError('Push response has no seq');
    return seq;
  }

  @override
  Future<List<RelayChange>> pull({required int since, int limit = 100}) async {
    final response = await _send(
      'GET',
      _uri('changes', {'since': '$since', 'limit': '$limit'}),
      const [],
    );
    _requireSuccess(response);
    final raw = _object(response)['changes'];
    if (raw is! List) throw RelayProtocolError('Pull response has no changes');
    return [
      for (final entry in raw)
        if (entry is Map<String, Object?>)
          _relayChange(entry)
        else
          throw RelayProtocolError('Pull change is not an object'),
    ];
  }

  RelayChange _relayChange(Map<String, Object?> json) {
    final seq = json['seq'];
    final payload = json['payload'];
    if (seq is! int || payload is! Map<String, Object?>) {
      throw RelayProtocolError('Pull change is malformed');
    }
    return RelayChange(seq: seq, changeSet: ChangeSet.fromJson(payload));
  }

  @override
  Future<void> ack(int seq) async {
    final response = await _send(
      'POST',
      _uri('acks'),
      utf8.encode(jsonEncode({'seq': seq})),
    );
    _requireSuccess(response);
  }

  @override
  Future<RelayHead> heads() async {
    final response = await _send('GET', _uri('heads'), const []);
    _requireSuccess(response);
    final json = _object(response);
    final seq = json['seq'];
    final stateHash = json['stateHash'];
    final epoch = json['epoch'];
    final schemaVersion = json['schemaVersion'];
    if (seq is! int ||
        (stateHash != null && stateHash is! String) ||
        epoch is! int ||
        schemaVersion is! int) {
      throw RelayProtocolError('Heads response is malformed');
    }
    return RelayHead(
      seq: seq,
      stateHash: stateHash as String?,
      epoch: epoch,
      schemaVersion: schemaVersion,
    );
  }

  Uri _uri(String suffix, [Map<String, String>? query]) {
    var basePath = baseUrl.path;
    while (basePath.endsWith('/')) {
      basePath = basePath.substring(0, basePath.length - 1);
    }
    return baseUrl.replace(
      path: '$basePath/v1/relay/${identity.spaceId}/$suffix',
      queryParameters: query,
    );
  }

  Future<http.Response> _send(String method, Uri uri, List<int> body) async {
    try {
      final request = http.Request(method, uri)
        ..headers.addAll({
          ...buildRelayAuthHeaders(
            identity: identity,
            crypto: crypto,
            method: method,
            requestUri: uri,
            body: body,
          ),
          'Content-Type': 'application/json',
        })
        ..bodyBytes = body;
      final streamed = await _httpClient.send(request).timeout(timeout);
      return await http.Response.fromStream(streamed).timeout(timeout);
    } on SocketException catch (error) {
      throw RelayUnavailable('Relay is unreachable: $error');
    } on TimeoutException {
      throw RelayUnavailable('Relay request timed out');
    } on http.ClientException catch (error) {
      throw RelayUnavailable('Relay request failed: $error');
    }
  }

  void _requireSuccess(http.Response response) {
    final status = response.statusCode;
    if (status >= 200 && status < 300) return;
    switch (status) {
      case 401 || 403:
        throw RelayAuthRejected('Relay rejected the device ($status)');
      case 409:
        throw RelaySnapshotRequired('Relay requires a snapshot ($status)');
      case 413:
        throw RelayPayloadTooLarge('Relay payload is too large ($status)');
      case 426:
        throw RelayUpdateRequired('Relay requires an update ($status)');
      case 507:
        throw RelayQuotaExceeded('Relay quota is exceeded ($status)');
      default:
        throw RelayProtocolError('Relay returned status $status');
    }
  }

  Map<String, Object?> _object(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, Object?>;
    } on Object {
      throw RelayProtocolError('Relay response is not a JSON object');
    }
  }
}
