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
    await future;
    await _repository.setThemeMode(mode);
    state = AsyncData(await _repository.load());
  }

  Future<void> setLanguage(AppLanguage? language) async {
    await future;
    await _repository.setLanguage(language);
    state = AsyncData(await _repository.load());
  }

  Future<void> setLinkPreviews(bool enabled) async {
    await future;
    await _repository.setLinkPreviews(enabled);
    state = AsyncData(await _repository.load());
  }
}

final settingsProvider =
    AsyncNotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);
