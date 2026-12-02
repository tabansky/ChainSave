import 'dart:typed_data';

import 'package:favourites/core/preview/link_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _htmlHeaders = {'content-type': 'text/html; charset=utf-8'};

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
      return http.Response.bytes([1, 2, 3], 200,
          headers: {'content-type': 'image/png'});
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

  test('returns null for HTML larger than 2 MB without fetching an image',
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
  });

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
