import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/app_strings.dart';
import 'router.dart';
import 'theme.dart';
import 'titlebar_theme.dart';

class FavouritesApp extends ConsumerWidget {
  const FavouritesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => AppStrings.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      supportedLocales: const [Locale('en'), Locale('ru'), Locale('ro')],
      localizationsDelegates: const [
        AppStringsDelegate(),
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: themeMode,
      builder: (context, child) {
        final systemDark =
            MediaQuery.platformBrightnessOf(context) == Brightness.dark;
        syncTitleBarTheme(
          dark:
              themeMode == ThemeMode.dark ||
              (themeMode == ThemeMode.system && systemDark),
        );
        return child!;
      },
      routerConfig: ref.watch(routerProvider),
    );
  }
}
