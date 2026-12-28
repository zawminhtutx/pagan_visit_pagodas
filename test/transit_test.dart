import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/transit.dart';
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
}
