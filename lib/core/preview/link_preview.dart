import 'dart:convert';
import 'dart:typed_data';

import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

class LinkMetadata {
  const LinkMetadata({
    required this.title,
    this.description,
    this.siteName,
    this.imageBytes,
    this.imageMimeType,
  });

  final String title;
  final String? description;
  final String? siteName;
  final Uint8List? imageBytes;
  final String? imageMimeType;
}

abstract interface class LinkPreviewService {
  Future<LinkMetadata?> fetch(Uri url);
}

class HttpLinkPreviewService implements LinkPreviewService {
  HttpLinkPreviewService({
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  static const _userAgent = 'Favourites/1.0';
  static const _maxHtmlBytes = 2 * 1024 * 1024;
  static const _maxImageBytes = 1024 * 1024;
  static const _imageTypes = {
    'image/png',
    'image/jpeg',
    'image/webp',
    'image/gif',
  };

  final http.Client _client;
  final Duration timeout;

  @override
  Future<LinkMetadata?> fetch(Uri url) async {
    if (url.scheme != 'http' && url.scheme != 'https') {
      throw ArgumentError.value(url, 'url', 'Only http(s) URLs are supported');
    }
    try {
      final response = await _get(
        url,
        accept: 'text/html,application/xhtml+xml',
      );
      final mediaType = _mediaType(response.headers['content-type']);
      if (!_isSuccess(response.statusCode) ||
          (mediaType != 'text/html' && mediaType != 'application/xhtml+xml')) {
        return null;
      }
      final htmlBytes = await _read(response, _maxHtmlBytes);
      if (htmlBytes == null) return null;
      final parsed = _parseLinkPreview(
        utf8.decode(htmlBytes, allowMalformed: true),
        response.request?.url ?? url,
      );
      if (parsed == null) return null;

      final imageUrl = parsed.imageUrl;
      if (imageUrl == null) return parsed.metadata;
      final image = await _fetchImage(imageUrl);
      if (image == null) return parsed.metadata;
      return LinkMetadata(
        title: parsed.metadata.title,
        description: parsed.metadata.description,
        siteName: parsed.metadata.siteName,
        imageBytes: image.bytes,
        imageMimeType: image.mimeType,
      );
    } catch (_) {
      return null;
    }
  }

  Future<_FetchedImage?> _fetchImage(Uri url) async {
    try {
      final response = await _get(url, accept: 'image/*');
      if (!_isSuccess(response.statusCode)) return null;
      final mimeType = _mediaType(response.headers['content-type']);
      if (!_imageTypes.contains(mimeType)) return null;
      final bytes = await _read(response, _maxImageBytes);
      if (bytes == null) return null;
      return _FetchedImage(bytes, mimeType);
    } catch (_) {
      // A missing image should not discard otherwise usable metadata.
      return null;
    }
  }

  Future<http.StreamedResponse> _get(Uri url, {required String accept}) {
    final request = http.Request('GET', url)
      ..headers['user-agent'] = _userAgent
      ..headers['accept'] = accept
      ..maxRedirects = 3;
    return _client.send(request).timeout(timeout);
  }

  Future<Uint8List?> _read(http.StreamedResponse response, int maxBytes) async {
    final contentLength = response.contentLength;
    if (contentLength != null && contentLength > maxBytes) {
      await response.stream.listen(null).cancel();
      return null;
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(timeout)) {
      if (bytes.length + chunk.length > maxBytes) {
        // Leaving the loop cancels the subscription, aborting the download.
        return null;
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }
}

class _FetchedImage {
  const _FetchedImage(this.bytes, this.mimeType);
  final Uint8List bytes;
  final String mimeType;
}

bool _isSuccess(int statusCode) => statusCode >= 200 && statusCode < 300;

String _mediaType(String? contentType) =>
    (contentType ?? '').split(';').first.trim().toLowerCase();

// Public metadata deliberately drops the image URL; the service needs it to
// download the bytes, so it uses the internal variant below.
LinkMetadata? parseLinkPreview(String htmlSource, Uri baseUrl) =>
    _parseLinkPreview(htmlSource, baseUrl)?.metadata;

_ParsedLink? _parseLinkPreview(String htmlSource, Uri baseUrl) {
  final document = html_parser.parse(htmlSource);
  final meta = <String, String>{};
  for (final element in document.querySelectorAll('meta')) {
    final key = (element.attributes['property'] ?? element.attributes['name'])
        ?.trim()
        .toLowerCase();
    final content = element.attributes['content']?.trim();
    if (key == null || key.isEmpty || content == null || content.isEmpty) {
      continue;
    }
    meta.putIfAbsent(key, () => content);
  }

  final title = _limit(
    meta['og:title'] ??
        meta['twitter:title'] ??
        document.querySelector('title')?.text,
    300,
  );
  if (title == null) return null;

  final description = _limit(
    meta['og:description'] ??
        meta['twitter:description'] ??
        meta['description'],
    1000,
  );
  final siteName = _limit(meta['og:site_name'], 300);
  final image = meta['og:image'] ?? meta['twitter:image'];
  Uri? imageUrl;
  if (image != null) {
    try {
      imageUrl = baseUrl.resolve(image);
    } catch (_) {
      // A malformed image URL must not discard the text metadata.
      imageUrl = null;
    }
  }

  return _ParsedLink(
    LinkMetadata(title: title, description: description, siteName: siteName),
    imageUrl,
  );
}

String? _limit(String? value, int maxLength) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed.length > maxLength ? trimmed.substring(0, maxLength) : trimmed;
}

class _ParsedLink {
  const _ParsedLink(this.metadata, this.imageUrl);
  final LinkMetadata metadata;
  final Uri? imageUrl;
}
