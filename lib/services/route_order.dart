import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class RouteOrder {
  static List<T> arrange<T>(
    Iterable<T> items, {
    required LatLng? Function(T item) pointOf,
    LatLng? start,
  }) {
    final located = <T>[];
    final missing = <T>[];
    for (final item in items) {
      pointOf(item) == null ? missing.add(item) : located.add(item);
    }
    if (located.length <= 1) return [...located, ...missing];

    final remaining = [...located];
    T nearestTo(LatLng from) {
      var best = remaining.first;
      var bestMeters = _meters(from, pointOf(best)!);
      for (final item in remaining.skip(1)) {
        final meters = _meters(from, pointOf(item)!);
        if (meters < bestMeters) {
          best = item;
          bestMeters = meters;
        }
      }
      remaining.remove(best);
      return best;
    }

    final ordered = <T>[];
    if (start != null) {
      ordered.add(nearestTo(start));
    } else {
      remaining.sort((a, b) {
        final pa = pointOf(a)!;
        final pb = pointOf(b)!;
        final byLng = pa.longitude.compareTo(pb.longitude);
        return byLng != 0 ? byLng : pa.latitude.compareTo(pb.latitude);
      });
      ordered.add(remaining.removeAt(0));
    }
    while (remaining.isNotEmpty) {
      ordered.add(nearestTo(pointOf(ordered.last)!));
    }
    _twoOpt(ordered, pointOf);
    return [...ordered, ...missing];
  }

  static double hopMeters<T>(T from, T to, LatLng? Function(T item) pointOf) {
    final a = pointOf(from);
    final b = pointOf(to);
    if (a == null || b == null) return double.infinity;
    return _meters(a, b);
  }

  static double _meters(LatLng from, LatLng to) => Geolocator.distanceBetween(
    from.latitude,
    from.longitude,
    to.latitude,
    to.longitude,
  );

  static void _twoOpt<T>(List<T> tour, LatLng? Function(T item) pointOf) {
    if (tour.length < 4) return;
    var improved = true;
    while (improved) {
      improved = false;
      for (var i = 0; i < tour.length - 2; i++) {
        for (var k = i + 2; k < tour.length; k++) {
          final a = pointOf(tour[i])!;
          final b = pointOf(tour[i + 1])!;
          final c = pointOf(tour[k])!;
          final d = k + 1 < tour.length ? pointOf(tour[k + 1]) : null;
          final before = _meters(a, b) + (d == null ? 0 : _meters(c, d));
          final after = _meters(a, c) + (d == null ? 0 : _meters(b, d));
          if (after + 1 < before) {
            tour.replaceRange(
              i + 1,
              k + 1,
              tour.sublist(i + 1, k + 1).reversed,
            );
            improved = true;
          }
        }
      }
    }
  }
}
