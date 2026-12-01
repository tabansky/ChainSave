import 'package:favourites/core/search/search_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('builds normalized search text from every field', () {
    final text = buildSearchText(
      text: 'Flutter Architecture',
      url: 'https://flutter.dev',
      title: 'Flutter',
      domain: 'flutter.dev',
      tags: ['Mobile'],
      fileNames: ['Spec.PDF'],
    );
    expect(text, contains('flutter architecture'));
    expect(text, contains('https://flutter.dev'));
    expect(text, contains('mobile'));
    expect(text, contains('spec.pdf'));
  });
}
