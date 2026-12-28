import 'dart:io';
import 'dart:math' as math;

import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/services/trip_media_store.dart';
import 'package:bagan_pilgrimage/services/trip_moment_sync.dart';

/// Relive-style auto-added trip moments: photos/videos already in the
/// phone gallery whose capture time (MediaStore DATE_TAKEN / EXIF via
/// photo_manager's createDateTime) falls inside the trip window are
/// offered in a preview at finish (and on demand during the trip);
/// the user taps "-" to remove unwanted ones, and only the kept ones
/// are copied into trip media storage and synced as trip moments
/// with their original capturedAt.
///
/// The matching/removal rules are pure functions/classes below so
/// they are unit-tested without a device gallery; [GalleryMoments]
/// is the thin photo_manager wrapper around them.

/// One gallery photo/video that could become a trip moment.
class GalleryCandidate {
  const GalleryCandidate({
    required this.assetId,
    required this.isVideo,
    required this.capturedAt,
    this.latitude,
    this.longitude,
    this.durationSec,
    this.title = '',
  });

  final String assetId;
  final bool isVideo;
  final DateTime capturedAt;
  final double? latitude;
  final double? longitude;
  final int? durationSec;
  final String title;

  bool get hasLocation =>
      latitude != null &&
      longitude != null &&
      latitude!.abs() > 0.0001 &&
      longitude!.abs() > 0.0001;
}

/// Picks the candidates that belong to a trip: captured inside
/// [startedAt]..[endedAt] (plus a small [grace] for clock/EXIF
/// rounding at the edges), not already a moment of this trip, not
/// previously removed by the user, and — when the candidate carries
/// GPS and the trip has a track — within [maxTrackDistanceMeters]
/// of the recorded route, so a photo taken elsewhere at the same
/// time (e.g. received from a friend) is not auto-added. Candidates
/// without GPS are accepted on time alone. Result is oldest first.
List<GalleryCandidate> selectGalleryMoments({
  required List<GalleryCandidate> candidates,
  required DateTime startedAt,
  required DateTime endedAt,
  List<TripMedia> existingMedia = const [],
  List<String> excludedAssetIds = const [],
  List<TripTrackPoint> track = const [],
  Duration grace = const Duration(minutes: 1),
  double maxTrackDistanceMeters = 2000,
}) {
  final from = startedAt.subtract(grace);
  final to = endedAt.add(grace);
  final existingAssets = {
    for (final item in existingMedia)
      if (item.sourceAssetId.isNotEmpty) item.sourceAssetId,
  };
  final excluded = excludedAssetIds.toSet();
  final seen = <String>{};
  final selected = <GalleryCandidate>[];
  for (final candidate in candidates) {
    if (candidate.assetId.isEmpty || !seen.add(candidate.assetId)) continue;
    if (candidate.capturedAt.isBefore(from) ||
        candidate.capturedAt.isAfter(to)) {
      continue;
    }
    if (existingAssets.contains(candidate.assetId) ||
        excluded.contains(candidate.assetId)) {
      continue;
    }
    if (candidate.hasLocation && track.isNotEmpty) {
      final nearest = nearestTrackDistanceMeters(
        candidate.latitude!,
        candidate.longitude!,
        track,
      );
      if (nearest != null && nearest > maxTrackDistanceMeters) continue;
    }
    selected.add(candidate);
  }
  selected.sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
  return selected;
}

/// Great-circle distance in metres, or null for an empty track.
double? nearestTrackDistanceMeters(
  double latitude,
  double longitude,
  List<TripTrackPoint> track,
) {
  double? best;
  for (final point in track) {
    if (!point.isValid) continue;
    final distance = haversineMeters(
      latitude,
      longitude,
      point.latitude,
      point.longitude,
    );
    if (best == null || distance < best) best = distance;
  }
  return best;
}

