import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/user_profile.dart';

const Distance _distance = Distance();

class TripVideoMoment {
  const TripVideoMoment({
    required this.uri,
    required this.progress,
    this.isVideo = false,
    this.point,
  });

  final String uri;
  final bool isVideo;
  final LatLng? point;
  final double progress;
}

class TripVideoSource {
  const TripVideoSource({
    required this.id,
    required this.title,
    required this.authorName,
    required this.when,
    required this.mode,
    required this.points,
    this.authorAvatar = '',
    this.authorId = '',
    this.cityId = '',
    this.cityName = '',
    this.routeId = '',
    this.distanceMeters = 0,
    this.durationSec = 0,
    this.elevationM = 0,
    this.altitudes = const [],
    this.moments = const [],
    this.tagged = const [],
    this.tripLogId,
    this.post,
    this.log,
  });

  factory TripVideoSource.fromPost(TravelPost post) {
    final points = [
      for (final point in post.displayPath)
        if (point.isValid) LatLng(point.latitude, point.longitude),
    ];
    return TripVideoSource(
      id: post.engagementId.isNotEmpty ? post.engagementId : post.id,
      title: post.title.isNotEmpty ? post.title : post.routeName,
      authorName: post.authorName.isEmpty ? 'ခရီးသည်' : post.authorName,
      authorAvatar: post.authorAvatar,
      authorId: post.authorId,
      when: post.createdAt,
      mode: post.mode,
      cityId: post.cityId,
      cityName: post.cityName,
      routeId: post.routeId,
      distanceMeters: post.distanceMeters > 0
          ? post.distanceMeters
          : pathLength(points),
      durationSec: post.durationSec,
      points: points,
      moments: [
        for (var i = 0; i < post.media.length; i++)
          if (post.media[i].url.isNotEmpty)
            TripVideoMoment(
              uri: post.media[i].url,
              isVideo: post.media[i].isVideo,
              progress: post.media.length == 1
                  ? 0.5
                  : i / (post.media.length - 1),
            ),
      ],
      tripLogId: post.tripLogId,
      post: post,
    );
  }

  factory TripVideoSource.fromLog(
    TripLog log, {
    UserProfileData? profile,
    String authorId = '',
    String cityId = '',
    String cityName = '',
  }) {
    final points = [for (final point in log.track) point.point];
    final ended = log.endedAt ?? DateTime.now();
    final name = profile?.shortName ?? 'ခရီးသည်';
    return TripVideoSource(
      id: log.id,
      title: log.routeName,
      authorName: name,
      authorAvatar: profile?.avatarUrl ?? '',
      authorId: authorId,
      when: log.startedAt,
      mode: log.mode,
      cityId: cityId.isNotEmpty ? cityId : TripSession.city.id,
      cityName: cityName.isNotEmpty ? cityName : TripSession.city.mmName,
      routeId: log.routeId,
      distanceMeters: log.distanceMeters > 0
          ? log.distanceMeters
          : pathLength(points),
      durationSec: log.movingDurationAt(ended).inSeconds,
      points: points,
      tripLogId: log.id,
      log: log,
    );
  }

  final String id;
  final String title;
  final String authorName;
  final String authorAvatar;
  final String authorId;
  final DateTime when;
  final TransportMode mode;
  final String cityId;
  final String cityName;
  final String routeId;
  final double distanceMeters;
  final int durationSec;
  final double elevationM;
  final List<LatLng> points;
  final List<double?> altitudes;
  final List<TripVideoMoment> moments;
  final List<String> tagged;

  List<String> get photos => [for (final item in moments) item.uri];
  final String? tripLogId;
  final TravelPost? post;
  final TripLog? log;

  bool get canPlay => points.length >= 2;

  int get flyoverSeconds {
    final kilometers = distanceMeters / 1000;
    final base = (16 + kilometers * 0.4).clamp(16, 28);
    final extra = (moments.length * 1.8).clamp(0, 20);
    return (base + extra).round();
  }

  TripVideoSource copyWith({
    TransportMode? mode,
    List<TripVideoMoment>? moments,
    List<String>? tagged,
  }) => TripVideoSource(
    id: id,
    title: title,
    authorName: authorName,
    authorAvatar: authorAvatar,
    authorId: authorId,
    when: when,
    mode: mode ?? this.mode,
    cityId: cityId,
    cityName: cityName,
    routeId: routeId,
    distanceMeters: distanceMeters,
    durationSec: durationSec,
    elevationM: elevationM,
    points: points,
    altitudes: altitudes,
    moments: moments ?? this.moments,
    tagged: tagged ?? this.tagged,
    tripLogId: tripLogId,
    post: post,
    log: log,
  );

  TravelPost toPost({
    String caption = '',
    PostVisibility visibility = PostVisibility.public,
  }) {
    final existing = post;
    if (existing != null) {
      return existing.copyWith(
        caption: caption.isEmpty ? existing.caption : caption,
        visibility: visibility,
      );
    }
    final now = DateTime.now();
    return TravelPost(
      id: 'post-${now.microsecondsSinceEpoch}',
      title: title.isEmpty ? dayPartTitle(when) : title,
      caption: caption,
      visibility: visibility,
      createdAt: now,
      mode: mode,
      cityId: cityId,
      cityName: cityName,
      routeId: routeId,
      routeName: title,
      distanceMeters: distanceMeters,
      durationSec: durationSec,
      authorName: authorName,
      authorId: authorId,
      authorAvatar: authorAvatar,
      tripLogId: tripLogId,
      path: PostPathPoint.sample([
        for (final point in points)
          PostPathPoint(
            latitude: point.latitude,
            longitude: point.longitude,
          ),
      ]),
    );
  }
}

