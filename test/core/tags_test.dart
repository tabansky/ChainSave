import 'package:favourites/core/text/tags.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizes and deduplicates tags', () {
    expect(parseTags(' #Flutter, flutter  #DB '), ['flutter', 'db']);
    expect(normalizeTag('##Flutter'), 'flutter');
    expect(normalizeTag('#Привет'), 'привет');
    expect(normalizeTag('   '), '');
  });
}
