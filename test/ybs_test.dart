import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/ybs.dart';
import 'package:bagan_pilgrimage/screens/routes/ybs_routes_page.dart';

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

  test('ybsShowStopLabel always labels terminals, thins the rest', () {
    // Overview zoom: only the two terminals (ဂိတ်) are labelled.
    expect(ybsShowStopLabel(index: 0, stopCount: 40, zoom: 11), isTrue);
    expect(ybsShowStopLabel(index: 39, stopCount: 40, zoom: 11), isTrue);
    expect(ybsShowStopLabel(index: 1, stopCount: 40, zoom: 11), isFalse);
    expect(ybsShowStopLabel(index: 20, stopCount: 40, zoom: 11), isFalse);
    // Mid zoom: every fourth intermediate stop joins the terminals.
    expect(ybsShowStopLabel(index: 20, stopCount: 40, zoom: 14), isTrue);
    expect(ybsShowStopLabel(index: 21, stopCount: 40, zoom: 14), isFalse);
    // Street zoom: every stop is labelled.
    expect(ybsShowStopLabel(index: 21, stopCount: 40, zoom: 15), isTrue);
    expect(ybsShowStopLabel(index: 0, stopCount: 0, zoom: 15), isFalse);
  });

  testWidgets('YbsBusBadge shows bus icon with route number centred', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              YbsBusBadge(routeId: 7),
              YbsBusBadge(routeId: 61),
              YbsBusBadge(routeId: 128),
            ],
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.directions_bus), findsNWidgets(3));
    expect(find.text('7'), findsOneWidget);
    expect(find.text('61'), findsOneWidget);
    expect(find.text('128'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('YbsStopLabel shows the stop name, truncated if long', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              YbsStopLabel(name: 'ဆူးလေ', terminal: true),
              YbsStopLabel(name: 'A very long stop name that must truncate'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('ဆူးလေ'), findsOneWidget);
    expect(find.byIcon(Icons.flag), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('ybsNearestRouteId picks the tapped line, null when far', () {
    YbsRouteDetail route(int id, double lat) => YbsRouteDetail(
      id: id,
      busType: null,
      from: 'A',
      to: 'B',
      stops: const [],
      lines: [
        [LatLng(lat, 96.10), LatLng(lat, 96.20)],
      ],
    );
    final routes = {7: route(7, 16.80), 61: route(61, 16.90)};
    expect(ybsNearestRouteId(const LatLng(16.801, 96.15), routes), 7);
    expect(ybsNearestRouteId(const LatLng(16.899, 96.15), routes), 61);
    expect(ybsNearestRouteId(const LatLng(16.50, 96.15), routes), isNull);
    expect(ybsRouteColor(7), ybsRouteColor(7));
  });
}
