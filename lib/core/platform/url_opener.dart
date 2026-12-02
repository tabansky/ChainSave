import 'dart:io';

abstract interface class UrlOpener {
  Future<void> open(Uri url);
}

class OsUrlOpener implements UrlOpener {
  @override
  Future<void> open(Uri url) async {
    final (command, args) = switch (Platform.operatingSystem) {
      'linux' => ('xdg-open', [url.toString()]),
      'macos' => ('open', [url.toString()]),
      'windows' => ('cmd', ['/c', 'start', '', url.toString()]),
      _ => throw UnsupportedError('Opening links is not supported here'),
    };
    final result = await Process.run(command, args);
    if (result.exitCode != 0) {
      throw UrlOpenException('$command exited with ${result.exitCode}');
    }
  }
}

class UrlOpenException implements Exception {
  UrlOpenException(this.message);
  final String message;
  @override
  String toString() => message;
}
