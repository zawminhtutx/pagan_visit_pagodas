import 'package:latlong2/latlong.dart';

/// Ordering + routing helpers for long-press direction selection on
/// the map screen (Google-Maps-style multi-stop directions).
///
/// The visit order is nearest-neighbour: the selected point closest
/// to the user's current GPS position comes first, then from each
/// stop the nearest remaining stop, and so on. Without a known
/// current position the first selected point anchors the order.
abstract final class MapDirection {
  static const _distance = Distance();

  static double metersBetween(LatLng a, LatLng b) =>
      _distance.as(LengthUnit.Meter, a, b);

  /// [selected] reordered nearest-first from [current] (or from the
  /// first selected point when [current] is unknown).
  static List<LatLng> orderNearestFirst(
    List<LatLng> selected, {
    LatLng? current,
  }) {
    if (selected.length <= 1) return [...selected];
    final remaining = [...selected];
    final ordered = <LatLng>[];
    var from = current ?? remaining.removeAt(0);
    if (current == null) ordered.add(from);
    while (remaining.isNotEmpty) {
      var best = remaining.first;
      var bestMeters = metersBetween(from, best);
      for (final point in remaining.skip(1)) {
        final meters = metersBetween(from, point);
        if (meters < bestMeters) {
          best = point;
          bestMeters = meters;
        }
      }
      remaining.remove(best);
      ordered.add(best);
      from = best;
    }
    return ordered;
  }

  /// Straight-line distance through [waypoints] in order, in km.
  /// Used as the offline fallback when the road route is unavailable.
  static double straightDistanceKm(List<LatLng> waypoints) {
    var meters = 0.0;
    for (var i = 1; i < waypoints.length; i++) {
      meters += metersBetween(waypoints[i - 1], waypoints[i]);
    }
    return meters / 1000;
  }

  /// OSRM driving route through every waypoint in order (the same
  /// public router the single-destination navigation page uses).
  static Uri osrmUri(List<LatLng> waypoints) {
    final coords = waypoints
        .map((point) => '${point.longitude},${point.latitude}')
        .join(';');
    return Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/$coords'
      '?overview=full&geometries=geojson',
    );
  }
}
