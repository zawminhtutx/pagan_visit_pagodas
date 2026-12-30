import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/transit.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/widgets/city_transit_card.dart';

void main() {
  // Backend contract: GET /transit/cities (auth) ->
  // {cities: [{cityId, countryId, mmName, engName, routeCount,
  // stopCount, version, etag}]}
  final payload = {
    'cities': [
      {
        'cityId': 'city-mandalay',
        'countryId': 'myanmar',
        'mmName': 'မန္တလေး',
        'engName': 'Mandalay',
        'routeCount': 4,
        'stopCount': 60,
        'version': 'v3',
        'etag': 'abc',
      },
      {
        'cityId': 'bangkok',
        'countryId': 'TH',
        'mmName': 'ဘန်ကောက်',
        'engName': 'Bangkok',
        'routeCount': 9,
        'stopCount': 120,
        'version': 'v1',
        'etag': 'def',
      },
      // Explicit zero routes: no lines, never surfaces.
      {'cityId': 'bagan', 'countryId': 'myanmar', 'routeCount': 0},
      // Duplicate of Mandalay under another spelling: first wins.
      {'cityId': 'mandalay', 'countryId': 'myanmar', 'routeCount': 99},
      // No id: dropped. No routeCount: unknown, kept.
      {'countryId': 'myanmar', 'routeCount': 2},
      {
        'cityId': 'chiang-mai',
        'countryId': 'country-thailand',
        'engName': 'Chiang Mai',
      },
    ],
  };

  test('parseTransitCityIndex parses the contract, normalizes ids', () {
    final index = parseTransitCityIndex(payload);
    expect(index.map((e) => e.cityId), ['mandalay', 'bangkok', 'chiang-mai']);
    final mandalay = index.first;
    expect(mandalay.countryId, 'myanmar');
    expect(mandalay.mmName, 'မန္တလေး');
    expect(mandalay.engName, 'Mandalay');
    expect(mandalay.routeCount, 4);
    expect(mandalay.stopCount, 60);
    expect(mandalay.version, 'v3');
    expect(mandalay.etag, 'abc');
    expect(mandalay.isSeeded, isFalse);
    // ISO / prefixed country ids fold to the catalog names.
    expect(index[1].countryId, 'thailand');
    expect(index[2].countryId, 'thailand');
    expect(index[2].routeCount, isNull);
    // Cached copy round-trips through toJson.
    final cached = parseTransitCityIndex({
      'cities': [for (final e in index) e.toJson()],
    });
    expect(transitCityIndexSignature(cached), transitCityIndexSignature(index));
  });

  test('parseTransitCityIndex tolerates junk and bare lists', () {
    expect(parseTransitCityIndex(null), isEmpty);
    expect(parseTransitCityIndex('nope'), isEmpty);
    expect(parseTransitCityIndex({'cities': 'nope'}), isEmpty);
    expect(
      parseTransitCityIndex([
        {'id': 'city-praha', 'engName': 'Prague', 'routeCount': '3'},
      ]).single.cityId,
      'prague',
    );
  });

  test('normalizeTransitCityId/CountryId fold prefixes and aliases', () {
    expect(normalizeTransitCityId(' City-Mandalay '), 'mandalay');
    expect(normalizeTransitCityId('BKK'), 'bangkok');
    expect(normalizeTransitCityId('praha'), 'prague');
    expect(normalizeTransitCityId('Chiang Mai'), 'chiang-mai');
    expect(normalizeTransitCountryId('MM'), 'myanmar');
    expect(normalizeTransitCountryId('country-thailand'), 'thailand');
    expect(normalizeTransitCountryId('CZ'), 'czechia');
    expect(normalizeTransitCountryId(''), 'myanmar');
    expect(normalizeTransitCountryId('country-vietnam'), 'vietnam');
  });

  test('discovered city matches by id, prefix and English name', () {
    final index = parseTransitCityIndex(payload);
    expect(transitEntryCityIdFor('mandalay', index: index), 'mandalay');
    expect(transitEntryCityIdFor('city-mandalay', index: index), 'mandalay');
    expect(
      transitEntryCityIdFor('custom-1', engName: 'Mandalay', index: index),
      'mandalay',
    );
    expect(
      transitEntryCityIdFor('chiang-mai', engName: 'Chiang Mai', index: index),
      'chiang-mai',
    );
    // Not in the index: no card.
    expect(transitEntryCityIdFor('bagan', engName: 'Bagan', index: index),
        isNull);
    expect(transitEntryCityIdFor('here', index: index), isNull);
    // transitCityIdFor (non-Yangon) also discovers, Yangon stays out.
    expect(transitCityIdFor('mandalay', index: index), 'mandalay');
    expect(
      transitCityIdFor('yangon', index: const [
        TransitCityIndexEntry(cityId: 'yangon', routeCount: 100),
      ]),
      isNull,
    );
  });

  test('seeded cities survive an empty index (guest/offline/failure)', () {
    expect(transitEntryCityIdFor('yangon'), 'yangon');
    expect(transitEntryCityIdFor('city-yangon'), 'yangon');
    expect(transitEntryCityIdFor('bangkok'), 'bangkok');
    expect(transitEntryCityIdFor('prague'), 'prague');
    expect(transitEntryCityIdFor('mandalay', engName: 'Mandalay'), isNull);
  });

  test('Trips gate: GPS city only, discovered cities included', () {
    final index = parseTransitCityIndex(payload);
    expect(
      tripsTransitEntryCityIdFor(
        hasCurrentLocation: true,
        currentCityId: 'mandalay',
        currentCityEngName: 'Mandalay',
        index: index,
      ),
      'mandalay',
    );
    // No GPS fix: browsing selection never surfaces a card on Trips.
    expect(
      tripsTransitEntryCityIdFor(
        hasCurrentLocation: false,
        currentCityId: 'mandalay',
        index: index,
      ),
      isNull,
    );
    expect(
      tripsTransitEntryCityIdFor(
        hasCurrentLocation: true,
        currentCityId: 'bagan',
        currentCityEngName: 'Bagan',
        index: index,
      ),
      isNull,
    );
  });

  testWidgets('discovered city card is generic, not BTS/Metro', (
    tester,
  ) async {
    final index = parseTransitCityIndex(payload);
    final mandalay = cityById('mandalay')!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CityTransitCard(city: mandalay, transitIndex: index),
        ),
      ),
    );
    expect(find.text('မန္တလေး သယ်ယူပို့ဆောင်ရေး လိုင်းများ'), findsOneWidget);
    expect(find.text('ယာဉ်လိုင်း 4 လိုင်း · မှတ်တိုင် 60 ခု'), findsOneWidget);
    expect(find.text('MAN'), findsOneWidget);
    expect(find.textContaining('BTS'), findsNothing);
    expect(find.textContaining('Metro'), findsNothing);
  });

  testWidgets('no index: Mandalay hidden, seeded Bangkok/Yangon show', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              CityTransitCard(city: cityById('mandalay')!),
              const CityTransitCard(
                city: TripCity(
                  id: 'bangkok',
                  mmName: 'ဘန်ကောက်',
                  engName: 'Bangkok',
                  latitude: 13.7563,
                  longitude: 100.5018,
                  countryId: 'thailand',
                ),
              ),
              CityTransitCard(city: cityById('yangon')!),
            ],
          ),
        ),
      ),
    );
    expect(find.textContaining('မန္တလေး'), findsNothing);
    expect(find.text('BTS'), findsOneWidget);
    expect(find.text('YBS ယာဉ်လိုင်းများ'), findsOneWidget);
  });
}
