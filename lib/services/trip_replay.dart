import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/trip_log.dart';

/// Pure timeline maths for trip route replay: where the marker is at a
/// given replay progress, which photo/video moments playback crosses,
/// and how long each moment stays full-screen. Kept free of widgets and
/// timers so it can be unit-tested (test/trip_replay_test.dart); the
/// player in trip_replay_page.dart only drives a clock over this.
///
/// Progress is 0..1 across the trip's wall-clock span (first to last
/// track point, widened to include moments and the trip start/end).
/// The marker interpolates between track points by timestamp, so a
/// long stop stays still and a fast stretch moves quickly, matching
/// how the trip actually happened.
class TripReplayTimeline {
  TripReplayTimeline({required TripLog log})
    : track = _sortedTrack(log.track),
      moments = log.timeline,
      _log = log;

  final TripLog _log;

  /// Track points sorted by time, duplicates by timestamp removed.
  final List<TripTrackPoint> track;

  /// Photo/video moments sorted by capture time.
  final List<TripMedia> moments;

  static const photoDisplay = Duration(milliseconds: 3500);
  static const maxVideoDisplay = Duration(seconds: 20);

  /// Speed multipliers offered by the player (command labels: 1x/2x/4x).
  static const speeds = <double>[1, 2, 4];

  static List<TripTrackPoint> _sortedTrack(List<TripTrackPoint> points) {
    final sorted = [...points]..sort((a, b) => a.at.compareTo(b.at));
    final deduped = <TripTrackPoint>[];
    for (final point in sorted) {
      if (deduped.isNotEmpty && deduped.last.at == point.at) {
        deduped[deduped.length - 1] = point;
      } else {
        deduped.add(point);
      }
    }
    return deduped;
  }

  bool get hasRoute => track.length >= 2;
  bool get hasMoments => moments.isNotEmpty;
  bool get isEmpty => !hasRoute && !hasMoments;

  /// Replay span start: earliest of trip start, first track point and
  /// first moment, so a moment captured just before the first GPS
  /// point still appears at the beginning instead of being dropped.
  DateTime get start {
    var earliest = _log.startedAt;
    if (track.isNotEmpty && track.first.at.isBefore(earliest)) {
      earliest = track.first.at;
    }
    if (moments.isNotEmpty && moments.first.capturedAt.isBefore(earliest)) {
      earliest = moments.first.capturedAt;
    }
    return earliest;
  }

  DateTime get end {
    var latest = _log.endedAt ?? start;
    if (track.isNotEmpty && track.last.at.isAfter(latest)) {
      latest = track.last.at;
    }
    if (moments.isNotEmpty && moments.last.capturedAt.isAfter(latest)) {
      latest = moments.last.capturedAt;
    }
    return latest.isBefore(start) ? start : latest;
  }

  Duration get tripDuration => end.difference(start);

  /// How long the route itself takes to replay at 1x, not counting
  /// moment pauses. Longer trips replay a little slower so the marker
  /// does not whizz past places, but never so long it drags.
  Duration get routeReplayDuration {
    // Slideshow only: keep the gaps between moments short.
    if (!hasRoute) return const Duration(seconds: 12);
    final minutes = tripDuration.inMinutes;
    if (minutes <= 10) return const Duration(seconds: 30);
    if (minutes <= 60) return const Duration(seconds: 45);
    if (minutes <= 240) return const Duration(seconds: 60);
    return const Duration(seconds: 90);
  }

  double progressAtTime(DateTime at) {
    final totalMs = tripDuration.inMilliseconds;
    if (totalMs <= 0) return 0;
    final elapsedMs = at.difference(start).inMilliseconds;
    return (elapsedMs / totalMs).clamp(0.0, 1.0);
  }

  DateTime timeAtProgress(double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    return start.add(
      Duration(milliseconds: (tripDuration.inMilliseconds * clamped).round()),
    );
  }

