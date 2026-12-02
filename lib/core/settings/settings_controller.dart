import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../store/providers.dart';
import 'app_settings.dart';
import 'settings_repository.dart';

class SettingsController extends AsyncNotifier<AppSettings> {
  late AppSettingsRepository _repository;

  @override
  Future<AppSettings> build() async {
    final db = await ref.watch(databaseProvider.future);
    _repository = AppSettingsRepository(db);
    return _repository.load();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final updated = (await future).copyWith(themeMode: mode);
    await _repository.setThemeMode(mode);
    state = AsyncData(updated);
  }

  Future<void> setLanguage(AppLanguage? language) async {
    final updated = (await future).copyWith(
      language: language,
      clearLanguage: language == null,
    );
    await _repository.setLanguage(language);
    state = AsyncData(updated);
  }

  Future<void> setLinkPreviews(bool enabled) async {
    final updated = (await future).copyWith(linkPreviews: enabled);
    await _repository.setLinkPreviews(enabled);
    state = AsyncData(updated);
  }
}

final settingsProvider =
    AsyncNotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);
