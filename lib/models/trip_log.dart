import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';

enum TripStatus { ready, tracking, paused, completed, cancelled }

/// Where a [TripLog] came from: a planned route, or started from wherever
/// the user currently was ("start a trip from here").
enum TripOrigin { route, here }

/// Server-sync state for a trip started from here. Route trips stay
/// [TripSyncState.local]; they are published through the existing post flow.
enum TripSyncState { local, pendingStart, synced, pendingFinish, pendingCancel }

enum TripMediaKind { photo, video }

/// One photo/video moment captured during a trip.
///
/// Local-first: [relativePath] points into TripMediaStore on this device
/// and is what replay plays. When the trip has a server id and the user
/// is logged in, the moment also syncs to
/// `POST/GET/DELETE /trips/:id/media` (see TripMomentSync); the server
/// copy is described by [serverId] + [remoteUrl]. Moments that only
/// exist on the server (another phone, reinstall) have an empty
/// [relativePath] and replay from [remoteUrl].
class TripMedia {
  const TripMedia({
    required this.id,
    required this.kind,
    required this.relativePath,
    required this.capturedAt,
    this.latitude,
    this.longitude,
    this.caption = '',
    this.durationSec,
    this.remoteUrl = '',
    this.serverId = '',
    this.syncPending = true,
    this.syncAttempts = 0,
    this.syncNextRetryAt,
    this.syncError = '',
    this.sizeBytes,
    this.sourceAssetId = '',
    this.serverFileMissing = false,
  });

