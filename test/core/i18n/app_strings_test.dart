import 'package:favourites/core/i18n/app_strings.dart';
import 'package:favourites/core/settings/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every language implements every member', () {
    for (final language in AppLanguage.values) {
      final strings = stringsFor(language);
      expect(strings.appTitle, isNotEmpty);
      expect(strings.itemsSaved(1), isNotEmpty);
      expect(strings.itemsSaved(2), isNotEmpty);
      expect(strings.weekdayShort(1), isNotEmpty);
      expect(strings.weekdayShort(7), isNotEmpty);
    }
  });

  test('Russian and Romanian differ from English', () {
    expect(stringsFor(AppLanguage.ru).settingsTitle, isNot('Settings'));
    expect(stringsFor(AppLanguage.ro).settingsTitle, isNot('Settings'));
  });

  test('pinned translations match', () {
    final ru = stringsFor(AppLanguage.ru);
    expect(ru.settingsTitle, 'Настройки');
    expect(ru.appearance, 'Оформление');
    expect(ru.language, 'Язык');
    expect(ru.privacy, 'Приватность');
    expect(ru.storage, 'Хранилище');
    expect(ru.yesterday, 'Вчера');
    expect(
      [for (var day = 1; day <= 7; day++) ru.weekdayShort(day)],
      ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'],
    );

    final ro = stringsFor(AppLanguage.ro);
    expect(ro.settingsTitle, 'Setări');
    expect(ro.appearance, 'Aspect');
    expect(ro.language, 'Limbă');
    expect(ro.privacy, 'Confidențialitate');
    expect(ro.storage, 'Stocare');
    expect(ro.yesterday, 'Ieri');
    expect(
      [for (var day = 1; day <= 7; day++) ro.weekdayShort(day)],
      ['Lu', 'Ma', 'Mi', 'Jo', 'Vi', 'Sâ', 'Du'],
    );
  });
}
