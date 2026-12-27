import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';

class PostMediaStore {
  PostMediaStore._();

  static const _galleryChannel = MethodChannel('bagan_pilgrimage/gallery');

  static Future<PostMedia?> pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 70,
    );
    if (picked == null) return null;
    return _store(picked, isVideo: false);
  }

  static Future<PostMedia?> pickVideo() async {
    final picked = await ImagePicker().pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 60),
    );
    if (picked == null) return null;
    return _store(picked, isVideo: true);
  }

  static Future<PostMedia?> pickGalleryMedia() async {
    if (Platform.isAndroid) {
      try {
        final raw = await _galleryChannel.invokeMethod<dynamic>('pick');
        if (raw == null) return null;
        if (raw is Map) {
          final path = raw['path']?.toString() ?? '';
          if (path.isEmpty) return null;
          final file = XFile(path);
          return _store(
            file,
            isVideo: raw['isVideo'] == true || _looksLikeVideo(file),
          );
        }
      } on MissingPluginException {
        // Fall through to image_picker on hosts without the channel.
      } on PlatformException {
        return null;
      }
    }
    final picked = await ImagePicker().pickMedia(
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 70,
      requestFullMetadata: false,
    );
    if (picked == null) return null;
    return _store(picked, isVideo: _looksLikeVideo(picked));
  }

  static bool _looksLikeVideo(XFile picked) {
    final mime = (picked.mimeType ?? '').toLowerCase();
    if (mime.startsWith('video/')) return true;
    if (mime.startsWith('image/')) return false;
    final name = picked.name.toLowerCase();
    final path = picked.path.toLowerCase();
    const videoExt = [
      '.mp4',
      '.mov',
      '.m4v',
      '.webm',
      '.avi',
      '.3gp',
      '.mkv',
      '.mpeg',
      '.mpg',
    ];
    return videoExt.any((ext) => name.endsWith(ext) || path.endsWith(ext));
  }

  static Future<PostMedia> _store(XFile picked, {required bool isVideo}) async {
    final directory = await getApplicationDocumentsDirectory();
    final name =
        'post_${DateTime.now().microsecondsSinceEpoch}${isVideo ? '.mp4' : '.jpg'}';
    final dest = File('${directory.path}${Platform.pathSeparator}$name');
    await File(picked.path).copy(dest.path);
    if (isVideo) {
      return PostMedia(url: 'file:${dest.path}', isVideo: true);
    }
    final bytes = await dest.readAsBytes();
    if (bytes.length <= 2_500_000) {
      return PostMedia(url: 'data:image/jpeg;base64,${base64Encode(bytes)}');
    }
    return PostMedia(url: 'file:${dest.path}');
  }
}
