import 'package:favourites/core/preview/link_preview.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('prefers Open Graph and resolves a relative image', () {
    final result = parseLinkPreview(
      '''
    <html><head>
      <meta property="og:title" content="OG title">
      <meta property="og:description" content="OG description">
      <meta property="og:image" content="/thumb.png">
      <meta property="og:site_name" content="Example">
      <title>HTML title</title>
    </head></html>
  ''',
      Uri.parse('https://example.org/articles/1'),
    );
    expect(result!.title, 'OG title');
    expect(result.description, 'OG description');
    expect(result.siteName, 'Example');
    expect(result.imageBytes, isNull);
  });

  test('uses Twitter tags when Open Graph is absent', () {
    final result = parseLinkPreview(
      '''
    <html><head>
      <meta name="twitter:title" content="Twitter title">
      <meta name="twitter:description" content="Twitter description">
      <meta name="twitter:image" content="/twitter.png">
    </head></html>
  ''',
      Uri.parse('https://example.org/'),
    );
    expect(result!.title, 'Twitter title');
    expect(result.description, 'Twitter description');
  });

  test('falls back to title and meta description', () {
    final result = parseLinkPreview(
      '''
    <html><head>
      <title> HTML title </title>
      <meta name="description" content=" Plain description ">
    </head></html>
  ''',
      Uri.parse('https://example.org/'),
    );
    expect(result!.title, 'HTML title');
    expect(result.description, 'Plain description');
    expect(result.siteName, isNull);
  });

  test('reads meta property names case-insensitively', () {
    final result = parseLinkPreview(
      '<meta property="OG:TITLE" content="Case title">',
      Uri.parse('https://example.org/'),
    );
    expect(result!.title, 'Case title');
  });

  test('returns null when no title is present', () {
    expect(
      parseLinkPreview(
        '<html><body><p>No metadata here</p></body></html>',
        Uri.parse('https://example.org/'),
      ),
      isNull,
    );
    expect(
      parseLinkPreview('', Uri.parse('https://example.org/')),
      isNull,
    );
  });

  test('truncates title to 300 and description to 1000 characters', () {
    final longTitle = 't' * 400;
    final longDescription = 'd' * 1500;
    final result = parseLinkPreview(
      '<title>$longTitle</title>'
      '<meta name="description" content="$longDescription">',
      Uri.parse('https://example.org/'),
    );
    expect(result!.title.length, 300);
    expect(result.description!.length, 1000);
  });
}
