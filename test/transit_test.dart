import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/transit.dart';
import 'package:bagan_pilgrimage/models/ybs.dart';
import 'package:bagan_pilgrimage/screens/routes/ybs_routes_page.dart';
import 'package:bagan_pilgrimage/screens/routes/transit_routes_page.dart';

void main() {
  test('transitCityIdFor gates Bangkok/Prague and their aliases only', () {
    expect(transitCityIdFor('bangkok'), 'bangkok');
    expect(transitCityIdFor('city-bangkok'), 'bangkok');
    expect(transitCityIdFor('prague'), 'prague');
    expect(transitCityIdFor('city-prague'), 'prague');
    expect(transitCityIdFor('praha'), 'prague');
    expect(transitCityIdFor('custom-1', engName: 'Bangkok'), 'bangkok');
    expect(transitCityIdFor('custom-2', engName: 'Prague'), 'prague');
    // Yangon keeps its own YBS card; other cities show no transit card.
    expect(transitCityIdFor('yangon', engName: 'Yangon'), isNull);
    expect(transitCityIdFor('bagan', engName: 'Bagan'), isNull);
    expect(transitCityIdFor('here'), isNull);
  });

  test('TransitRouteSummary parses mode, colour and my/en names', () {
    final route = TransitRouteSummary.fromJson({
      'id': 'bts-sukhumvit',
      'mode': 'skytrain',
      'shortName': 'BTS',
      'nameMy': 'BTS ဆူခွန်ဗစ် လိုင်း',
      'nameEn': 'BTS Sukhumvit Line',
      'from': 'Khu Khot',
      'to': 'Kheha',
      'color': '#8DC63F',
      'approximate': true,
      'stopCount': 47,
    });
    expect(route.mode, 'skytrain');
    expect(route.shortName, 'BTS');
    expect(route.colorValue, 0xFF8DC63F);
    expect(route.approximate, isTrue);
    expect(route.stopCount, 47);
    expect(route.displayName(isMy: true), 'BTS ဆူခွန်ဗစ် လိုင်း');
    expect(route.displayName(isMy: false), 'BTS Sukhumvit Line');
    expect(route.fromLabel(isMy: true), 'Khu Khot');
  });

  test('transitColorValue accepts hex spellings, rejects junk', () {
    expect(transitColorValue('#E30613'), 0xFFE30613);
    expect(transitColorValue('00A550'), 0xFF00A550);
    expect(transitColorValue('#80FF0000'), 0x80FF0000);
    expect(transitColorValue(0xFF123456), 0xFF123456);
    expect(transitColorValue('green'), isNull);
    expect(transitColorValue(null), isNull);
    expect(transitColorValue(''), isNull);
  });

  test('TransitRouteDetail parses stops and GeoJSON [lng, lat]', () {
    final route = TransitRouteDetail.fromJson({
      'id': 'metro-a',
      'mode': 'metro',
      'shortName': 'A',
      'nameEn': 'Metro A',
      'from': 'Nemocnice Motol',
      'to': 'Depo Hostivař',
      'color': '#00A550',
      'approximate': true,
      'stops': [
        {'nameEn': 'Nemocnice Motol', 'latitude': 50.07, 'longitude': 14.34},
        {'nameEn': 'Můstek', 'latitude': 50.08, 'longitude': 14.42},
        {'nameEn': 'Depo Hostivař', 'latitude': 50.07, 'longitude': 14.51},
      ],
      'geometry': {
        'type': 'LineString',
        'coordinates': [
          [14.34, 50.07],
          [14.42, 50.08],
          [14.51, 50.07],
        ],
      },
    });
    expect(route.stops.length, 3);
    expect(route.stops[1].displayName(isMy: false), 'Můstek');
    expect(route.lines.single.first.latitude, 50.07);
    expect(route.lines.single.first.longitude, 14.34);
  });

  test('TransitRouteDetail falls back to joining stops without geometry', () {
    final route = TransitRouteDetail.fromJson({
      'id': 'train-bangkok-chiang-mai',
      'mode': 'train',
      'shortName': 'CNX',
      'nameEn': 'Bangkok → Chiang Mai',
      'stops': [
        {'name': 'Krung Thep Aphiwat', 'lat': 13.80, 'lng': 100.54},
        {'name': 'Ayutthaya', 'lat': 14.36, 'lng': 100.58},
        {'name': 'Chiang Mai', 'lat': 18.78, 'lng': 98.99},
      ],
    });
    expect(route.lines.single.length, 3);
    expect(route.lines.single.last.latitude, 18.78);
  });

  test('transitShowStopLabel always labels terminals, thins the rest', () {
    expect(transitShowStopLabel(index: 0, stopCount: 30, zoom: 11), isTrue);
    expect(transitShowStopLabel(index: 29, stopCount: 30, zoom: 11), isTrue);
    expect(transitShowStopLabel(index: 1, stopCount: 30, zoom: 11), isFalse);
    expect(transitShowStopLabel(index: 20, stopCount: 30, zoom: 14), isTrue);
    expect(transitShowStopLabel(index: 21, stopCount: 30, zoom: 14), isFalse);
    expect(transitShowStopLabel(index: 21, stopCount: 30, zoom: 15), isTrue);
    expect(transitShowStopLabel(index: 0, stopCount: 0, zoom: 15), isFalse);
  });

  test('transitModeIcon/Label cover every seeded mode', () {
    expect(transitModeIcon('skytrain'), Icons.subway);
    expect(transitModeIcon('metro'), Icons.subway);
    expect(transitModeIcon('tram'), Icons.tram);
    expect(transitModeIcon('ferry'), Icons.directions_ferry);
    expect(transitModeIcon('train'), Icons.train);
    expect(transitModeIcon('rail'), Icons.train);
    expect(transitModeIcon('bus'), Icons.directions_bus);
    expect(transitModeIcon('unknown'), Icons.directions_transit);
    expect(transitModeLabel('skytrain'), 'Skytrain');
    expect(transitModeLabel('ferry'), 'Ferry');
  });

  testWidgets('TransitBadge shows mode icon with short name centred', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              TransitBadge(
                mode: 'skytrain',
                shortName: 'BTS',
                colorValue: 0xFF8DC63F,
              ),
              TransitBadge(
                mode: 'metro',
                shortName: 'A',
                colorValue: 0xFF00A550,
              ),
              TransitBadge(mode: 'tram', shortName: '22'),
              TransitBadge(mode: 'ferry', shortName: 'Ferry'),
              TransitBadge(mode: 'train', shortName: 'CNX'),
            ],
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.subway), findsNWidgets(2));
    expect(find.byIcon(Icons.tram), findsOneWidget);
    expect(find.byIcon(Icons.directions_ferry), findsOneWidget);
    expect(find.byIcon(Icons.train), findsOneWidget);
    expect(find.text('BTS'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);
    expect(find.text('Ferry'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  TransitRouteDetail detail(String id, List<LatLng> line) => TransitRouteDetail(
        id: id, mode: 'metro', shortName: id, nameMy: '', nameEn: id,
        from: 'A', to: 'B', fromMy: '', toMy: '', colorValue: 0xFF00A550,
        approximate: true, stops: const [], lines: [line],
      );

  test('all-routes map: selected line thicker, others dimmed', () {
    expect(transitRouteStrokeWidth('A', 'A'), greaterThan(transitRouteStrokeWidth('B', 'A')));
    expect(transitRouteStrokeAlpha('B', 'A'), lessThan(transitRouteStrokeAlpha('A', 'A')));
    expect(transitRouteStrokeAlpha('B', null), transitRouteStrokeAlpha('A', null));
  });

  test('transitNearestRouteId picks tapped line, null on empty map', () {
    final routes = {
      'A': detail('A', const [LatLng(50.07, 14.40), LatLng(50.08, 14.45)]),
      'B': detail('B', const [LatLng(50.10, 14.40), LatLng(50.11, 14.45)]),
    };
    expect(transitNearestRouteId(const LatLng(50.075, 14.425), routes), 'A');
    expect(transitNearestRouteId(const LatLng(50.105, 14.425), routes), 'B');
    expect(transitNearestRouteId(const LatLng(49.0, 14.0), routes), isNull);
  });

  test('transitRouteLabelAnchors labels lines, thins at overview', () {
    final routes = {
      'A': detail('A', const [LatLng(50.07, 14.40), LatLng(50.08, 14.50)]),
      'B': detail('B', const [LatLng(50.10, 14.40), LatLng(50.11, 14.50)]),
    };
    final anchors = transitRouteLabelAnchors(routes, 11);
    expect(anchors.map((a) => a.routeId).toSet(), {'A', 'B'});
    expect(transitRouteLabelAnchors(routes, 8), isEmpty);
    expect(transitRouteLabelAnchors(const {}, 12), isEmpty);
  });

  testWidgets('TransitRouteLabel shows mode icon and short name', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: TransitRouteLabel(
      route: detail('BTS', const [LatLng(13.7, 100.5), LatLng(13.8, 100.6)]),
    ))));
    expect(find.text('BTS'), findsOneWidget);
    expect(find.byIcon(Icons.subway), findsOneWidget);
  });

  test('duplicate stop label: return-leg copy suppressed, far namesake not', () {
    YbsStop stop(String name, double lat, double lng) =>
        YbsStop(name: name, latitude: lat, longitude: lng);
    // Round trip: A -> B -> A (return copy ~40 m from the outbound A).
    final roundTrip = [
      stop('A', 16.8000, 96.1500),
      stop('B', 16.8100, 96.1500),
      stop('A', 16.8004, 96.1500),
    ];
    expect(ybsStopLabelDuplicatesEarlier(roundTrip, 2, zoom: 15), isTrue);
    expect(ybsStopLabelDuplicatesEarlier(roundTrip, 1, zoom: 15), isFalse);
    expect(ybsStopLabelDuplicatesEarlier(roundTrip, 0, zoom: 15), isFalse);
    // Same name 2 km away is a different stop: keep both labels.
    final far = [
      stop('A', 16.8000, 96.1500),
      stop('B', 16.8100, 96.1500),
      stop('A', 16.8180, 96.1500),
    ];
    expect(ybsStopLabelDuplicatesEarlier(far, 2, zoom: 15), isFalse);
    // Earlier copy thinned out at this zoom: this copy still labels.
    final thinned = [
      stop('T1', 16.8000, 96.1500),
      stop('X', 16.8010, 96.1500),
      stop('C', 16.8020, 96.1500),
      stop('D', 16.8030, 96.1500),
      stop('X', 16.8014, 96.1500),
      stop('T2', 16.8100, 96.1500),
    ];
    expect(ybsStopLabelDuplicatesEarlier(thinned, 4, zoom: 13.5), isFalse);
    expect(ybsStopLabelDuplicatesEarlier(thinned, 4, zoom: 15), isTrue);
  });
}
