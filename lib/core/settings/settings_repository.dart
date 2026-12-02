import 'package:material_ui/material_ui.dart';

import '../db/app_database.dart';
import 'app_settings.dart';

class AppSettingsRepository {
  AppSettingsRepository(this.db);

  final AppDatabase db;

  static const _themeModeKey = 'theme_mode';
  static const _languageKey = 'language';
  static const _linkPreviewsKey = 'link_previews';

  Future<AppSettings> load() async {
    final rows = await db.select(db.appSettingRows).get();
    final values = {for (final row in rows) row.key: row.value};
    return AppSettings(
      themeMode: ThemeMode.values
              .where((mode) => mode.name == values[_themeModeKey])
              .firstOrNull ??
          ThemeMode.system,
      language: AppLanguage.values
          .where((language) => language.code == values[_languageKey])
          .firstOrNull,
      linkPreviews: switch (values[_linkPreviewsKey]) {
        '0' => false,
        _ => true,
      },
    );
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _write(_themeModeKey, mode.name);

  Future<void> setLanguage(AppLanguage? language) {
    if (language == null) {
      return (db.delete(db.appSettingRows)
            ..where((t) => t.key.equals(_languageKey)))
          .go();
    }
    return _write(_languageKey, language.code);
  }

  Future<void> setLinkPreviews(bool enabled) =>
      _write(_linkPreviewsKey, enabled ? '1' : '0');

  Future<void> _write(String key, String value) =>
      db.into(db.appSettingRows).insertOnConflictUpdate(
            AppSettingRowsCompanion.insert(key: key, value: value),
          );
}
