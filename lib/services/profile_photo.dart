import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'package:bagan_pilgrimage/services/app_settings.dart';

class ProfilePhoto {
  /// Legacy shared filenames. Every account pointed at the same file, so
  /// a new account inherited the previous account's photo and picking a
  /// photo overwrote it for everyone. New picks are stored per account;
  /// profiles saved before this keep pointing at the legacy file until
  /// that account picks a new photo.
  static const relativeName = 'profile_avatar.jpg';
  static const coverName = 'profile_cover.jpg';

  static String _ownerSuffix(String userId) {
    final safe = userId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return safe.isEmpty ? 'guest' : safe;
  }

  static String avatarFileNameFor(String userId) =>
      'profile_avatar_${_ownerSuffix(userId)}.jpg';

  static String coverFileNameFor(String userId) =>
      'profile_cover_${_ownerSuffix(userId)}.jpg';

  static String get _currentUserId => AppSettings.instance.accountKey;

  /// True when [url] is a local photo file belonging to [userId]
  /// (per-account filename). Legacy shared files
  /// (`profile_avatar.jpg`) and other accounts' files are not owned:
  /// carrying them into a switched/new account is how the previous
  /// account's profile/cover photo kept showing.
  static bool isOwnedBy(String url, String userId, {required bool cover}) {
    if (userId.isEmpty) return false;
    final path = url.startsWith('file:') ? url.substring(5) : url;
    final name = path.split(RegExp(r'[/\\]')).last;
    return name ==
        (cover ? coverFileNameFor(userId) : avatarFileNameFor(userId));
  }

  static Future<void> evict(String url) async {
    try {
      await provider(url)?.evict();
    } catch (_) {}
  }

  static Future<String> pickCompressedDataUrl() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 720,
      maxHeight: 720,
      imageQuality: 75,
    );
    if (picked == null) throw Exception('ပုံ မရွေးပါ။');
    final bytes = await File(picked.path).readAsBytes();
    if (bytes.length > 3_500_000) {
      throw Exception('ပုံ အရွယ်အစား ကြီးလွန်းသည်။');
    }
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  static Future<String> pickAndStore({
    ImageSource source = ImageSource.gallery,
  }) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 720,
      maxHeight: 720,
      imageQuality: 75,
    );
    if (picked == null) throw Exception('ပုံ မရွေးပါ။');
    final directory = await getApplicationDocumentsDirectory();
    final dest = File(
      '${directory.path}${Platform.pathSeparator}${avatarFileNameFor(_currentUserId)}',
    );
    await File(picked.path).copy(dest.path);
    return 'file:${dest.path}';
  }

  static Future<String> pickCoverAndStore({
    ImageSource source = ImageSource.gallery,
  }) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 900,
      imageQuality: 75,
    );
    if (picked == null) throw Exception('ပုံ မရွေးပါ။');
    final directory = await getApplicationDocumentsDirectory();
    final dest = File(
      '${directory.path}${Platform.pathSeparator}${coverFileNameFor(_currentUserId)}',
    );
    await File(picked.path).copy(dest.path);
    return 'file:${dest.path}';
  }

  static String preferLocalFile(String local, String remote) {
    if (local.startsWith('file:')) {
      final file = File(local.substring(5));
      if (file.existsSync()) return local;
    }
    if (remote.isNotEmpty) return remote;
    return local;
  }

  static ImageProvider? provider(String url, {int? cacheWidth}) {
    if (url.isEmpty) return null;
    if (url.startsWith('file:')) {
      final file = File(url.substring(5));
      if (file.existsSync()) return FileImage(file);
      return null;
    }
    if (url.startsWith('data:')) {
      final bytes = _bytesFromDataUrl(url);
      if (bytes == null) return null;
      return MemoryImage(bytes);
    }
    if (url.startsWith('http://') || url.startsWith('https://')) {
      final network = NetworkImage(url);
      // Decode at display size: story cards/avatars should not
      // decode full-resolution downloads (slow first paint).
      return cacheWidth == null
          ? network
          : ResizeImage(network, width: cacheWidth);
    }
    final file = File(url);
    if (file.existsSync()) return FileImage(file);
    return null;
  }

  static Future<String?> toApiUrl(String url) async {
    if (url.isEmpty) return null;
    if (url.startsWith('http://') ||
        url.startsWith('https://') ||
        url.startsWith('data:')) {
      return url;
    }
    final path = url.startsWith('file:') ? url.substring(5) : url;
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length > 5_000_000) return null;
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  static Uint8List? _bytesFromDataUrl(String url) {
    final comma = url.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(url.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }
}
