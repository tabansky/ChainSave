import 'dart:typed_data';

import 'package:favourites/core/db/app_database.dart';
import 'package:favourites/core/settings/app_settings.dart';
import 'package:favourites/core/settings/settings_controller.dart';
import 'package:favourites/core/settings/settings_repository.dart';
import 'package:favourites/core/store/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = await createTestDatabase();
    container = ProviderContainer.test(
      overrides: [databaseProvider.overrideWith((ref) async => db)],
    );
  });

  test('controller persists and exposes settings', () async {
    await container.read(settingsProvider.future);
    await container
        .read(settingsProvider.notifier)
        .setThemeMode(ThemeMode.light);
    expect(
      (await container.read(settingsProvider.future)).themeMode,
      ThemeMode.light,
    );
    expect((await AppSettingsRepository(db).load()).themeMode, ThemeMode.light);
  });

  test('language and link previews persist', () async {
    await container.read(settingsProvider.future);
    final controller = container.read(settingsProvider.notifier);

    await controller.setLanguage(AppLanguage.ro);
    await controller.setLinkPreviews(false);

    final loaded = await AppSettingsRepository(db).load();
    expect(loaded.language, AppLanguage.ro);
    expect(loaded.linkPreviews, isFalse);
    expect(await container.read(settingsProvider.future), loaded);
  });

  test('overlapping setters keep every field in memory', () async {
    await container.read(settingsProvider.future);
    final controller = container.read(settingsProvider.notifier);

    await Future.wait([
      controller.setThemeMode(ThemeMode.dark),
      controller.setLanguage(AppLanguage.ru),
    ]);

    final settings = await container.read(settingsProvider.future);
    expect(settings.themeMode, ThemeMode.dark);
    expect(settings.language, AppLanguage.ru);
  });

  test('storage usage aggregates every blob size', () async {
    for (final (id, size) in [('b1', 3), ('b2', 4)]) {
      await db
          .into(db.blobs)
          .insert(
            BlobsCompanion.insert(
              id: id,
              path: '$id.bin',
              sizeBytes: size,
              sha256: id * 32,
              key: Uint8List.fromList(List.filled(32, 1)),
              createdAt: 1,
            ),
          );
    }

    expect(await container.read(storageUsageProvider.future), 7);
  });
}