  factory TripMedia.fromJson(Map<String, dynamic> json) => TripMedia(
    id: json['id']?.toString() ?? '',
    kind: _kindFrom(json['kind'] ?? json['type']),
    relativePath: json['relativePath']?.toString() ?? '',
    capturedAt:
        DateTime.tryParse(json['capturedAt']?.toString() ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
    latitude: (json['latitude'] as num? ?? json['lat'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num? ?? json['lng'] as num?)?.toDouble(),
    caption: json['caption']?.toString() ?? '',
    durationSec: (json['durationSec'] as num?)?.toInt(),
    remoteUrl: json['remoteUrl']?.toString() ?? json['url']?.toString() ?? '',
    serverId: json['serverId']?.toString() ?? '',
    // Media saved before moment sync existed has no flag; treat it as
    // queued so it uploads once its trip has a server id.
    syncPending: json['syncPending'] != false,
    syncAttempts: (json['syncAttempts'] as num?)?.toInt() ?? 0,
    syncNextRetryAt: DateTime.tryParse(
      json['syncNextRetryAt']?.toString() ?? '',
    )?.toLocal(),
    syncError: json['syncError']?.toString() ?? '',
    sizeBytes: (json['sizeBytes'] as num?)?.toInt(),
    sourceAssetId: json['sourceAssetId']?.toString() ?? '',
  );

  /// Server moment shape: `{id, clientId, type: photo|video, url,
  /// capturedAt, lat, lng, caption, durationSec}`. The local [id] stays
  /// the clientId so a moment keeps one identity across devices; the
  /// server row id goes in [serverId] (used for DELETE).
  factory TripMedia.fromServerJson(Map<String, dynamic> json) {
    final clientId = json['clientId']?.toString() ?? '';
    final serverId = json['id']?.toString() ?? '';
    return TripMedia(
      id: clientId.isNotEmpty ? clientId : serverId,
      kind: _kindFrom(json['type'] ?? json['kind']),
      relativePath: '',
      capturedAt:
          DateTime.tryParse(json['capturedAt']?.toString() ?? '')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      latitude: (json['lat'] as num? ?? json['latitude'] as num?)?.toDouble(),
      longitude: (json['lng'] as num? ?? json['longitude'] as num?)
          ?.toDouble(),
      caption: json['caption']?.toString() ?? '',
      durationSec: (json['durationSec'] as num?)?.toInt(),
      remoteUrl: json['url']?.toString() ?? '',
      serverId: serverId,
      syncPending: false,
      serverFileMissing:
          json['needsRepair'] == true || json['mediaAvailable'] == false,
    );
  }

  static TripMediaKind _kindFrom(Object? raw) =>
      raw?.toString().toLowerCase() == 'video'
      ? TripMediaKind.video
      : TripMediaKind.photo;

  /// Local id, sent to the server as `clientId` so re-uploading after a
  /// lost response does not duplicate the moment.
  final String id;
  final TripMediaKind kind;

  /// Path relative to TripMediaStore root, '' for server-only moments.
  final String relativePath;
  final DateTime capturedAt;
  final double? latitude;
  final double? longitude;
  final String caption;

  /// Video length in seconds when known (probed at capture); null for
  /// photos and for videos captured before this field existed.
  final int? durationSec;

  /// Server URL of the uploaded file, '' until synced.
  final String remoteUrl;

  /// Server row id, '' until synced.
  final String serverId;

  /// True while this moment still needs uploading. Only meaningful when
  /// the trip has a server id; route trips stay local-only.
  final bool syncPending;

  /// Offline-queue bookkeeping, persisted with the trip so the queue
  /// survives an app restart exactly where it left off:
  /// [syncAttempts] failed uploads so far, [syncNextRetryAt] the
  /// earliest automatic retry (exponential backoff, see
  /// TripMomentSync), [syncError] the last failure as a short code
  /// ('tooLarge', 'missingFile', 'http413', 'network', ...), and
  /// [sizeBytes] the local file size when known (checked against the
  /// server's upload cap before trying).
  final int syncAttempts;
  final DateTime? syncNextRetryAt;
  final String syncError;
  final int? sizeBytes;

  /// Gallery asset id when auto-added from the phone gallery
  /// (Relive-style); '' for in-app captures. Dedupes re-scans so the
  /// same gallery photo is never imported twice for one trip.
  final String sourceAssetId;

  /// Server payload said the backing file is gone (needsRepair).
  /// Transient (not persisted): mergedWithServer turns it into a
  /// queued re-upload when this device still has the local file.
  final bool serverFileMissing;

  /// Queued but will not upload without the user changing something
  /// (file too large for the server, file gone, server rejected it
  /// permanently). Shown in the UI instead of retrying forever.
  bool get isSyncBlocked =>
      syncPending &&
      (syncError == 'tooLarge' ||
          syncError == 'missingFile' ||
          // Server Premium gate: uploading again only helps after
          // upgrading (manual Retry clears the block), so do not
          // auto-retry it forever.
          syncError == 'premiumRequired' ||
          // Re-upload accepted but server kept the dead file URL;
          // retrying only helps after the backend replaces lost
          // files on re-upload (manual Retry clears the block).
          syncError == 'repairRejected' ||
          syncError.startsWith('http4'));

  bool get hasLocation =>
      latitude != null && longitude != null && latitude != 0 && longitude != 0;
  LatLng? get point => hasLocation ? LatLng(latitude!, longitude!) : null;
  bool get isVideo => kind == TripMediaKind.video;
  bool get isSynced => serverId.isNotEmpty || remoteUrl.isNotEmpty;

  TripMedia copyWith({
    String? relativePath,
    double? latitude,
    double? longitude,
    String? caption,
    int? durationSec,
    String? remoteUrl,
    String? serverId,
    bool? syncPending,
    int? syncAttempts,
    DateTime? syncNextRetryAt,
    bool clearSyncNextRetryAt = false,
    String? syncError,
    int? sizeBytes,
    String? sourceAssetId,
  }) => TripMedia(
    id: id,
    kind: kind,
    relativePath: relativePath ?? this.relativePath,
    capturedAt: capturedAt,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    caption: caption ?? this.caption,
    durationSec: durationSec ?? this.durationSec,
    remoteUrl: remoteUrl ?? this.remoteUrl,
    serverId: serverId ?? this.serverId,
    syncPending: syncPending ?? this.syncPending,
    syncAttempts: syncAttempts ?? this.syncAttempts,
    syncNextRetryAt: clearSyncNextRetryAt
        ? null
        : syncNextRetryAt ?? this.syncNextRetryAt,
    syncError: syncError ?? this.syncError,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    sourceAssetId: sourceAssetId ?? this.sourceAssetId,
  );

  /// Fills server-known fields from [server] without losing the local
  /// file or a locally known duration/caption.
  TripMedia mergedWithServer(TripMedia server) {
    // A moment queued for dead-server-file repair must stay queued
    // when the GET merge sees its (still dead) server row —
    // otherwise the merge marks it synced and the lost file is
    // never re-uploaded. It clears only via a successful upload
    // returning a live URL (see TripMomentSync._uploadOne).
    final repairing =
        (syncPending &&
            (syncError == 'serverFileMissing' ||
                syncError == 'repairRejected') &&
            server.remoteUrl == remoteUrl) ||
        // Backend now reports needsRepair/mediaAvailable=false in
        // the payload: queue the owner re-upload immediately when
        // the local file exists, even if this moment looked synced
        // (or was blocked as repairRejected before the backend
        // learned to replace dead files on re-upload).
        (server.serverFileMissing && relativePath.isNotEmpty);
    return copyWith(
      latitude: latitude ?? server.latitude,
      longitude: longitude ?? server.longitude,
      caption: caption.isNotEmpty ? caption : server.caption,
      durationSec: durationSec ?? server.durationSec,
      // Never overwrite an on-device file: URL (post-detail gallery
      // copies) with the server URL, which may be the dead one.
      remoteUrl: remoteUrl.startsWith('file:')
          ? remoteUrl
          : (server.remoteUrl.isNotEmpty ? server.remoteUrl : remoteUrl),
      serverId: server.serverId.isNotEmpty ? server.serverId : serverId,
      syncPending: repairing ? true : false,
      syncAttempts: repairing ? syncAttempts : 0,
      clearSyncNextRetryAt: !repairing,
      syncError: repairing
          ? (syncError == 'serverFileMissing' ? syncError : 'serverFileMissing')
          : '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': isVideo ? 'video' : 'photo',
    'relativePath': relativePath,
    'capturedAt': capturedAt.toUtc().toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'caption': caption,
    'durationSec': durationSec,
    'remoteUrl': remoteUrl,
    'serverId': serverId,
    'syncPending': syncPending,
    'syncAttempts': syncAttempts,
    'syncNextRetryAt': syncNextRetryAt?.toUtc().toIso8601String(),
    'syncError': syncError,
    'sizeBytes': sizeBytes,
    'sourceAssetId': sourceAssetId,
  };

  /// Metadata fields for `POST /trips/:id/media` (sent as multipart
  /// form fields alongside the file; see ApiClient.uploadTripMoment).
  Map<String, String> toServerFields() => {
    'clientId': id,
    'type': isVideo ? 'video' : 'photo',
    'capturedAt': capturedAt.toUtc().toIso8601String(),
    if (latitude != null) 'lat': latitude.toString(),
    if (longitude != null) 'lng': longitude.toString(),
    'caption': caption,
    if (durationSec != null) 'durationSec': durationSec.toString(),
  };
}

class TripTrackPoint {
  const TripTrackPoint({
    required this.latitude,
    required this.longitude,
    required this.at,
  });

  factory TripTrackPoint.fromJson(Map<String, dynamic> json) => TripTrackPoint(
    latitude:
        (json['lat'] as num?)?.toDouble() ??
        (json['latitude'] as num?)?.toDouble() ??
        0,
    longitude:
        (json['lng'] as num?)?.toDouble() ??
        (json['longitude'] as num?)?.toDouble() ??
        0,
    at:
        DateTime.tryParse(
          (json['at'] ??
                  json['recordedAt'] ??
                  json['timestamp'] ??
                  json['createdAt'] ??
                  '')
              .toString(),
        )?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );

  bool get isValid => latitude.abs() > 0.0001 && longitude.abs() > 0.0001;

  /// Server upload shape for `POST /trips/:id/track-points/batch`.
  /// Both coordinate spellings and both timestamp spellings are sent
  /// so either backend naming reads the same point.
  Map<String, dynamic> toServerJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'lat': latitude,
    'lng': longitude,
    'recordedAt': at.toUtc().toIso8601String(),
    'at': at.toUtc().toIso8601String(),
  };

  final double latitude;
  final double longitude;
  final DateTime at;

  LatLng get point => LatLng(latitude, longitude);

  Map<String, dynamic> toJson() => {
    'lat': latitude,
    'lng': longitude,
    'at': at.toUtc().toIso8601String(),
  };
}

class TripLog {
  const TripLog({
    required this.id,
    required this.routeId,
    required this.routeName,
    required this.mode,
    required this.startedAt,
    required this.status,
    this.endedAt,
    this.pausedAt,
    this.runningSince,
    this.stillSince,
    this.autoPaused = false,
    this.movingMs = 0,
    this.pausedMs = 0,
    this.distanceMeters = 0,
    this.lastLatitude,
    this.lastLongitude,
    this.lastAt,
    this.track = const [],
    this.media = const [],
    this.origin = TripOrigin.route,
    this.startLatitude,
    this.startLongitude,
    this.startPlaceName = '',
    this.endLatitude,
    this.endLongitude,
    this.endPlaceName = '',
    this.serverTripId = '',
    this.visibility = 'PRIVATE',
    this.caption = '',
    this.syncState = TripSyncState.local,
    this.trackSyncPending = false,
    this.excludedGalleryAssetIds = const [],
  });

  factory TripLog.start({
    required String id,
    required String routeId,
    required String routeName,
    required TransportMode mode,
    required DateTime now,
    TripOrigin origin = TripOrigin.route,
    double? startLatitude,
    double? startLongitude,
    String startPlaceName = '',
    String visibility = 'PRIVATE',
    TripSyncState syncState = TripSyncState.local,
  }) => TripLog(
    id: id,
    routeId: routeId,
    routeName: routeName,
    mode: mode,
    startedAt: now,
    status: TripStatus.ready,
    origin: origin,
    startLatitude: startLatitude,
    startLongitude: startLongitude,
    startPlaceName: startPlaceName,
    lastLatitude: startLatitude,
    lastLongitude: startLongitude,
    lastAt: startLatitude == null ? null : now,
    visibility: visibility,
    syncState: syncState,
  );

  factory TripLog.fromJson(Map<String, dynamic> json) => TripLog(
    id: json['id']?.toString() ?? '',
    routeId: json['routeId']?.toString() ?? '',
    routeName: json['routeName']?.toString() ?? '',
    mode: TransportMode.fromId(json['mode']?.toString()),
    startedAt:
        DateTime.tryParse(json['startedAt']?.toString() ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
    endedAt: DateTime.tryParse(json['endedAt']?.toString() ?? '')?.toLocal(),
    pausedAt: DateTime.tryParse(json['pausedAt']?.toString() ?? '')?.toLocal(),
    runningSince: DateTime.tryParse(
      json['runningSince']?.toString() ?? '',
    )?.toLocal(),
    stillSince: DateTime.tryParse(
      json['stillSince']?.toString() ?? '',
    )?.toLocal(),
    status: _statusFrom(json['status']?.toString()),
    autoPaused: json['autoPaused'] == true,
    movingMs: (json['movingMs'] as num?)?.toInt() ?? 0,
    pausedMs: (json['pausedMs'] as num?)?.toInt() ?? 0,
    distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
    lastLatitude: (json['lastLatitude'] as num?)?.toDouble(),
    lastLongitude: (json['lastLongitude'] as num?)?.toDouble(),
    lastAt: DateTime.tryParse(json['lastAt']?.toString() ?? '')?.toLocal(),
    track: [
      for (final item in json['track'] as List? ?? const [])
        if (item is Map)
          TripTrackPoint.fromJson(Map<String, dynamic>.from(item)),
    ],
    media: [
      for (final item in json['media'] as List? ?? const [])
        if (item is Map) TripMedia.fromJson(Map<String, dynamic>.from(item)),
    ],
    origin: json['origin'] == 'here' ? TripOrigin.here : TripOrigin.route,
    startLatitude: (json['startLatitude'] as num?)?.toDouble(),
    startLongitude: (json['startLongitude'] as num?)?.toDouble(),
    startPlaceName: json['startPlaceName']?.toString() ?? '',
    endLatitude: (json['endLatitude'] as num?)?.toDouble(),
    endLongitude: (json['endLongitude'] as num?)?.toDouble(),
    endPlaceName: json['endPlaceName']?.toString() ?? '',
    serverTripId: json['serverTripId']?.toString() ?? '',
    visibility: json['visibility']?.toString().isNotEmpty == true
        ? json['visibility'].toString()
        : 'PRIVATE',
    caption: json['caption']?.toString() ?? '',
    syncState: _syncStateFrom(json['syncState']?.toString()),
    trackSyncPending: json['trackSyncPending'] == true,
    excludedGalleryAssetIds: [
      for (final item in json['excludedGalleryAssetIds'] as List? ?? const [])
        if (item.toString().isNotEmpty) item.toString(),
    ],
  );

  final String id;
  final String routeId;
  final String routeName;
  final TransportMode mode;
  final DateTime startedAt;
  final DateTime? endedAt;
  final DateTime? pausedAt;
  final DateTime? runningSince;
  final DateTime? stillSince;
  final TripStatus status;
  final bool autoPaused;
  final int movingMs;
  final int pausedMs;
  final double distanceMeters;
  final double? lastLatitude;
  final double? lastLongitude;
  final DateTime? lastAt;
  final List<TripTrackPoint> track;
  final List<TripMedia> media;
  final TripOrigin origin;
  final double? startLatitude;
  final double? startLongitude;
  final String startPlaceName;
  final double? endLatitude;
  final double? endLongitude;
  final String endPlaceName;

  /// Id of the matching server trip (from `POST /trips/start`), '' until
  /// the start has synced. The local [id] is sent as `clientId`.
  final String serverTripId;

  /// Server visibility value: PRIVATE, FRIENDS or PUBLIC.
  final String visibility;

  /// Auto-generated blog caption confirmed (and possibly edited) in
  /// the finish share prompt. Saved locally for offline/guest trips
  /// and synced as the trip post / replay-Clip caption.
  final String caption;
  final TripSyncState syncState;

  /// True while the recorded track (with timestamps) still needs
  /// uploading to the server trip, so route replay works for trips
  /// that are not on this device. Set on finish, cleared after a
  /// successful track-points upload; retried by JourneySync.
  final bool trackSyncPending;

  /// Gallery asset ids the user removed with "-" in the auto-add
  /// preview. Persisted so a later gallery scan (during trip or at
  /// finish) never re-adds a photo/video the user rejected; removed
  /// items stay out of replay, post and Clip.
  final List<String> excludedGalleryAssetIds;

  bool get isFromHere => origin == TripOrigin.here;
  bool get isCancelled => status == TripStatus.cancelled;
  bool get needsSync =>
      syncState == TripSyncState.pendingStart ||
      syncState == TripSyncState.pendingFinish ||
      syncState == TripSyncState.pendingCancel;
  LatLng? get startPoint => startLatitude != null && startLongitude != null
      ? LatLng(startLatitude!, startLongitude!)
      : null;
  LatLng? get endPoint => endLatitude != null && endLongitude != null
      ? LatLng(endLatitude!, endLongitude!)
      : null;

  bool get isOpen =>
      status == TripStatus.ready ||
      status == TripStatus.tracking ||
      status == TripStatus.paused;
  bool get isReady => status == TripStatus.ready;
  bool get isPaused => status == TripStatus.paused;
  bool get hasStarted =>
      status == TripStatus.tracking || status == TripStatus.paused;
  LatLng? get lastPoint => lastLatitude != null && lastLongitude != null
      ? LatLng(lastLatitude!, lastLongitude!)
      : null;

  /// Moments still waiting to upload (offline queue), and how many
  /// of those are blocked until the user acts. Drives the pending
  /// badges in tracking / ongoing-trip / detail UI.
  int get pendingMediaCount =>
      media.where((item) => item.syncPending && item.relativePath.isNotEmpty).length;
  int get blockedMediaCount =>
      media.where((item) => item.isSyncBlocked).length;

  List<TripMedia> get timeline {
    final items = [...media]
      ..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
    return items;
  }

  Duration movingDurationAt(DateTime now) {
    // A prepared (ready) trip has not started yet: its clock must
    // stay at zero however long the ready map was open.
    if (isReady) return Duration.zero;
    var ms = movingMs;
    if (status == TripStatus.tracking && runningSince != null) {
      ms += now.difference(runningSince!).inMilliseconds;
    }
    return Duration(milliseconds: ms < 0 ? 0 : ms);
  }

  Duration pausedDurationAt(DateTime now) {
    var ms = pausedMs;
    if (status == TripStatus.paused && pausedAt != null) {
      ms += now.difference(pausedAt!).inMilliseconds;
    }
    return Duration(milliseconds: ms < 0 ? 0 : ms);
  }

  /// Wall-clock time since the trip started, until it ended (or [now]).
  /// Unlike [movingDurationAt] this keeps counting while paused, which is
  /// what the ongoing-trip card shows.
  Duration elapsedDurationAt(DateTime now) {
    // Ready = prepared but Start not tapped yet. startedAt is only
    // the preparation time until TripEngine.begin restamps it, so
    // never count the waiting time as trip time.
    if (isReady) return Duration.zero;
    final end = endedAt ?? now;
    final ms = end.difference(startedAt).inMilliseconds;
    return Duration(milliseconds: ms < 0 ? 0 : ms);
  }

  double get distanceKm => distanceMeters / 1000;

  Map<String, dynamic> toJson() => {
    'id': id,
    'routeId': routeId,
    'routeName': routeName,
    'mode': mode.id,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'endedAt': endedAt?.toUtc().toIso8601String(),
    'pausedAt': pausedAt?.toUtc().toIso8601String(),
    'runningSince': runningSince?.toUtc().toIso8601String(),
    'stillSince': stillSince?.toUtc().toIso8601String(),
    'status': status.name,
    'autoPaused': autoPaused,
    'movingMs': movingMs,
    'pausedMs': pausedMs,
    'distanceMeters': distanceMeters,
    'lastLatitude': lastLatitude,
    'lastLongitude': lastLongitude,
    'lastAt': lastAt?.toUtc().toIso8601String(),
    'track': [for (final point in track) point.toJson()],
    'media': [for (final item in media) item.toJson()],
    'origin': origin.name,
    'startLatitude': startLatitude,
    'startLongitude': startLongitude,
    'startPlaceName': startPlaceName,
    'endLatitude': endLatitude,
    'endLongitude': endLongitude,
    'endPlaceName': endPlaceName,
    'serverTripId': serverTripId,
    'visibility': visibility,
    'caption': caption,
    'syncState': syncState.name,
    'trackSyncPending': trackSyncPending,
    'excludedGalleryAssetIds': excludedGalleryAssetIds,
  };

  /// Keeps server-sync fields from [existing] when this copy does not have
  /// them yet. The background keep-alive isolate persists its own copy of
  /// the log; without this it could wipe a server id that the main isolate
  /// had just stored, or a pending finish/cancel queued for retry.
  /// [trackSyncAuthoritative] is set only by the sync path that just
  /// uploaded the track: its cleared flag must win, or the retry
  /// would re-upload forever. Stale copies keep the queued flag.
  TripLog preserveSyncFieldsFrom(
    TripLog existing, {
    bool trackSyncAuthoritative = false,
  }) {
    if (existing.id != id) return this;
    var next = this;
    if (next.serverTripId.isEmpty && existing.serverTripId.isNotEmpty) {
      next = next.copyWith(serverTripId: existing.serverTripId);
    }
    if (next.startPlaceName.isEmpty && existing.startPlaceName.isNotEmpty) {
      next = next.copyWith(
        startLatitude: existing.startLatitude,
        startLongitude: existing.startLongitude,
        startPlaceName: existing.startPlaceName,
      );
    }
    if (next.endPlaceName.isEmpty && existing.endPlaceName.isNotEmpty) {
      next = next.copyWith(
        endLatitude: existing.endLatitude,
        endLongitude: existing.endLongitude,
        endPlaceName: existing.endPlaceName,
      );
    }
    // Moment sync metadata stored by the main isolate must survive a
    // stale copy (keep-alive isolate / tracker) persisting its older
    // media list, or already-uploaded moments would queue again.
    // Moments missing from this copy are not resurrected: a delete in
    // trip detail stays deleted.
    if (existing.media.isNotEmpty && next.media.isNotEmpty) {
      final storedById = {for (final item in existing.media) item.id: item};
      var changed = false;
      final mergedMedia = <TripMedia>[];
      for (final item in next.media) {
        final stored = storedById[item.id];
        if (stored != null && stored.isSynced && !item.isSynced) {
          changed = true;
          mergedMedia.add(item.mergedWithServer(stored));
        } else if (stored != null &&
            stored.syncAttempts > item.syncAttempts) {
          // Keep the queue's backoff state: a stale copy persisting
          // must not reset the retry clock and hammer the server.
          changed = true;
          mergedMedia.add(
            item.copyWith(
              syncAttempts: stored.syncAttempts,
              syncNextRetryAt: stored.syncNextRetryAt,
              syncError: stored.syncError,
              sizeBytes: stored.sizeBytes,
            ),
          );
        } else {
          mergedMedia.add(item);
        }
      }
      if (changed) next = next.copyWith(media: mergedMedia);
    }
    // Gallery exclusions only ever grow: a stale copy must not
    // resurrect a moment the user removed in the preview.
    final excluded = {...next.excludedGalleryAssetIds, ...existing.excludedGalleryAssetIds};
    if (excluded.length != next.excludedGalleryAssetIds.length) {
      next = next.copyWith(excludedGalleryAssetIds: excluded.toList());
    }
    if (next.caption.isEmpty && existing.caption.isNotEmpty) {
      next = next.copyWith(caption: existing.caption);
    }
    if (!trackSyncAuthoritative &&
        existing.trackSyncPending &&
        !next.trackSyncPending) {
      next = next.copyWith(trackSyncPending: true);
    }
    final existingPendingTerminal =
        existing.syncState == TripSyncState.pendingFinish ||
        existing.syncState == TripSyncState.pendingCancel;
    if (existingPendingTerminal &&
        next.syncState != TripSyncState.synced &&
        !existing.isOpen) {
      next = next.copyWith(syncState: existing.syncState);
    }
    return next;
  }

  TripLog copyWith({
    TransportMode? mode,
    DateTime? startedAt,
    DateTime? endedAt,
    DateTime? pausedAt,
    DateTime? runningSince,
    DateTime? stillSince,
    TripStatus? status,
    bool? autoPaused,
    int? movingMs,
    int? pausedMs,
    double? distanceMeters,
    double? lastLatitude,
    double? lastLongitude,
    DateTime? lastAt,
    List<TripTrackPoint>? track,
    List<TripMedia>? media,
    TripOrigin? origin,
    double? startLatitude,
    double? startLongitude,
    String? startPlaceName,
    double? endLatitude,
    double? endLongitude,
    String? endPlaceName,
    String? serverTripId,
    String? visibility,
    String? caption,
    TripSyncState? syncState,
    bool? trackSyncPending,
    List<String>? excludedGalleryAssetIds,
    bool clearPausedAt = false,
    bool clearRunningSince = false,
    bool clearStillSince = false,
    bool clearEndedAt = false,
  }) => TripLog(
    id: id,
    routeId: routeId,
    routeName: routeName,
    mode: mode ?? this.mode,
    startedAt: startedAt ?? this.startedAt,
    endedAt: clearEndedAt ? null : endedAt ?? this.endedAt,
    pausedAt: clearPausedAt ? null : pausedAt ?? this.pausedAt,
    runningSince: clearRunningSince ? null : runningSince ?? this.runningSince,
    stillSince: clearStillSince ? null : stillSince ?? this.stillSince,
    status: status ?? this.status,
    autoPaused: autoPaused ?? this.autoPaused,
    movingMs: movingMs ?? this.movingMs,
    pausedMs: pausedMs ?? this.pausedMs,
    distanceMeters: distanceMeters ?? this.distanceMeters,
    lastLatitude: lastLatitude ?? this.lastLatitude,
    lastLongitude: lastLongitude ?? this.lastLongitude,
    lastAt: lastAt ?? this.lastAt,
    track: track ?? this.track,
    media: media ?? this.media,
    origin: origin ?? this.origin,
    startLatitude: startLatitude ?? this.startLatitude,
    startLongitude: startLongitude ?? this.startLongitude,
    startPlaceName: startPlaceName ?? this.startPlaceName,
    endLatitude: endLatitude ?? this.endLatitude,
    endLongitude: endLongitude ?? this.endLongitude,
    endPlaceName: endPlaceName ?? this.endPlaceName,
    serverTripId: serverTripId ?? this.serverTripId,
    visibility: visibility ?? this.visibility,
    caption: caption ?? this.caption,
    syncState: syncState ?? this.syncState,
    trackSyncPending: trackSyncPending ?? this.trackSyncPending,
    excludedGalleryAssetIds:
        excludedGalleryAssetIds ?? this.excludedGalleryAssetIds,
  );

  static TripSyncState _syncStateFrom(String? raw) {
    for (final state in TripSyncState.values) {
      if (state.name == raw) return state;
    }
    return TripSyncState.local;
  }

  static TripStatus _statusFrom(String? raw) {
    for (final status in TripStatus.values) {
      if (status.name == raw) return status;
    }
    return TripStatus.completed;
  }

  static String formatClock(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  static String formatKm(double meters) {
    if (!meters.isFinite || meters <= 0) return '0.0 km';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  static String formatKmh(double metersPerSecond) {
    if (!metersPerSecond.isFinite || metersPerSecond <= 0) return '0 km/h';
    return '${(metersPerSecond * 3.6).toStringAsFixed(0)} km/h';
  }
}
