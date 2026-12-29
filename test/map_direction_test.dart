import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/services/map_direction.dart';

void main() {
  // Yangon-ish points: current, then near / mid / far stops.
  const current = LatLng(16.8409, 96.1735);
  const near = LatLng(16.8500, 96.1800);
  const mid = LatLng(16.9000, 96.2000);
  const far = LatLng(17.0500, 96.3000);

  test('nearest to current GPS first, then nearest-neighbour', () {
    final ordered = MapDirection.orderNearestFirst(
      [far, mid, near],
      current: current,
    );
    expect(ordered, [near, mid, far]);
  });

  test('without current position first selected anchors the order', () {
    final ordered = MapDirection.orderNearestFirst([far, near, mid]);
    expect(ordered.first, far);
    expect(ordered.length, 3);
    expect(ordered.toSet(), {near, mid, far});
  });

  test('single and empty selections pass through', () {
    expect(MapDirection.orderNearestFirst([near], current: current), [near]);
    expect(MapDirection.orderNearestFirst(const [], current: current), isEmpty);
  });

  test('straight distance sums the legs in order', () {
    final km = MapDirection.straightDistanceKm([current, near, mid]);
    expect(km, greaterThan(0));
    expect(
      km,
      closeTo(
        MapDirection.metersBetween(current, near) / 1000 +
            MapDirection.metersBetween(near, mid) / 1000,
        0.001,
      ),
    );
  });

  test('osrm uri lists every waypoint lng,lat in order', () {
    final uri = MapDirection.osrmUri([current, near, far]);
    expect(
      uri.toString(),
      contains(
        '96.1735,16.8409;96.18,16.85;96.3,17.05',
      ),
    );
  });
}
