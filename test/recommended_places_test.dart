import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/recommended_places.dart';

Map<String, dynamic> placeJson({
  Object id = 'p1',
  String cityId = 'yangon',
  String mmName = 'ရွှေတိဂုံစေတီတော်',
  String engName = 'Shwedagon Pagoda',
  Object? latitude = 16.7983,
  Object? longitude = 96.1496,
  String catalogCityId = 'yangon',
}) => {
  'id': id,
  'cityId': cityId,
  'mmName': mmName,
  'engName': engName,
  'latitude': latitude,
  'longitude': longitude,
  'whyVisit': 'သွားသင့်သော အကြောင်းရင်း',
  'beautyDescription': 'အလှအပ ဖော်ပြချက်',
  'description': 'အကြောင်းအရာ',
  'recommended': true,
  'source': 'MyanmarTravelMap-v3',
  'catalogCityId': catalogCityId,
};

void main() {
  group('parsing', () {
    test('place parses contract fields, numeric id and string coords', () {
      final place = RecommendedPlace.fromJson(
        placeJson(id: 7, latitude: '16.7983', longitude: '96.1496'),
      );
      expect(place.id, '7');
      expect(place.cityId, 'yangon');
      expect(place.latitude, closeTo(16.7983, 0.0001));
      expect(place.whyVisit, isNotEmpty);
      expect(place.beautyDescription, isNotEmpty);
      expect(place.recommended, isTrue);
      expect(place.displayName(isMy: true), 'ရွှေတိဂုံစေတီတော်');
      expect(place.displayName(isMy: false), 'Shwedagon Pagoda');
      expect(place.secondaryName(isMy: false), 'ရွှေတိဂုံစေတီတော်');
      expect(place.hasLocation, isTrue);
      expect(place.catalogCityId, 'yangon');
      expect(place.toPagoda().id, 'recommended-7');
      expect(place.toPagoda().cityId, 'yangon');
    });

    test('listFrom accepts bare list and wrapper, skips junk rows', () {
      final bare = RecommendedPlace.listFrom([
        placeJson(),
        'junk',
        {'id': '', 'mmName': 'x'},
        {'id': 'p2'},
      ]);
      expect(bare.map((p) => p.id), ['p1']);
      final wrapped = RecommendedPlace.listFrom({
        'places': [placeJson(id: 'p9')],
      });
      expect(wrapped.single.id, 'p9');
      expect(RecommendedPlace.listFrom(null), isEmpty);
    });

    test('fromResponse accepts bare and {place: ...} shapes', () {
      expect(RecommendedPlace.fromResponse(placeJson())?.id, 'p1');
      expect(
        RecommendedPlace.fromResponse({'place': placeJson(id: 'p2')})?.id,
        'p2',
      );
      expect(RecommendedPlace.fromResponse('nope'), isNull);
    });

    test('city and version parse; version matches on version or etag', () {
      final city = RecommendedCity.fromJson({
        'id': 'yangon',
        'mmName': 'ရန်ကုန်',
        'engName': 'Yangon',
        'regionMmName': 'ရန်ကုန်တိုင်းဒေသကြီး',
        'regionEngName': 'Yangon Region',
        'latitude': 16.84,
        'longitude': 96.17,
        'placeCount': 5,
        'recommended': true,
        'source': 'MyanmarTravelMap-v3',
      });
      expect(city.placeCount, 5);
      expect(city.displayName(isMy: false), 'Yangon');
      expect(city.regionName(isMy: true), 'ရန်ကုန်တိုင်းဒေသကြီး');

      final version = RecommendedVersion.fromJson({
        'version': 'v3',
        'etag': 'abc',
        'cityCount': 32,
        'placeCount': 53,
      });
      expect(version.cityCount, 32);
      expect(version.placeCount, 53);
      expect(version.matches(const RecommendedVersion(version: 'v3')), isTrue);
      expect(version.matches(const RecommendedVersion(etag: 'abc')), isTrue);
      expect(
        version.matches(const RecommendedVersion(version: 'v2', etag: 'x')),
        isFalse,
      );
      expect(version.matches(const RecommendedVersion()), isFalse);
    });
  });

  group('dedupe and matching', () {
    test('dedupe drops same id and same name+pin, keeps other cities', () {
      final places = dedupeRecommendedPlaces([
        RecommendedPlace.fromJson(placeJson()),
        RecommendedPlace.fromJson(placeJson()), // same id
        RecommendedPlace.fromJson(placeJson(id: 'p2')), // same name + pin
        RecommendedPlace.fromJson(
          placeJson(
            id: 'p3',
            cityId: 'mandalay',
            latitude: 21.9588,
            longitude: 96.0891,
          ),
        ), // same name, another city
        RecommendedPlace.fromJson(
          placeJson(
            id: 'p4',
            mmName: 'ဆူးလေစေတီတော်',
            engName: 'Sule Pagoda',
            latitude: 16.7744,
            longitude: 96.1588,
          ),
        ),
      ]);
      expect(places.map((p) => p.id), ['p1', 'p3', 'p4']);
    });

    test('matches catalog place by pin, by name, not across cities', () {
      final recommended = RecommendedPlace.fromJson(placeJson());
      Pagoda pagoda({
        String mmName = 'အခြားနေရာ',
        String engName = 'Other',
        double? latitude,
        double? longitude,
      }) => Pagoda(
        id: 'c1',
        mmName: mmName,
        engName: engName,
        latitude: latitude,
        longitude: longitude,
      );

      // Same pin (~30 m away), different name.
      expect(
        recommendedMatchesPagoda(
          recommended,
          pagoda(latitude: 16.7986, longitude: 96.1496),
        ),
        isTrue,
      );
      // Same English name (spacing differs), pin a few hundred metres off.
      expect(
        recommendedMatchesPagoda(
          recommended,
          pagoda(
            engName: 'Shwe Dagon Pagoda',
            latitude: 16.801,
            longitude: 96.1496,
          ),
        ),
        isTrue,
      );
      // Same name but in Mandalay: a different place, must not hide it.
      expect(
        recommendedMatchesPagoda(
          recommended,
          pagoda(
            engName: 'Shwedagon Pagoda',
            latitude: 21.9588,
            longitude: 96.0891,
          ),
        ),
        isFalse,
      );
      // Different name and far away.
      expect(
        recommendedMatchesPagoda(
          recommended,
          pagoda(latitude: 16.7744, longitude: 96.1588),
        ),
        isFalse,
      );
      // Bagan overlap: Shwezigon recommended pin ~11 m from the catalog
      // "Shwe Zi Gon" pagoda dedupes by pin and by normalized name.
      final shwezigon = RecommendedPlace.fromJson(
        placeJson(
          id: 'city-bagan-shwezigon',
          cityId: 'city-bagan',
          mmName: 'ရွှေစည်းခုံ',
          engName: 'Shwezigon Pagoda',
          latitude: 21.1951,
          longitude: 94.8936,
        ),
      );
      expect(
        recommendedMatchesPagoda(
          shwezigon,
          pagoda(
            engName: 'Shwe Zi Gon Pagoda',
            latitude: 21.1952,
            longitude: 94.8936,
          ),
        ),
        isTrue,
      );
      // Name match with no pin on the catalog side still counts.
      expect(
        recommendedMatchesPagoda(
          recommended,
          pagoda(mmName: 'ရွှေတိဂုံစေတီတော်'),
        ),
        isTrue,
      );
    });

    test('filter by city and by name/city/description text', () {
      final yangon = RecommendedCity.fromJson({
        'id': 'yangon',
        'mmName': 'ရန်ကုန်',
        'engName': 'Yangon',
        'placeCount': 1,
      });
      final places = [
        RecommendedPlace.fromJson(placeJson()),
        RecommendedPlace.fromJson(
          placeJson(
            id: 'p2',
            cityId: 'bagan',
            mmName: 'အာနန္ဒာဘုရား',
            engName: 'Ananda Temple',
            latitude: 21.1707,
            longitude: 94.8679,
          ),
        ),
      ];
      final byId = {'yangon': yangon};
      expect(
        filterRecommendedPlaces(places, cityId: 'bagan').single.id,
        'p2',
      );
      expect(
        filterRecommendedPlaces(
          places,
          query: 'shwedagon',
          citiesById: byId,
        ).single.id,
        'p1',
      );
      expect(
        filterRecommendedPlaces(
          places,
          query: 'ရန်ကုန်',
          citiesById: byId,
        ).single.id,
        'p1',
      );
      expect(filterRecommendedPlaces(places, query: 'zzz'), isEmpty);
    });

    test('selected city resolves and filters; no city shows all', () {
      final cities = [
        RecommendedCity.fromJson({
          'id': 'city-yangon',
          'mmName': 'ရန်ကုန်',
          'engName': 'Yangon',
          'catalogCityId': 'yangon',
        }),
        RecommendedCity.fromJson({
          'id': 'city-bagan',
          'mmName': 'ပုဂံ',
          'engName': 'Bagan',
        }),
      ];
      // Catalog id from the app's city selection -> dataset city id.
      expect(resolveRecommendedCityId(cities, 'yangon'), 'city-yangon');
      // Dataset id passes through; prefix-only match also resolves.
      expect(resolveRecommendedCityId(cities, 'city-bagan'), 'city-bagan');
      expect(resolveRecommendedCityId(cities, 'bagan'), 'city-bagan');
      // No city selected -> show all; unknown city keeps filtering.
      expect(resolveRecommendedCityId(cities, ''), '');
      expect(resolveRecommendedCityId(cities, 'kalaw'), 'kalaw');

      final places = [
        RecommendedPlace.fromJson(placeJson(cityId: 'city-yangon')),
        RecommendedPlace.fromJson(
          placeJson(
            id: 'p2',
            cityId: 'city-bagan',
            engName: 'Ananda',
            catalogCityId: 'bagan',
          ),
        ),
      ];
      // Selected city: only its places, via resolved id or catalog id.
      expect(
        filterRecommendedPlaces(places, cityId: 'city-yangon').single.id,
        'p1',
      );
      expect(filterRecommendedPlaces(places, cityId: 'yangon').single.id, 'p1');
      // No city selected: all places; search still applies on top.
      expect(filterRecommendedPlaces(places), hasLength(2));
      expect(
        filterRecommendedPlaces(places, cityId: 'yangon', query: 'ananda'),
        isEmpty,
      );
    });
  });

  group('cache and loader', () {
    test('store round-trips through a temp directory', () async {
      final dir = await Directory.systemTemp.createTemp('recommended-test');
      addTearDown(() => dir.delete(recursive: true));
      final data = RecommendedPlacesData(
        cities: [
          RecommendedCity.fromJson({
            'id': 'yangon',
            'mmName': 'ရန်ကုန်',
            'engName': 'Yangon',
            'placeCount': 1,
          }),
        ],
        places: [RecommendedPlace.fromJson(placeJson())],
        version: 'v3',
        etag: 'abc',
        fetchedAt: DateTime(2026, 12, 28),
      );
      await RecommendedPlacesStore.save(data, dir);
      final loaded = await RecommendedPlacesStore.load(dir);
      expect(loaded?.version, 'v3');
      expect(loaded?.cities.single.id, 'yangon');
      expect(loaded?.places.single.whyVisit, data.places.single.whyVisit);
      // Corrupt cache reads as no cache, never throws.
      await File('${dir.path}/recommended_places.json')
          .writeAsString('not json');
      expect(await RecommendedPlacesStore.load(dir), isNull);
    });

    test('loader serves cache when version still matches', () async {
      var downloads = 0;
      final cached = RecommendedPlacesData(
        cities: const [],
        places: [RecommendedPlace.fromJson(placeJson())],
        version: 'v3',
      );
      final loader = RecommendedPlacesLoader(
        fetchVersion: () async =>
            const RecommendedVersion(version: 'v3', placeCount: 53),
        fetchCities: () async {
          downloads++;
          return const [];
        },
        fetchPlaces: () async {
          downloads++;
          return const [];
        },
        loadCache: () async => cached,
        saveCache: (_) async {},
      );
      final data = await loader.load();
      expect(data.places.single.id, 'p1');
      expect(data.stale, isFalse);
      expect(downloads, 0);
    });

    test('loader falls back to stale cache when download fails', () async {
      final cached = RecommendedPlacesData(
        cities: const [],
        places: [RecommendedPlace.fromJson(placeJson())],
        version: 'v2',
      );
      final loader = RecommendedPlacesLoader(
        fetchVersion: () async => const RecommendedVersion(version: 'v3'),
        fetchCities: () async => throw ApiException('offline'),
        fetchPlaces: () async => throw ApiException('offline'),
        loadCache: () async => cached,
        saveCache: (_) async {},
      );
      final data = await loader.load();
      expect(data.stale, isTrue);
      expect(data.places.single.id, 'p1');
    });

    test('loader propagates 401 instead of serving cache', () async {
      final loader = RecommendedPlacesLoader(
        fetchVersion: () async =>
            throw ApiException('unauthorized', statusCode: 401),
        fetchCities: () async => const [],
        fetchPlaces: () async => const [],
        loadCache: () async => RecommendedPlacesData(
          cities: const [],
          places: [RecommendedPlace.fromJson(placeJson())],
          version: 'v3',
        ),
        saveCache: (_) async {},
      );
      await expectLater(
        loader.load(),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
    });
  });
}
