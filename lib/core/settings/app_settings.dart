import 'package:material_ui/material_ui.dart';

enum AppLanguage { en, ru, ro }

extension AppLanguageX on AppLanguage {
  String get code => switch (this) {
    AppLanguage.en => 'en',
    AppLanguage.ru => 'ru',
    AppLanguage.ro => 'ro',
  };

  String get nativeName => switch (this) {
    AppLanguage.en => 'English',
    AppLanguage.ru => 'Русский',
    AppLanguage.ro => 'Română',
  };

  Locale get locale => Locale(code);
}

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.language,
    this.linkPreviews = true,
  });

  final ThemeMode themeMode;
  final AppLanguage? language;
  final bool linkPreviews;

  AppSettings copyWith({
    ThemeMode? themeMode,
    AppLanguage? language,
    bool clearLanguage = false,
    bool? linkPreviews,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      language: clearLanguage ? null : language ?? this.language,
      linkPreviews: linkPreviews ?? this.linkPreviews,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettings &&
          other.themeMode == themeMode &&
          other.language == language &&
          other.linkPreviews == linkPreviews);

  @override
  int get hashCode => Object.hash(themeMode, language, linkPreviews);
}
