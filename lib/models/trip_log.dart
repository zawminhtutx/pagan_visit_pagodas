import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';

enum TripStatus { ready, tracking, paused, completed }

enum TripMediaKind { photo, video }

class TripMedia {
  const TripMedia({
    required this.id,
    required this.kind,
    required this.relativePath,
    required this.capturedAt,
    this.latitude,
    this.longitude,
  });

  factory TripMedia.fromJson(Map<String, dynamic> json) => TripMedia(
    id: json['id']?.toString() ?? '',
    kind: json['kind'] == 'video' ? TripMediaKind.video : TripMediaKind.photo,
    relativePath: json['relativePath']?.toString() ?? '',
    capturedAt:
        DateTime.tryParse(json['capturedAt']?.toString() ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
  );

  final String id;
  final TripMediaKind kind;
  final String relativePath;
  final DateTime capturedAt;
  final double? latitude;
  final double? longitude;

  bool get hasLocation =>
      latitude != null && longitude != null && latitude != 0 && longitude != 0;
  LatLng? get point => hasLocation ? LatLng(latitude!, longitude!) : null;
  bool get isVideo => kind == TripMediaKind.video;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': isVideo ? 'video' : 'photo',
    'relativePath': relativePath,
    'capturedAt': capturedAt.toUtc().toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
  };
}

class TripTrackPoint {
  const TripTrackPoint({
    required this.latitude,
    required this.longitude,
    required this.at,
  });

  factory TripTrackPoint.fromJson(Map<String, dynamic> json) => TripTrackPoint(
    latitude: (json['lat'] as num?)?.toDouble() ?? 0,
    longitude: (json['lng'] as num?)?.toDouble() ?? 0,
    at:
        DateTime.tryParse(json['at']?.toString() ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );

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
  });

  factory TripLog.start({
    required String id,
    required String routeId,
    required String routeName,
    required TransportMode mode,
    required DateTime now,
  }) => TripLog(
    id: id,
    routeId: routeId,
    routeName: routeName,
    mode: mode,
    startedAt: now,
    status: TripStatus.ready,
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

  bool get isOpen => status != TripStatus.completed;
  bool get isReady => status == TripStatus.ready;
  bool get isPaused => status == TripStatus.paused;
  bool get hasStarted =>
      status == TripStatus.tracking || status == TripStatus.paused;
  LatLng? get lastPoint => lastLatitude != null && lastLongitude != null
      ? LatLng(lastLatitude!, lastLongitude!)
      : null;

  List<TripMedia> get timeline {
    final items = [...media]
      ..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
    return items;
  }

  Duration movingDurationAt(DateTime now) {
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
  };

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
  );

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
