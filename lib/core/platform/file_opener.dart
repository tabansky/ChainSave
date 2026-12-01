import 'dart:io';

abstract interface class FileOpener {
  Future<void> open(File file);
}

class OsFileOpener implements FileOpener {
  @override
  Future<void> open(File file) async {
    final (command, args) = switch (Platform.operatingSystem) {
      'linux' => ('xdg-open', [file.path]),
      'macos' => ('open', [file.path]),
      'windows' => ('cmd', ['/c', 'start', '', file.path]),
      _ => throw UnsupportedError('Opening files is not supported here'),
    };
    final result = await Process.run(command, args);
    if (result.exitCode != 0) {
      throw FileOpenException('$command exited with ${result.exitCode}');
    }
  }
}

class FileOpenException implements Exception {
  FileOpenException(this.message);
  final String message;
  @override
  String toString() => message;
}