double haversineMeters(
  double lat1,
  double lng1,
  double lat2,
  double lng2,
) {
  const earthRadius = 6371000.0;
  final dLat = _radians(lat2 - lat1);
  final dLng = _radians(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(lat1)) *
          math.cos(_radians(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _radians(double degrees) => degrees * math.pi / 180;

/// Where the trip was at [at], interpolated between track points.
/// Auto-added moments without their own GPS get this position, so
/// replay shows them at the right place on the route. Null when the
/// trip has no usable track.
({double latitude, double longitude})? trackPositionAt(
  List<TripTrackPoint> track,
  DateTime at,
) {
  final points = [for (final point in track) if (point.isValid) point]
    ..sort((a, b) => a.at.compareTo(b.at));
  if (points.isEmpty) return null;
  if (!at.isAfter(points.first.at)) {
    return (latitude: points.first.latitude, longitude: points.first.longitude);
  }
  if (!at.isBefore(points.last.at)) {
    return (latitude: points.last.latitude, longitude: points.last.longitude);
  }
  for (var i = 1; i < points.length; i++) {
    final before = points[i - 1];
    final after = points[i];
    if (at.isAfter(after.at)) continue;
    final spanMs = after.at.difference(before.at).inMilliseconds;
    final fraction = spanMs <= 0
        ? 0.0
        : at.difference(before.at).inMilliseconds / spanMs;
    return (
      latitude: before.latitude + (after.latitude - before.latitude) * fraction,
      longitude:
          before.longitude + (after.longitude - before.longitude) * fraction,
    );
  }
  return (latitude: points.last.latitude, longitude: points.last.longitude);
}

/// Preview state: every offered candidate starts included; tapping
/// "-" removes it. [removedAssetIds] is what gets persisted on the
/// trip so removed items are never re-offered or posted.
class GalleryMomentSelection {
  GalleryMomentSelection(List<GalleryCandidate> offered)
    : _included = [...offered];

  final List<GalleryCandidate> _included;
  final List<String> _removedAssetIds = [];

  List<GalleryCandidate> get included => List.unmodifiable(_included);
  List<String> get removedAssetIds => List.unmodifiable(_removedAssetIds);
  bool get isEmpty => _included.isEmpty;

  void remove(String assetId) {
    final index = _included.indexWhere((item) => item.assetId == assetId);
    if (index < 0) return;
    _included.removeAt(index);
    if (!_removedAssetIds.contains(assetId)) _removedAssetIds.add(assetId);
  }
}

enum GalleryScanStatus {
  /// Full gallery access; candidates are complete for the window.
  authorized,

  /// Limited access (iOS selected photos / Android 14 partial):
  /// only the user-selected subset could be scanned.
  limited,

  /// Permission denied/restricted: no scan; manual picker fallback.
  denied,
}

class GalleryScanResult {
  const GalleryScanResult({
    required this.status,
    this.candidates = const [],
    this.assetsById = const {},
    this.truncated = false,
  });

  final GalleryScanStatus status;
  final List<GalleryCandidate> candidates;

  /// Live gallery assets for thumbnails/import, by candidate id.
  final Map<String, AssetEntity> assetsById;

  /// True when more matched than [GalleryMoments.maxCandidates].
  final bool truncated;
}

class GalleryMoments {
  GalleryMoments._();

  static const maxCandidates = 100;
  static const _deniedDismissedKey = 'gallery_auto_denied_dismissed';

  /// Whether the user already dismissed the denied-permission
  /// explanation, so finishing a trip does not nag every time. The
  /// manual gallery attach stays available either way.
  static Future<bool> deniedDismissed() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_deniedDismissedKey) ?? false;
  }

  static Future<void> markDeniedDismissed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_deniedDismissedKey, true);
  }

  static Future<void> openSettings() => PhotoManager.openSetting();

  /// iOS limited access: let the user widen the selected set.
  static Future<void> presentLimited() async {
    try {
      await PhotoManager.presentLimited();
    } catch (_) {
      // Android / older iOS: nothing to present.
    }
  }

  /// Requests photo-library permission and scans the gallery for
  /// [log]'s window ([startedAt]..[endedAt], default now). Never
  /// throws: denial or a platform error returns
  /// [GalleryScanStatus.denied] and finishing continues without
  /// auto-added moments.
  static Future<GalleryScanResult> scan(
    TripLog log, {
    DateTime? endedAt,
  }) async {
    try {
      final permission = await PhotoManager.requestPermissionExtend();
      final status = switch (permission) {
        PermissionState.authorized => GalleryScanStatus.authorized,
        PermissionState.limited => GalleryScanStatus.limited,
        _ => GalleryScanStatus.denied,
      };
      if (status == GalleryScanStatus.denied) {
        return const GalleryScanResult(status: GalleryScanStatus.denied);
      }
      final end = endedAt ?? DateTime.now();
      // Query a little wider than the trip; selectGalleryMoments
      // applies the exact window/grace/dedupe/GPS rules.
      final filter = FilterOptionGroup(
        createTimeCond: DateTimeCond(
          min: log.startedAt.subtract(const Duration(minutes: 5)),
          max: end.add(const Duration(minutes: 5)),
        ),
        orders: const [
          OrderOption(type: OrderOptionType.createDate, asc: true),
        ],
      );
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        onlyAll: true,
        filterOption: filter,
      );
      if (paths.isEmpty) return GalleryScanResult(status: status);
      final assets = await paths.first.getAssetListPaged(
        page: 0,
        size: maxCandidates * 3,
      );
      final byId = <String, AssetEntity>{};
      final raw = <GalleryCandidate>[];
      for (final asset in assets) {
        if (asset.type != AssetType.image && asset.type != AssetType.video) {
          continue;
        }
        byId[asset.id] = asset;
        raw.add(
          GalleryCandidate(
            assetId: asset.id,
            isVideo: asset.type == AssetType.video,
            // MediaStore DATE_TAKEN / EXIF time on Android, PHAsset
            // creation date on iOS — the moment it was taken, not
            // when it was downloaded into the gallery.
            capturedAt: asset.createDateTime,
            durationSec: asset.type == AssetType.video && asset.duration > 0
                ? asset.duration
                : null,
            title: asset.title ?? '',
          ),
        );
      }
      final selected = selectGalleryMoments(
        candidates: raw,
        startedAt: log.startedAt,
        endedAt: end,
        existingMedia: log.media,
        excludedAssetIds: log.excludedGalleryAssetIds,
        track: log.track,
      );
      final kept = selected.take(maxCandidates).toList();
      return GalleryScanResult(
        status: status,
        candidates: kept,
        assetsById: {
          for (final candidate in kept)
            if (byId[candidate.assetId] != null)
              candidate.assetId: byId[candidate.assetId]!,
        },
        truncated: selected.length > kept.length,
      );
    } catch (_) {
      return const GalleryScanResult(status: GalleryScanStatus.denied);
    }
  }

  /// Copies one kept candidate into trip media storage and builds
  /// its moment (original capturedAt; GPS from the candidate when
  /// known, otherwise the trip's position at that time). The moment
  /// is queued for upload like an in-app capture. Returns null when
  /// the gallery file can no longer be read (e.g. limited access was
  /// revoked between preview and confirm).
  static Future<TripMedia?> importCandidate({
    required TripLog log,
    required GalleryCandidate candidate,
    required AssetEntity asset,
  }) async {
    final file = await asset.file;
    if (file == null || !await file.exists()) return null;
    final relative = await TripMediaStore.import(
      file,
      tripId: log.id,
      extension: _extensionFor(candidate, file),
    );
    var sizeBytes = 0;
    try {
      sizeBytes = await file.length();
    } catch (_) {}
    final position = candidate.hasLocation
        ? (latitude: candidate.latitude!, longitude: candidate.longitude!)
        : trackPositionAt(log.track, candidate.capturedAt);
    return TripMedia(
      // Deterministic id: re-importing after a crash/retry updates
      // the same server moment (clientId) instead of duplicating.
      id: 'gallery-${candidate.assetId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}',
      kind: candidate.isVideo ? TripMediaKind.video : TripMediaKind.photo,
      relativePath: relative,
      capturedAt: candidate.capturedAt,
      latitude: position?.latitude,
      longitude: position?.longitude,
      durationSec: candidate.durationSec,
      sizeBytes: sizeBytes > 0 ? sizeBytes : null,
      syncError: sizeBytes > TripMomentSync.maxUploadBytes ? 'tooLarge' : '',
      sourceAssetId: candidate.assetId,
    );
  }

  static String _extensionFor(GalleryCandidate candidate, File file) {
    for (final name in [candidate.title, file.path]) {
      final dot = name.lastIndexOf('.');
      if (dot >= 0 && dot < name.length - 1) {
        final ext = name.substring(dot + 1).toLowerCase();
        if (RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext)) return ext;
      }
    }
    return candidate.isVideo ? 'mp4' : 'jpg';
  }
}
