import 'package:favourites/core/i18n/app_strings.dart';
import 'package:favourites/core/settings/app_settings.dart';
import 'package:favourites/shared/utils/time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 2, 12);

  test('relative labels are localized', () {
    final item = DateTime(2026, 12, 1, 9);
    expect(
      formatTimestamp(item, now: now, strings: stringsFor(AppLanguage.en)),
      'Yesterday',
    );
    expect(
      formatTimestamp(item, now: now, strings: stringsFor(AppLanguage.ru)),
      'Вчера',
    );
    expect(
      formatTimestamp(item, now: now, strings: stringsFor(AppLanguage.ro)),
      'Ieri',
    );
  });

  test('older dates stay numeric in every locale', () {
    final item = DateTime(2026, 11, 3, 9);
    for (final language in AppLanguage.values) {
      expect(
        formatTimestamp(item, now: now, strings: stringsFor(language)),
        '03.11.2026',
      );
    }
  });
}
