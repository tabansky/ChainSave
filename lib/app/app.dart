import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/app_strings.dart';
import '../core/settings/app_settings.dart';
import '../core/settings/settings_controller.dart';
import 'router.dart';
import 'theme.dart';
import 'titlebar_theme.dart';

class FavouritesApp extends ConsumerWidget {
  const FavouritesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    return MaterialApp.router(
      onGenerateTitle: (context) => AppStrings.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      supportedLocales: const [Locale('en'), Locale('ru'), Locale('ro')],
      localizationsDelegates: const [
        AppStringsDelegate(),
        ...GlobalMaterialLocalizations.delegates,
      ],
      locale: settings.language?.locale,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: settings.themeMode,
      builder: (context, child) {
        final systemDark =
            MediaQuery.platformBrightnessOf(context) == Brightness.dark;
        syncTitleBarTheme(
          dark: switch (settings.themeMode) {
            ThemeMode.dark => true,
            ThemeMode.light => false,
            ThemeMode.system => systemDark,
          },
        );
        return child!;
      },
      routerConfig: ref.watch(routerProvider),
    );
  }
}
