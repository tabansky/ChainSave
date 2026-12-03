import 'package:favourites/core/i18n/app_strings.dart';
import 'package:favourites/core/settings/app_settings.dart';
import 'package:favourites/core/sync/sync_controller.dart';
import 'package:favourites/shared/utils/sync_status.dart';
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

  test('every language has the sync strings', () {
    for (final language in AppLanguage.values) {
      final s = stringsFor(language);
      expect(s.sync, isNotEmpty);
      expect(s.syncStatusRepairNeeded, isNotEmpty);
      expect(s.recoverySecretTitle, isNotEmpty);
    }
  });

  test('syncStatusLabel maps every kind in every language', () {
    for (final language in AppLanguage.values) {
      final s = stringsFor(language);
      final labels = {
        for (final kind in SyncStatusKind.values) syncStatusLabel(s, kind),
      };
      expect(labels.length, SyncStatusKind.values.length);
      expect(labels.every((label) => label.isNotEmpty), isTrue);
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
