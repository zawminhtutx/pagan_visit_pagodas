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

  test('ybsRouteLabelAnchors thins numbers at overview, repeats zoomed', () {
    YbsRouteDetail route(int id, double lat) => YbsRouteDetail(
      id: id,
      busType: null,
      from: 'A',
      to: 'B',
      stops: const [],
      lines: [
        [LatLng(lat, 96.00), LatLng(lat, 96.40)],
      ],
    );
    // Ten lines stacked on the same road: overview keeps only a
    // couple of spread-out numbers instead of ten overlapping chips.
    final stacked = {for (var i = 1; i <= 10; i++) i: route(i, 16.80)};
    final overview = ybsRouteLabelAnchors(stacked, 11);
    expect(overview.length, greaterThan(0));
    expect(overview.length, lessThan(5));
    // Below overview zoom there are no number labels at all.
    expect(ybsRouteLabelAnchors(stacked, 10), isEmpty);
    // Street zoom repeats one line's number along its length, on the line.
    final zoomed = ybsRouteLabelAnchors({61: route(61, 16.80)}, 15);
    expect(zoomed.length, greaterThan(3));
    expect(zoomed.every((a) => a.routeId == 61), isTrue);
    expect(zoomed.every((a) => a.point.latitude == 16.80), isTrue);
    // Lines far apart each keep their own number at overview zoom.
    final spread = {7: route(7, 16.70), 61: route(61, 16.95)};
    expect(
      ybsRouteLabelAnchors(spread, 11).map((a) => a.routeId).toSet(),
      {7, 61},
    );
  });

  testWidgets('YbsRouteNumberLabel shows bus icon and line number', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: YbsRouteNumberLabel(routeId: 61)),
      ),
    );
    expect(find.byIcon(Icons.directions_bus), findsOneWidget);
    expect(find.text('61'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('selected YBS line is thicker and others dim', () {
    expect(ybsRouteStrokeWidth(61, 61), greaterThan(ybsRouteStrokeWidth(7, 61)));
    expect(ybsRouteStrokeAlpha(61, 61), greaterThan(ybsRouteStrokeAlpha(7, 61)));
    // No selection: every line at full strength.
    expect(ybsRouteStrokeAlpha(7, null), ybsRouteStrokeAlpha(61, null));
    // A lone selected line always keeps its number label at overview.
    final selected = YbsRouteDetail(
      id: 61,
      busType: null,
      from: 'A',
      to: 'B',
      stops: const [],
      lines: const [
        [LatLng(16.80, 96.00), LatLng(16.80, 96.40)],
      ],
    );
    expect(ybsRouteLabelAnchors({61: selected}, 11), hasLength(1));
  });
}
