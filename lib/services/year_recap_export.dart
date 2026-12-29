import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';

/// Encodes captured recap frames into an MP4 through the Android
/// MediaCodec channel (same channel as video trim), then shares it
/// or saves it to the gallery. Frames are PNG files named
/// `frame_0000.png`, `frame_0001.png`, ... in one directory.
abstract final class YearRecapExport {
  static const _channel = MethodChannel('bagan_pilgrimage/video');

  static const fps = 12;
  static const width = 720;
  static const height = 1280;

  static Future<Directory> framesDir(int year) async {
    final temp = await getTemporaryDirectory();
    final dir = Directory('${temp.path}/year-recap-$year-frames');
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    return dir;
  }

  static String framePath(Directory dir, int index) =>
      '${dir.path}/frame_${index.toString().padLeft(4, '0')}.png';

  /// Encode [frames] into `travelnote-recap-<year>.mp4` in the temp
  /// directory and return the file. Throws on non-Android / encoder
  /// failure so the page can say so instead of pretending.
  static Future<File> encode({
    required int year,
    required Directory frames,
  }) async {
    final temp = await getTemporaryDirectory();
    final output = File('${temp.path}/travelnote-recap-$year.mp4');
    if (await output.exists()) await output.delete();
    final result = await _channel.invokeMethod<String>('encodeFrames', {
      'framesDir': frames.path,
      'output': output.path,
      'fps': fps,
      'width': width,
      'height': height,
    });
    if (result == null || !await output.exists()) {
      throw StateError('recap encode failed');
    }
    return output;
  }

  static Future<void> share(File video, {required String text}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(video.path, mimeType: 'video/mp4')],
        text: text,
      ),
    );
  }

  /// Save to the phone gallery. Returns false when permission is
  /// denied.
  static Future<bool> saveToGallery(File video) async {
    final permission = await PhotoManager.requestPermissionExtend();
    if (permission != PermissionState.authorized &&
        permission != PermissionState.limited) {
      return false;
    }
    await PhotoManager.editor.saveVideo(video);
    return true;
  }
}
