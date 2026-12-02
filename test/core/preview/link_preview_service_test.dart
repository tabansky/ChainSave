import 'dart:async';
import 'dart:typed_data';

import 'package:favourites/core/preview/link_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _htmlHeaders = {'content-type': 'text/html; charset=utf-8'};

/// MockClient does not follow redirects itself; this wrapper lets the test
/// exercise the service's use of the final response URL.
class _RedirectingClient extends http.BaseClient {
  _RedirectingClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    var current = request;
    var response = await _inner.send(current);
    for (var i = 0; i < 3 && response.isRedirect; i++) {
      final location = response.headers['location'];
      if (location == null) break;
      current = http.Request(current.method, current.url.resolve(location))
        ..headers.addAll(request.headers);
      response = await _inner.send(current);
    }
    return response;
  }
}

void main() {
  test('fetches HTML then the image with limits and a custom UA', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/') {
        return http.Response(
          '<meta property="og:title" content="T">'
          '<meta property="og:image" content="/i.png">',
          200,
          headers: _htmlHeaders,
        );
      }
      return http.Response.bytes(
        [1, 2, 3],
        200,
        headers: {'content-type': 'image/png'},
      );
    });
    final service = HttpLinkPreviewService(client: client);
    final metadata = await service.fetch(Uri.parse('https://example.org/'));
    expect(metadata!.title, 'T');
    expect(metadata.imageBytes, [1, 2, 3]);
    expect(metadata.imageMimeType, 'image/png');
    expect(requests.first.headers['user-agent'], 'Favourites/1.0');
    expect(requests.last.url, Uri.parse('https://example.org/i.png'));
  });

  test('returns null on an HTTP error status', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('not found', 404, headers: _htmlHeaders);
    });
    final service = HttpLinkPreviewService(client: client);
    expect(await service.fetch(Uri.parse('https://example.org/')), isNull);
    expect(requests, hasLength(1));
  });

  test(
    'returns null for HTML larger than 2 MB without fetching an image',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response(
          'a' * (2 * 1024 * 1024 + 1),
          200,
          headers: _htmlHeaders,
        );
      });
      final service = HttpLinkPreviewService(client: client);
      expect(await service.fetch(Uri.parse('https://example.org/')), isNull);
      expect(requests, hasLength(1));
    },
  );

  test('drops an image larger than 1 MB but keeps the title', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/') {
        return http.Response(
          '<meta property="og:title" content="Still here">'
          '<meta property="og:image" content="/big.png">',
          200,
          headers: _htmlHeaders,
        );
      }
      return http.Response.bytes(
        Uint8List(1024 * 1024 + 1),
        200,
        headers: {'content-type': 'image/png'},
      );
    });
    final service = HttpLinkPreviewService(client: client);
    final metadata = await service.fetch(Uri.parse('https://example.org/'));
    expect(metadata!.title, 'Still here');
    expect(metadata.imageBytes, isNull);
    expect(metadata.imageMimeType, isNull);
  });

  test('ignores an image response with a non-image content type', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/') {
        return http.Response(
          '<meta property="og:title" content="Still here">'
          '<meta property="og:image" content="/page.html">',
          200,
          headers: _htmlHeaders,
        );
      }
      return http.Response('<html></html>', 200, headers: _htmlHeaders);
    });
    final service = HttpLinkPreviewService(client: client);
    final metadata = await service.fetch(Uri.parse('https://example.org/'));
    expect(metadata!.title, 'Still here');
    expect(metadata.imageBytes, isNull);
  });

  test('aborts a chunked HTML body that exceeds the limit', () async {
    final aborted = Completer<void>();
    Stream<List<int>> body() async* {
      try {
        for (var i = 0; i < 5; i++) {
          yield Uint8List(1024 * 1024);
        }
      } finally {
        if (!aborted.isCompleted) aborted.complete();
      }
    }

    final client = MockClient.streaming(
      (request, bodyStream) async =>
          http.StreamedResponse(body(), 200, headers: _htmlHeaders),
    );
    final service = HttpLinkPreviewService(client: client);
    expect(await service.fetch(Uri.parse('https://example.org/')), isNull);
    expect(aborted.isCompleted, isTrue);
  });

  test('resolves a relative image against the post-redirect URL', () async {
    final imageRequests = <Uri>[];
    final inner = MockClient((request) async {
      if (request.url.path == '/start') {
        return http.Response(
          '',
          302,
          headers: {'location': '/final/'},
          request: request,
          isRedirect: true,
        );
      }
      if (request.url.path == '/final/') {
        return http.Response(
          '<meta property="og:title" content="T">'
          '<meta property="og:image" content="thumb.png">',
          200,
          headers: _htmlHeaders,
          request: request,
        );
      }
      imageRequests.add(request.url);
      return http.Response.bytes(
        [1, 2],
        200,
        headers: {'content-type': 'image/png'},
        request: request,
      );
    });
    final service = HttpLinkPreviewService(client: _RedirectingClient(inner));

    final metadata = await service.fetch(
      Uri.parse('https://example.org/start'),
    );

    expect(metadata!.title, 'T');
    expect(metadata.imageBytes, [1, 2]);
    expect(
      imageRequests.single,
      Uri.parse('https://example.org/final/thumb.png'),
    );
  });

  test('keeps text metadata when og:image is malformed', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        '<meta property="og:title" content="Still here">'
        '<meta property="og:description" content="Description">'
        '<meta property="og:image" content="http://[::1">',
        200,
        headers: _htmlHeaders,
        request: request,
      );
    });
    final service = HttpLinkPreviewService(client: client);

    final metadata = await service.fetch(Uri.parse('https://example.org/'));

    expect(metadata!.title, 'Still here');
    expect(metadata.description, 'Description');
    expect(metadata.imageBytes, isNull);
    expect(requests, hasLength(1));
  });

  test('accepts application/xhtml+xml when it is offered', () async {
    final client = MockClient(
      (request) async => http.Response(
        '<meta property="og:title" content="XHTML">',
        200,
        headers: {'content-type': 'application/xhtml+xml'},
        request: request,
      ),
    );
    final service = HttpLinkPreviewService(client: client);

    final metadata = await service.fetch(Uri.parse('https://example.org/'));

    expect(metadata!.title, 'XHTML');
  });

  test('rejects a non-http(s) URL before making any request', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('', 200, headers: _htmlHeaders);
    });
    final service = HttpLinkPreviewService(client: client);
    await expectLater(
      service.fetch(Uri.parse('ftp://example.org/')),
      throwsArgumentError,
    );
    expect(requests, isEmpty);
  });
}
