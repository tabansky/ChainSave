import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'identity.dart';
import 'relay_auth.dart';
import 'sync_crypto.dart';

/// Base type for backend API failures.
class BackendException implements Exception {
  BackendException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => '$runtimeType: $message';
}

class BackendUnauthorized extends BackendException {
  BackendUnauthorized(super.message, {super.statusCode, super.code});
}

class BackendForbidden extends BackendException {
  BackendForbidden(super.message, {super.statusCode, super.code});
}

class BackendNotFound extends BackendException {
  BackendNotFound(super.message, {super.statusCode, super.code});
}

class BackendConflict extends BackendException {
  BackendConflict(super.message, {super.statusCode, super.code});
}

class BackendRateLimited extends BackendException {
  BackendRateLimited(super.message, {super.statusCode, super.code});
}

class BackendUnavailable extends BackendException {
  BackendUnavailable(super.message, {super.statusCode, super.code});
}

class BackendProtocolError extends BackendException {
  BackendProtocolError(super.message, {super.statusCode, super.code});
}

/// Decodes a backend JSON object response or throws [BackendProtocolError].
Map<String, Object?> decodeBackendObject(http.Response response) {
  try {
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;
  } on Object {
    throw BackendProtocolError('Backend response is not a JSON object');
  }
}

/// Sends signed (or bearer) HTTP requests to a backend server.
class SignedHttp {
  SignedHttp({
    required this.baseUrl,
    required this.identity,
    required this.crypto,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 15),
  }) : _httpClient = httpClient ?? http.Client();

  final Uri baseUrl;
  final IdentityState identity;
  final SyncCrypto crypto;
  final Duration timeout;
  final http.Client _httpClient;

  /// Sends a device-signed request.
  Future<http.Response> send(
    String method,
    Uri uri,
    List<int> body, {
    String? contentType,
  }) => _send(
    method,
    uri,
    body,
    headers: buildRelayAuthHeaders(
      identity: identity,
      crypto: crypto,
      method: method,
      requestUri: uri,
      body: body,
    ),
    contentType: contentType,
  );

  /// Sends a bearer request without device authentication headers.
  Future<http.Response> sendPublic(
    String method,
    Uri uri,
    List<int> body, {
    String? contentType,
  }) => _send(method, uri, body, headers: const {}, contentType: contentType);

  Future<http.Response> _send(
    String method,
    Uri uri,
    List<int> body, {
    required Map<String, String> headers,
    String? contentType,
  }) async {
    try {
      final request = http.Request(method, uri)
        ..headers.addAll({
          ...headers,
          'Content-Type': contentType ?? 'application/json',
        })
        ..bodyBytes = body;
      final streamed = await _httpClient.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _throwForStatus(response);
      }
      return response;
    } on SocketException catch (error) {
      throw BackendUnavailable('Backend is unreachable: $error');
    } on TimeoutException {
      throw BackendUnavailable('Backend request timed out');
    } on http.ClientException catch (error) {
      throw BackendUnavailable('Backend request failed: $error');
    }
  }

  Never _throwForStatus(http.Response response) {
    final status = response.statusCode;
    final code = _errorCode(response);
    final message =
        'Backend returned status $status${code == null ? '' : ' ($code)'}';
    throw switch (status) {
      401 => BackendUnauthorized(message, statusCode: status, code: code),
      403 => BackendForbidden(message, statusCode: status, code: code),
      404 => BackendNotFound(message, statusCode: status, code: code),
      409 => BackendConflict(message, statusCode: status, code: code),
      429 => BackendRateLimited(message, statusCode: status, code: code),
      >= 500 => BackendUnavailable(message, statusCode: status, code: code),
      _ => BackendProtocolError(message, statusCode: status, code: code),
    };
  }

  String? _errorCode(http.Response response) {
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is Map<String, Object?>) {
        final code = json['error'];
        if (code is String) return code;
      }
    } on Object {
      return null;
    }
    return null;
  }
}
