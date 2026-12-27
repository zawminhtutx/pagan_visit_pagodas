import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

class GalleryAccessResult {
  const GalleryAccessResult({
    required this.allowed,
    this.permanentlyDenied = false,
  });

  final bool allowed;
  final bool permanentlyDenied;
}

class GalleryAccess {
  GalleryAccess._();

  static Future<GalleryAccessResult> ensure() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return const GalleryAccessResult(allowed: true);
    }

    if (Platform.isIOS) {
      final photos = await Permission.photos.request();
      return GalleryAccessResult(
        allowed: photos.isGranted || photos.isLimited,
        permanentlyDenied: photos.isPermanentlyDenied,
      );
    }

    final statuses = await [Permission.photos, Permission.videos].request();
    if (_usable(statuses[Permission.photos]) ||
        _usable(statuses[Permission.videos])) {
      return const GalleryAccessResult(allowed: true);
    }

    final storage = await Permission.storage.request();
    if (_usable(storage)) {
      return const GalleryAccessResult(allowed: true);
    }

    final photos = statuses[Permission.photos] ?? PermissionStatus.denied;
    final videos = statuses[Permission.videos] ?? PermissionStatus.denied;
    return GalleryAccessResult(
      allowed: false,
      permanentlyDenied:
          photos.isPermanentlyDenied ||
          videos.isPermanentlyDenied ||
          storage.isPermanentlyDenied,
    );
  }

  static Future<bool> openSettings() => openAppSettings();

  static bool _usable(PermissionStatus? status) {
    if (status == null) return false;
    return status.isGranted || status.isLimited;
  }
}
