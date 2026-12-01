import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('media_kit loads libmpv and reads a file duration', (tester) async {
    MediaKit.ensureInitialized();

    final dir = Directory.systemTemp.createTempSync('phase0_media_');
    final file = File('${dir.path}/sample.mp4');
    final ffmpeg = await Process.run('ffmpeg', [
      '-y',
      '-f',
      'lavfi',
      '-i',
      'testsrc=duration=1:size=64x64:rate=10',
      '-pix_fmt',
      'yuv420p',
      file.path,
    ]);
    expect(ffmpeg.exitCode, 0, reason: ffmpeg.stderr.toString());

    final player = Player();
    try {
      await player.open(Media(file.path), play: false);
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(player.state.duration, greaterThan(Duration.zero));
    } finally {
      await player.dispose();
      dir.deleteSync(recursive: true);
    }
  });
}
