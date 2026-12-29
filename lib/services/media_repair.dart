import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/user_journey.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/trip_media_store.dart';

/// Local-first resolution for post/trip media.
///
/// Media uploaded before the backend moved to Cloudflare R2 lived on
/// Render's ephemeral disk; those files are gone and their URLs now
/// return 404, while the media rows (and the owner's local moment
/// files) still exist. Every surface that rendered only the server
/// URL — post card, post detail gallery, route map, replay, profile
/// — showed a map with no photo/video, or a broken tile.
///
/// The fix is one shared resolver: match each server media item to
/// the owner's local moment (by clientId, then server id, then the
/// dead URL itself) and prefer the on-device `file:` copy. Local
/// moments belonging to the post's trip that the feed payload did
/// not embed are appended, so the strip/gallery/map show them even
/// when the payload carried no media at all. Other viewers have no
/// local match and keep the server URL; TripMomentSync re-uploads
/// the owner's file to repair the server copy (see
/// `TripMomentSync.noteBrokenUrl` / repair scan), after which the
/// server URL works for everyone again.

/// One local moment file that exists on this device.
class LocalMomentFile {
  const LocalMomentFile({
    required this.clientId,
    required this.fileUrl,
    this.serverId = '',
    this.remoteUrl = '',
    this.isVideo = false,
    this.latitude,
    this.longitude,
    this.capturedAt,
    this.serverTripId = '',
    this.tripLogId = '',
    this.sizeBytes,
  });

  /// Local moment id == the clientId sent on upload.
  final String clientId;

  /// `file:` URL of the on-device copy.
  final String fileUrl;
  final String serverId;

  /// Server URL recorded at upload time (may now be dead).
  final String remoteUrl;
  final bool isVideo;
  final double? latitude;
  final double? longitude;
  final DateTime? capturedAt;
  final String serverTripId;
  final String tripLogId;
  final int? sizeBytes;

  bool matches(PostMedia item) =>
      (clientId.isNotEmpty &&
          (item.clientId == clientId || item.id == clientId)) ||
      (serverId.isNotEmpty && item.id == serverId) ||
      (remoteUrl.isNotEmpty && item.url == remoteUrl) ||
      // Same stored file name under a different host/route (file
      // route vs R2 public URL): still the same moment.
      _sameFileName(remoteUrl, item.url);

  static bool _sameFileName(String a, String b) {
    String name(String url) =>
        Uri.tryParse(url)?.pathSegments.lastOrNull ?? '';
    final na = name(a);
    return na.isNotEmpty && na.contains('-') && na == name(b);
  }

  PostMedia toPostMedia() => PostMedia(
    id: serverId.isNotEmpty ? serverId : clientId,
    url: fileUrl,
    isVideo: isVideo,
    clientId: clientId,
    latitude: latitude,
    longitude: longitude,
    capturedAt: capturedAt,
  );
}

