import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/settings/app_settings.dart';
import 'package:favourites/core/settings/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_database.dart';

void main() {
  test('round-trips values and defaults unknown rows', () async {
    final db = await createTestDatabase();
    final repo = AppSettingsRepository(db);
    expect(await repo.load(), const AppSettings());

    await repo.setThemeMode(ThemeMode.dark);
    await repo.setLanguage(AppLanguage.ro);
    await repo.setLinkPreviews(false);

    final loaded = await repo.load();
    expect(loaded.themeMode, ThemeMode.dark);
    expect(loaded.language, AppLanguage.ro);
    expect(loaded.linkPreviews, isFalse);
    await db.close();
  });

  test('malformed values fall back to defaults', () async {
    final db = await createTestDatabase();
    await db.into(db.appSettingRows).insert(
          AppSettingRowsCompanion.insert(key: 'theme_mode', value: 'neon'),
        );
    expect((await AppSettingsRepository(db).load()).themeMode, ThemeMode.system);
    await db.close();
  });

  test('setLanguage(null) clears the language row', () async {
    final db = await createTestDatabase();
    final repo = AppSettingsRepository(db);
    await repo.setLanguage(AppLanguage.ru);

    await repo.setLanguage(null);

    expect((await repo.load()).language, isNull);
    expect(await db.select(db.appSettingRows).get(), isEmpty);
    await db.close();
  });

  test('ignores unknown keys', () async {
    final db = await createTestDatabase();
    await db.into(db.appSettingRows).insert(
          AppSettingRowsCompanion.insert(key: 'future_key', value: 'anything'),
        );
    expect(await AppSettingsRepository(db).load(), const AppSettings());
    await db.close();
  });
}