double progressAlongPath(List<LatLng> points, LatLng target) {
  if (points.length < 2) return 0;
  final total = pathLength(points);
  if (total == 0) return 0;
  var best = double.infinity;
  var alongAtBest = 0.0;
  var walked = 0.0;
  for (var index = 1; index < points.length; index++) {
    final start = points[index - 1];
    final end = points[index];
    final segment = _distance(start, end);
    final t = _project(start, end, target);
    final projected = LatLng(
      start.latitude + (end.latitude - start.latitude) * t,
      start.longitude + (end.longitude - start.longitude) * t,
    );
    final gap = _distance(target, projected);
    if (gap < best) {
      best = gap;
      alongAtBest = walked + segment * t;
    }
    walked += segment;
  }
  return (alongAtBest / total).clamp(0.0, 1.0);
}

double _project(LatLng start, LatLng end, LatLng point) {
  final dx = end.longitude - start.longitude;
  final dy = end.latitude - start.latitude;
  final length = dx * dx + dy * dy;
  if (length == 0) return 0;
  final t =
      ((point.longitude - start.longitude) * dx +
          (point.latitude - start.latitude) * dy) /
      length;
  return t.clamp(0.0, 1.0);
}

double progressFromTrackTime(List<TripTrackPoint> track, DateTime at) {
  if (track.length < 2) return 0;
  if (!at.isAfter(track.first.at)) return 0;
  if (!at.isBefore(track.last.at)) return 1;
  var walked = 0.0;
  for (var index = 1; index < track.length; index++) {
    final start = track[index - 1];
    final end = track[index];
    final segment = _distance(start.point, end.point);
    if (!at.isAfter(end.at)) {
      final span = end.at.difference(start.at).inMilliseconds;
      final t = span <= 0
          ? 1.0
          : at.difference(start.at).inMilliseconds / span;
      return ((walked + segment * t.clamp(0.0, 1.0)) / pathLength([
            for (final point in track) point.point,
          ]))
          .clamp(0.0, 1.0);
    }
    walked += segment;
  }
  return 1;
}

double pathLength(List<LatLng> points) {
  var total = 0.0;
  for (var index = 1; index < points.length; index++) {
    total += _distance(points[index - 1], points[index]);
  }
  return total;
}

LatLng pointAlong(List<LatLng> points, double progress) {
  final path = pathUntil(points, progress);
  return path.isEmpty ? const LatLng(21.1719, 94.8606) : path.last;
}

List<LatLng> pathUntil(List<LatLng> points, double progress) {
  if (points.isEmpty) return const [];
  if (progress <= 0) return [points.first];
  if (progress >= 1) return List<LatLng>.from(points);
  final total = pathLength(points);
  if (total == 0) return List<LatLng>.from(points);
  var remaining = total * progress;
  final result = <LatLng>[points.first];
  for (var index = 1; index < points.length; index++) {
    final segment = _distance(points[index - 1], points[index]);
    if (remaining <= segment || index == points.length - 1) {
      final fraction = segment == 0
          ? 0.0
          : (remaining / segment).clamp(0.0, 1.0);
      result.add(
        LatLng(
          points[index - 1].latitude +
              (points[index].latitude - points[index - 1].latitude) * fraction,
          points[index - 1].longitude +
              (points[index].longitude - points[index - 1].longitude) *
                  fraction,
        ),
      );
      return result;
    }
    result.add(points[index]);
    remaining -= segment;
  }
  return result;
}

double bearingDegrees(LatLng start, LatLng end) {
  final latitude1 = start.latitudeInRad;
  final latitude2 = end.latitudeInRad;
  final delta = end.longitudeInRad - start.longitudeInRad;
  final y = math.sin(delta) * math.cos(latitude2);
  final x =
      math.cos(latitude1) * math.sin(latitude2) -
      math.sin(latitude1) * math.cos(latitude2) * math.cos(delta);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

String dayPartTitle(DateTime? when) {
  final time = when ?? DateTime.now();
  final hour = time.hour;
  final part = hour < 5 || hour >= 21
      ? 'ညခင်း'
      : hour < 12
      ? 'နံနက်'
      : hour < 17
      ? 'နေ့လည်'
      : 'ညနေ';
  const months = [
    'ဇန်နဝါရီ',
    'ဖေဖော်ဝါရီ',
    'မတ်',
    'ဧပြီ',
    'မေ',
    'ဇွန်',
    'ဇူလိုင်',
    'ဩဂုတ်',
    'စက်တင်ဘာ',
    'အောက်တိုဘာ',
    'နိုဝင်ဘာ',
    'ဒီဇင်ဘာ',
  ];
  return '$part ${months[time.month - 1]} ${time.day}';
}

String clockAmPm(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final suffix = time.hour < 12 ? 'AM' : 'PM';
  return '$hour:$minute $suffix';
}

double maxSpeedKmh(List<TripTrackPoint> track) {
  var maxMps = 0.0;
  TripTrackPoint? previous;
  for (final point in track) {
    if (previous != null) {
      final seconds = point.at.difference(previous.at).inMilliseconds / 1000;
      if (seconds > 0.5) {
        final pace = _distance(previous.point, point.point) / seconds;
        if (pace > maxMps && pace < 80) maxMps = pace;
      }
    }
    previous = point;
  }
  return maxMps * 3.6;
}
