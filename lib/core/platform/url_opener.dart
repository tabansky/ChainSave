import 'dart:io';

abstract interface class UrlOpener {
  Future<void> open(Uri url);
}

class OsUrlOpener implements UrlOpener {
  @override
  Future<void> open(Uri url) async {
    if (url.scheme != 'http' && url.scheme != 'https') {
      throw ArgumentError.value(url, 'url', 'Only http(s) URLs can be opened');
    }
    final target = url.toString();
    final (command, args) = switch (Platform.operatingSystem) {
      'linux' => ('xdg-open', [target]),
      'macos' => ('open', [target]),
      // cmd /c start re-parses the URL, so '&', '|', '^', '<' and '>' become
      // shell operators. rundll32 passes the URL to the shell API directly.
      'windows' => ('rundll32', ['url.dll,FileProtocolHandler', target]),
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
