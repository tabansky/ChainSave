import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';
import 'titlebar_theme.dart';

class FavouritesApp extends ConsumerWidget {
  const FavouritesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Favourites',
      debugShowCheckedModeBanner: false,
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
