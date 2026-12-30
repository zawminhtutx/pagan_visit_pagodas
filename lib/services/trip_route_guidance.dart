import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/osrm_route.dart';
import 'package:bagan_pilgrimage/services/map_direction.dart';

/// Planned-route geometry for the Start Trip live map: drawing the
/// route to follow in its own colour from the start, detecting when
/// the traveller has left that route, and re-routing automatically
/// from the current position through the stops still ahead.
///
/// The road geometry comes from OSRM (the same public router the
/// navigation page and map directions use). Offline, callers fall
/// back to the straight line through the stops, and off-route
/// detection still works against that line.
abstract final class TripRouteGuidance {
  /// Further than this from the planned route counts as off-route.
  /// Generous enough for GPS drift in town, small enough to catch a
  /// wrong turn at the next junction.
  static const double offRouteThresholdMeters = 60;

  /// A stop within this distance is treated as reached, so a
  /// re-route does not send the traveller back to it.
  static const double stopReachedMeters = 100;

  /// Shortest gap between automatic re-routes, so a GPS wobble does
  /// not spam the router (or the voice announcements).
  static const Duration rerouteCooldown = Duration(seconds: 20);

  /// Distance from [point] to the nearest place on [route]
  /// (point-to-segment, not just to the vertices, so dense OSRM
  /// geometry and sparse straight lines both measure correctly).
  static double distanceToRouteMeters(LatLng point, List<LatLng> route) {
    if (route.isEmpty) return double.infinity;
    if (route.length == 1) {
      return MapDirection.metersBetween(point, route.first);
    }
    var best = double.infinity;
    for (var i = 1; i < route.length; i++) {
      final meters = _distanceToSegmentMeters(point, route[i - 1], route[i]);
      if (meters < best) best = meters;
    }
    return best;
  }

  static bool isOffRoute(
    LatLng point,
    List<LatLng> route, {
    double thresholdMeters = offRouteThresholdMeters,
  }) =>
      route.length > 1 &&
      distanceToRouteMeters(point, route) > thresholdMeters;

  /// Closest point on [route] to [point] (projected onto the nearest
  /// segment, not just the nearest vertex). Null for an empty route.
  static LatLng? nearestPointOnRoute(LatLng point, List<LatLng> route) {
    if (route.isEmpty) return null;
    if (route.length == 1) return route.first;
    LatLng? best;
    var bestMeters = double.infinity;
    for (var i = 1; i < route.length; i++) {
      final candidate = _closestPointOnSegment(point, route[i - 1], route[i]);
      final meters = MapDirection.metersBetween(point, candidate);
      if (meters < bestMeters) {
        bestMeters = meters;
        best = candidate;
      }
    }
    return best;
  }

  /// Connector from the traveller current position to the planned
  /// route: `[current, nearestRoutePoint]`, so the live map always
  /// shows how to get from here onto the route (the route itself
  /// starts at the first stop, which may be streets away). Empty
  /// when already on the route (within [minMeters], GPS drift) or
  /// there is no route to connect to. Recomputed on every GPS
  /// update, so it follows the traveller and shrinks as they join
  /// the route; after a re-route the new geometry starts at the
  /// current position and the connector disappears on its own.
  static List<LatLng> connectorRoute(
    LatLng current,
    List<LatLng> route, {
    double minMeters = 25,
  }) {
    final nearest = nearestPointOnRoute(current, route);
    if (nearest == null) return const [];
    if (MapDirection.metersBetween(current, nearest) <= minMeters) {
      return const [];
    }
    return [current, nearest];
  }

  /// The stops still ahead: leading stops already reached (within
  /// [stopReachedMeters] of [current]) are dropped. At least the
  /// final stop is always kept, so the route always has a target.
  static List<LatLng> remainingStops(List<LatLng> stops, LatLng current) {
    final remaining = [...stops];
    while (remaining.length > 1 &&
        MapDirection.metersBetween(current, remaining.first) <=
            stopReachedMeters) {
      remaining.removeAt(0);
    }
    return remaining;
  }

  /// Road route from [current] through [stops] in order. Throws on
  /// network/router failure; callers keep the previous (or
  /// straight-line) geometry and retry on the next off-route check.
  static Future<List<LatLng>> fetchRoadRoute(
    LatLng current,
    List<LatLng> stops,
  ) async {
    final response = await http
        .get(
          MapDirection.osrmUri([current, ...stops]),
          headers: const {'User-Agent': 'com.baganpilgrimage.bagan_pilgrimage'},
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('Route service မရရှိသေးပါ။');
    }
    return OsrmRoute.parse(response.body).points;
  }

  static double _distanceToSegmentMeters(LatLng point, LatLng a, LatLng b) {
    final closest = _closestPointOnSegment(point, a, b);
    return MapDirection.metersBetween(point, closest);
  }

  static LatLng _closestPointOnSegment(LatLng point, LatLng a, LatLng b) {
    // Local flat projection around [point]: accurate enough at the
    // scale of one route segment.
    const metersPerDegreeLat = 111320.0;
    final metersPerDegreeLng =
        metersPerDegreeLat * math.cos(point.latitude * math.pi / 180);
    double x(LatLng p) => (p.longitude - point.longitude) * metersPerDegreeLng;
    double y(LatLng p) => (p.latitude - point.latitude) * metersPerDegreeLat;
    final ax = x(a), ay = y(a), bx = x(b), by = y(b);
    final dx = bx - ax, dy = by - ay;
    final lengthSquared = dx * dx + dy * dy;
    final t = lengthSquared == 0
        ? 0.0
        : (-(ax * dx + ay * dy) / lengthSquared).clamp(0.0, 1.0);
    return LatLng(
      a.latitude + t * (b.latitude - a.latitude),
      a.longitude + t * (b.longitude - a.longitude),
    );
  }
}
