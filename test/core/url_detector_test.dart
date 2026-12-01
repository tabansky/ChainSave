import 'package:favourites/core/capture/url_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('detects only absolute http(s) URLs without spaces', () {
    expect(detectUrl('https://flutter.dev'), isNotNull);
    expect(detectUrl('http://example.com/a?b=1'), isNotNull);
    expect(detectUrl('flutter.dev'), isNull);
    expect(detectUrl('ftp://example.com'), isNull);
    expect(detectUrl('https://example.com/a b'), isNull);
  });
}