/// Pure core, for tests: swap in local files for matched items
/// (filling clientId/lat/lng/capturedAt the payload may have
/// dropped) and append [tripLocals] the payload did not embed.
/// Unmatched items pass through untouched, order preserved.
List<PostMedia> applyLocalMomentFiles(
  List<PostMedia> media,
  List<LocalMomentFile> locals, {
  List<LocalMomentFile> tripLocals = const [],
}) {
  final used = <String>{};
  final resolved = <PostMedia>[];
  for (final item in media) {
    LocalMomentFile? match;
    for (final local in locals) {
      if (local.matches(item)) {
        match = local;
        break;
      }
    }
    // Orphan trip_media file (log lost / other account bucket /
    // relativePath dropped): exact byte size + type is a strong
    // identity for a dead server row, but only when unique.
    if (match == null && item.needsRepair && (item.sizeBytes ?? 0) > 0) {
      final bySize = [
        for (final local in locals)
          if (!used.contains(local.clientId) &&
              !used.contains(local.fileUrl) &&
              local.sizeBytes == item.sizeBytes &&
              local.isVideo == item.isVideo)
            local,
      ];
      if (bySize.length == 1) match = bySize.single;
    }
    if (match == null) {
      resolved.add(item);
      continue;
    }
    used.add(match.clientId.isNotEmpty ? match.clientId : match.fileUrl);
    resolved.add(
      item.copyWith(
        url: match.fileUrl,
        clientId: item.clientId.isNotEmpty ? item.clientId : match.clientId,
        latitude: item.latitude ?? match.latitude,
        longitude: item.longitude ?? match.longitude,
        capturedAt: item.capturedAt ?? match.capturedAt,
      ),
    );
  }
  final extras = [
    for (final local in tripLocals)
      if (!used.contains(local.clientId) &&
              !used.contains(local.fileUrl) &&
          !resolved.any((item) => local.matches(item)))
        local,
  ]..sort(
    (a, b) => (a.capturedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
        .compareTo(b.capturedAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
  );
  return [...resolved, for (final extra in extras) extra.toPostMedia()];
}

class LocalMediaIndex {
  LocalMediaIndex._(this.all);

  final List<LocalMomentFile> all;

  static LocalMediaIndex? _cached;
  static Future<LocalMediaIndex>? _loading;

  /// Cached index of every local moment file on the device.
  /// Rebuilt when [invalidate] is called (capture/delete/sync) or
  /// after [maxAge]; resolving a card must never re-read the whole
  /// journey store per widget.
  static const maxAge = Duration(minutes: 2);
  static DateTime? _loadedAt;

  static void invalidate() {
    _cached = null;
    _loadedAt = null;
  }

  static Future<LocalMediaIndex> load({bool force = false}) {
    final cached = _cached;
    final loadedAt = _loadedAt;
    if (!force &&
        cached != null &&
        loadedAt != null &&
        DateTime.now().difference(loadedAt) < maxAge) {
      return Future.value(cached);
    }
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  static Future<LocalMediaIndex> _load() async {
    final files = <LocalMomentFile>[];
    final seen = <String>{};
    final seenPaths = <String>{};
    Future<void> collect(AppUserData app) async {
      for (final journey in app.cities.values) {
        for (final log in journey.tripLogs) {
          for (final moment in log.media) {
            if (moment.relativePath.isEmpty) continue;
            final file = await TripMediaStore.resolve(moment.relativePath);
            if (!await file.exists()) continue;
            if (!seen.add('${moment.id}|${file.path}')) continue;
            seenPaths.add(file.path);
            files.add(
              LocalMomentFile(
                clientId: moment.id,
                fileUrl: 'file:${file.path}',
                serverId: moment.serverId,
                remoteUrl: moment.remoteUrl,
                isVideo: moment.isVideo,
                latitude: moment.latitude,
                longitude: moment.longitude,
                capturedAt: moment.capturedAt,
                serverTripId: log.serverTripId,
                tripLogId: log.id,
                sizeBytes: moment.sizeBytes ?? await file.length(),
              ),
            );
          }
        }
      }
    }

    try {
      await collect(await JourneyStore.loadApp());
      // The old trip may live in another account/guest/legacy data
      // file after Gmail account switches: the moment file is still
      // on this device, but the current account's store has no log
      // for it, so matching (and heal) silently found nothing and
      // the tile stayed 'cannot open'. Scan sibling data files too;
      // matching is by exact clientId/serverId/dead URL.
      final docs = await getApplicationDocumentsDirectory();
      await for (final entity in docs.list()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (!name.startsWith('bagan_user_data') || !name.endsWith('.json')) {
          continue;
        }
        try {
          final decoded = jsonDecode(await entity.readAsString());
          if (decoded is Map) {
            await collect(
              AppUserData.fromJson(Map<String, dynamic>.from(decoded)),
            );
          }
        } catch (_) {}
      }
      // Orphan files directly under trip_media/: the file can
      // outlive its log entry (account switch, log rewrite,
      // relativePath dropped by a merge). Without this scan the
      // owner tile stayed 'cannot open' forever even though the
      // exact photo/video was still on the phone. Matched to a
      // dead server row by exact size+type (unique only).
      try {
        final root = await TripMediaStore.root();
        if (await root.exists()) {
          await for (final entity in root.list(recursive: true)) {
            if (entity is! File || seenPaths.contains(entity.path)) {
              continue;
            }
            final name = entity.uri.pathSegments.last;
            final dot = name.lastIndexOf('.');
            if (dot <= 0) continue;
            final ext = name.substring(dot + 1).toLowerCase();
            final isVideo = const {
              'mp4', 'mov', 'm4v', 'webm', 'avi', '3gp', 'mkv',
            }.contains(ext);
            final isPhoto = const {
              'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif',
            }.contains(ext);
            if (!isVideo && !isPhoto) continue;
            final micros = int.tryParse(name.substring(0, dot));
            files.add(
              LocalMomentFile(
                clientId: '',
                fileUrl: 'file:${entity.path}',
                isVideo: isVideo,
                capturedAt: micros == null
                    ? null
                    : DateTime.fromMicrosecondsSinceEpoch(micros),
                sizeBytes: await entity.length(),
              ),
            );
          }
        }
      } catch (_) {}
    } catch (_) {
      // No local data (fresh install): server URLs are used as-is.
    }
    final index = LocalMediaIndex._(files);
    _cached = index;
    _loadedAt = DateTime.now();
    return index;
  }

  /// Local moments belonging to [post]'s trip on this device.
  List<LocalMomentFile> forPost(TravelPost post) {
    final serverTripId = post.clipTripId.isNotEmpty
        ? post.clipTripId
        : (post.serverTripId ?? '');
    final tripLogId = post.tripLogId ?? '';
    if (serverTripId.isEmpty && tripLogId.isEmpty) return const [];
    return [
      for (final local in all)
        if ((serverTripId.isNotEmpty && local.serverTripId == serverTripId) ||
            (tripLogId.isNotEmpty && local.tripLogId == tripLogId))
          local,
    ];
  }

  /// [post.media] with local files preferred + this trip's local
  /// moments appended. The one call every surface should render.
  List<PostMedia> resolvePost(TravelPost post) => applyLocalMomentFiles(
    post.media,
    all,
    tripLocals: forPost(post),
  );

  /// Local file for a server moment (replay enrichment), by
  /// clientId/serverId/URL. Null when this device has no copy.
  LocalMomentFile? matchMoment(TripMedia moment) {
    for (final local in all) {
      if ((local.clientId.isNotEmpty && local.clientId == moment.id) ||
          (local.serverId.isNotEmpty && local.serverId == moment.serverId) ||
          (local.remoteUrl.isNotEmpty &&
              local.remoteUrl == moment.remoteUrl)) {
        return local;
      }
    }
    return null;
  }
}
