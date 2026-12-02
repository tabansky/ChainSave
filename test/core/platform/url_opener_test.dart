import 'package:favourites/core/platform/url_opener.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rejects non-http(s) schemes before opening anything', () async {
    final opener = OsUrlOpener();
    await expectLater(
      opener.open(Uri.parse('mailto:someone@example.org')),
      throwsArgumentError,
    );
    await expectLater(
      opener.open(Uri.parse('javascript:alert(1)')),
      throwsArgumentError,
    );
  });
}
