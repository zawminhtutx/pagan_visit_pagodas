import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';

/// Pure trip-summary derivation shared by the trip detail screen and
/// the shareable summary card: which places the trip actually passed,
/// headline stats, and route geometry for the mini-map. No widgets,
/// no I/O, so it is unit-testable without a device.
abstract final class TripSummary {
  /// A catalog place counts as visited when the recorded track (or a
  /// moment / start / end point) came this close to it. Generous
  /// enough for GPS drift and viewing a pagoda from its gate, tight
  /// enough that merely riding through the same town does not count
  /// every place in it.
  static const visitedRadiusMeters = 500.0;

  static const _earth = Distance();

  /// Places visited on [log], in the order the trip reached them.
  ///
  /// Candidates are [candidates] (the route's places when known, else
  /// the city catalog). A place is visited when the closest sampled
  /// track point, moment, or start/end point is within
  /// [visitedRadiusMeters]. Ordering uses the index of that closest
  /// track point, so the list reads like the journey. When no
  /// candidate qualifies (free trip far from the catalog, or no
  /// catalog passed in), the start/end place names recorded on the
  /// log are returned as name-only entries so the detail screen and
  /// share card still say where the trip went.
  static List<TripVisitedPlace> visitedPlaces(
    TripLog log, {
    Iterable<Pagoda> candidates = const [],
  }) {
    final track = _sampledTrack(log);
    final anchors = <LatLng>[
      if (log.startPoint != null) log.startPoint!,
      for (final item in log.timeline)
        if (item.point != null) item.point!,
      if (log.endPoint != null) log.endPoint!,
    ];
    final found = <(int, TripVisitedPlace)>[];
    final seen = <String>{};
    for (final place in candidates) {
      final point = place.point;
      if (point == null || !seen.add(place.id)) continue;
      var bestMeters = double.infinity;
      var bestIndex = track.length;
      for (var i = 0; i < track.length; i++) {
        final meters = _earth.as(LengthUnit.Meter, track[i], point);
        if (meters < bestMeters) {
          bestMeters = meters;
          bestIndex = i;
        }
      }
      for (final anchor in anchors) {
        final meters = _earth.as(LengthUnit.Meter, anchor, point);
        if (meters < bestMeters) bestMeters = meters;
      }
      if (bestMeters <= visitedRadiusMeters) {
        found.add((
          bestIndex,
          TripVisitedPlace(
            id: place.id,
            mmName: place.mmName,
            engName: place.engName,
            point: point,
          ),
        ));
      }
    }
    if (found.isNotEmpty) {
      found.sort((a, b) => a.$1.compareTo(b.$1));
      return [for (final entry in found) entry.$2];
    }
    return [
      if (log.startPlaceName.trim().isNotEmpty)
        TripVisitedPlace(
          id: '',
          mmName: log.startPlaceName.trim(),
          engName: '',
          point: log.startPoint,
        ),
      if (log.endPlaceName.trim().isNotEmpty &&
          log.endPlaceName.trim() != log.startPlaceName.trim())
        TripVisitedPlace(
          id: '',
          mmName: log.endPlaceName.trim(),
          engName: '',
          point: log.endPoint,
        ),
    ];
  }

  /// Track down-sampled to at most ~200 points for distance checks;
  /// the full track can hold thousands of GPS points and the visited
  /// test does not need every one.
  static List<LatLng> _sampledTrack(TripLog log) {
    final points = [
      for (final point in log.track)
        if (point.isValid) point.point,
    ];
    if (points.length <= 200) return points;
    final step = points.length / 200;
    return [
      for (var i = 0; i < 200; i++) points[(i * step).floor()],
      points.last,
    ];
  }

  /// Headline duration: wall-clock for start-from-here trips (what
  /// the finish notice showed), moving time for route trips.
  static Duration durationOf(TripLog log) {
    final ended = log.endedAt ?? DateTime.now();
    return log.isFromHere
        ? log.elapsedDurationAt(ended)
        : log.movingDurationAt(ended);
  }

  /// First photo moment, used as the share-card cover when present.
  static TripMedia? coverPhoto(TripLog log) {
    for (final item in log.timeline) {
      if (!item.isVideo &&
          (item.relativePath.isNotEmpty ||
              item.remoteUrl.startsWith('http'))) {
        return item;
      }
    }
    return null;
  }

  /// `2026-12-28` for the trip's start day (local).
  static String dateLabel(TripLog log) {
    final at = log.startedAt;
    final month = at.month.toString().padLeft(2, '0');
    final day = at.day.toString().padLeft(2, '0');
    return '${at.year}-$month-$day';
  }

  /// Route points normalized into a unit box (x right, y down) for
  /// painting the share-card mini-map without a tile layer. Aspect
  /// is preserved and the route is centred; a single point (or a
  /// perfectly straight vertical/horizontal line) still yields
  /// drawable coordinates instead of NaN.
  static List<(double, double)> normalizedRoute(List<LatLng> points) {
    final valid = [
      for (final point in points)
        if (point.latitude.abs() > 0.0001 && point.longitude.abs() > 0.0001)
          point,
    ];
    if (valid.isEmpty) return const [];
    if (valid.length == 1) return const [(0.5, 0.5)];
    var minLat = valid.first.latitude;
    var maxLat = minLat;
    var minLng = valid.first.longitude;
    var maxLng = minLng;
    for (final point in valid) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }
    // Longitude degrees shrink with latitude; scale so the shape on
    // the card resembles the shape on the ground.
    final lngScale = math.cos((minLat + maxLat) / 2 * math.pi / 180).abs();
    final width = math.max((maxLng - minLng) * lngScale, 1e-9);
    final height = math.max(maxLat - minLat, 1e-9);
    final scale = 1 / math.max(width, height);
    final xPad = (1 - width * scale) / 2;
    final yPad = (1 - height * scale) / 2;
    return [
      for (final point in valid)
        (
          xPad + (point.longitude - minLng) * lngScale * scale,
          yPad + (maxLat - point.latitude) * scale,
        ),
    ];
  }
}

/// One place a trip visited: a catalog place, or a name-only
/// start/end fallback ([id] empty).
class TripVisitedPlace {
  const TripVisitedPlace({
    required this.id,
    required this.mmName,
    required this.engName,
    this.point,
  });

  final String id;
  final String mmName;
  final String engName;
  final LatLng? point;

  /// Display name in the app's language: Burmese name for `my`,
  /// English name for `en`, whichever exists as fallback.
  String nameFor(String languageCode) {
    if (languageCode == 'en' && engName.trim().isNotEmpty) return engName;
    return mmName.trim().isNotEmpty ? mmName : engName;
  }
}
