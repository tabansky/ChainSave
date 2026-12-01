import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('favourites/titlebar_theme');

/// Matches the GTK window title bar to the Flutter theme.
Future<void> syncTitleBarTheme({required bool dark}) async {
  if (!Platform.isLinux) return;
  try {
    await _channel.invokeMethod<void>('setDarkTitleBar', dark);
  } on MissingPluginException {
    // Widget tests and non-GTK embedders have no title bar channel.
  }
}
