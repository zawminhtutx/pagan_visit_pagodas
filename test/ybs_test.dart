import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/ybs.dart';

void main() {
  test('YbsRouteDetail parses GeoJSON [lng, lat] into LatLng', () {
    final route = YbsRouteDetail.fromJson({
      'id': 1,
      'busType': 0,
      'from': 'A',
      'to': 'B',
      'stops': [
        {'name': 'Stop 1', 'latitude': 16.9, 'longitude': 96.2},
      ],
      'geometry': {
        'type': 'MultiLineString',
        'coordinates': [
          [
            [96.2, 16.9],
            [96.3, 17.0],
          ],
        ],
      },
    });
    expect(route.stops.single.name, 'Stop 1');
    expect(route.lines.single.first.latitude, 16.9);
    expect(route.lines.single.first.longitude, 96.2);
  });
}