  /// Progress at which [moment] interrupts the replay. Moments outside
  /// the span clamp to the ends. When the whole trip has one timestamp
  /// (no usable track times), moments spread evenly so a slideshow of
  /// them still plays in order.
  double progressForMoment(TripMedia moment) {
    if (tripDuration.inMilliseconds > 0) {
      return progressAtTime(moment.capturedAt);
    }
    final index = moments.indexWhere((item) => item.id == moment.id);
    if (index < 0 || moments.length <= 1) return 0;
    return index / (moments.length - 1);
  }

  /// Moments whose trigger progress lies in (from, to] when playing
  /// forward, in capture order. Scrubbing backwards returns none; the
  /// player re-arms moments after the scrub point itself. A moment at
  /// exactly 0 triggers when playback starts from 0 (from < 0 is not
  /// possible, so starting is handled by passing from = -epsilon via
  /// [momentsFromStart] semantics: callers pass fromProgress = -1 for
  /// the first tick).
  List<TripMedia> momentsCrossed(double fromProgress, double toProgress) {
    if (toProgress <= fromProgress) return const [];
    return [
      for (final moment in moments)
        if (progressForMoment(moment) > fromProgress &&
            progressForMoment(moment) <= toProgress)
          moment,
    ];
  }

  /// How long a moment holds the screen before replay resumes: photos
  /// a few seconds, videos until they end but capped at
  /// [maxVideoDisplay]. Unknown video length uses the cap; the player
  /// also ends early when the clip itself finishes.
  static Duration displayDurationFor(TripMedia moment) {
    if (!moment.isVideo) return photoDisplay;
    final known = moment.durationSec;
    if (known == null || known <= 0) return maxVideoDisplay;
    final seconds = known > maxVideoDisplay.inSeconds
        ? maxVideoDisplay.inSeconds
        : known;
    return Duration(seconds: seconds);
  }

  /// Marker position at [progress], interpolated by timestamp between
  /// the surrounding track points. Null when there is no track; a
  /// single point stays put. Before the first / after the last point
  /// the marker waits at that point (e.g. while an early moment shows).
  LatLng? positionAt(double progress) {
    if (track.isEmpty) return null;
    if (track.length == 1) return track.first.point;
    final at = timeAtProgress(progress);
    if (!at.isAfter(track.first.at)) return track.first.point;
    if (!at.isBefore(track.last.at)) return track.last.point;
    // Binary search for the segment containing [at].
    var low = 0;
    var high = track.length - 1;
    while (high - low > 1) {
      final mid = (low + high) ~/ 2;
      if (track[mid].at.isAfter(at)) {
        high = mid;
      } else {
        low = mid;
      }
    }
    final from = track[low];
    final to = track[high];
    final spanMs = to.at.difference(from.at).inMilliseconds;
    if (spanMs <= 0) return to.point;
    final fraction =
        (at.difference(from.at).inMilliseconds / spanMs).clamp(0.0, 1.0);
    return LatLng(
      from.latitude + (to.latitude - from.latitude) * fraction,
      from.longitude + (to.longitude - from.longitude) * fraction,
    );
  }

  /// Route points already travelled at [progress], ending at the
  /// interpolated marker position, for drawing the solid trail over
  /// the faint full route.
  List<LatLng> travelledPoints(double progress) {
    if (track.isEmpty) return const [];
    final at = timeAtProgress(progress);
    final points = <LatLng>[
      for (final point in track)
        if (!point.at.isAfter(at)) point.point,
    ];
    final marker = positionAt(progress);
    if (marker != null &&
        (points.isEmpty || points.last != marker) &&
        progress > 0) {
      points.add(marker);
    }
    return points;
  }

  List<LatLng> get routePoints => [for (final point in track) point.point];

  /// Every point worth framing on the map: route plus located moments,
  /// falling back to the trip start/end places.
  List<LatLng> get framingPoints {
    final points = <LatLng>[
      ...routePoints,
      for (final moment in moments)
        if (moment.point != null) moment.point!,
    ];
    if (points.isEmpty) {
      if (_log.startPoint != null) points.add(_log.startPoint!);
      if (_log.endPoint != null) points.add(_log.endPoint!);
    }
    return points;
  }
}
