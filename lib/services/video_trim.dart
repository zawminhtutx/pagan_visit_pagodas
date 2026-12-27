import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class VideoTrim {
  VideoTrim._();

  static const _channel = MethodChannel('bagan_pilgrimage/video');

  static Future<String?> trim({
    required String inputPath,
    required Duration start,
    required Duration end,
  }) async {
    final directory = await getTemporaryDirectory();
    final output =
        '${directory.path}/story_trim_${DateTime.now().microsecondsSinceEpoch}.mp4';
    try {
      final result = await _channel.invokeMethod<String>('trim', {
        'input': inputPath,
        'output': output,
        'startMs': start.inMilliseconds,
        'endMs': end.inMilliseconds,
      });
      return result ?? output;
    } on PlatformException {
      return null;
    }
  }
}
