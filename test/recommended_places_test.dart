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
  String? countryId,
  String? kind,
  String? whyVisitEn,
  String? beautyDescriptionEn,
  String? descriptionEn,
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
  if (countryId != null) 'countryId': countryId,
  if (kind != null) 'kind': kind,
  if (whyVisitEn != null) 'whyVisitEn': whyVisitEn,
  if (beautyDescriptionEn != null)
    'beautyDescriptionEn': beautyDescriptionEn,
  if (descriptionEn != null) 'descriptionEn': descriptionEn,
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
      // Dataset-only city id normalizes to the catalog id, so
      // want-to-go / visited marks key the same journey as Explore.
      final datasetOnly = RecommendedPlace.fromJson(
        placeJson(cityId: 'city-bangkok', catalogCityId: ''),
      );
      expect(datasetOnly.toPagoda().cityId, 'bangkok');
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

  group('thailand and czechia', () {
    // Bangkok (Thailand) + Prague (Czechia) rows as the merged backend
    // serves them: city-<catalogId> ids, countryId, kind, English text.
    List<RecommendedCity> cities() => [
      RecommendedCity.fromJson({
        'id': 'city-yangon',
        'mmName': 'ရန်ကုန်',
        'engName': 'Yangon',
        'catalogCityId': 'yangon',
        'countryId': 'myanmar',
        'placeCount': 1,
      }),
      RecommendedCity.fromJson({
        'id': 'city-bangkok',
        'mmName': 'ဘန်ကောက်',
        'engName': 'Bangkok',
        'catalogCityId': 'bangkok',
        'countryId': 'thailand',
        'placeCount': 1,
      }),
      RecommendedCity.fromJson({
        'id': 'city-prague',
        'mmName': 'ပရက်ဂ်',
        'engName': 'Prague',
        'catalogCityId': 'prague',
        'countryId': 'czechia',
        'placeCount': 1,
      }),
    ];

    List<RecommendedPlace> places() => [
      RecommendedPlace.fromJson(placeJson(cityId: 'city-yangon')),
      RecommendedPlace.fromJson(
        placeJson(
          id: 'th1',
          cityId: 'city-bangkok',
          mmName: 'ဝပ်အရွန်',
          engName: 'Wat Arun',
          latitude: 13.7437,
          longitude: 100.4889,
          catalogCityId: 'bangkok',
          countryId: 'thailand',
          kind: 'pagoda',
          whyVisitEn: 'A riverside temple worth the ferry ride.',
          beautyDescriptionEn: 'Porcelain tiles glow at sunset.',
          descriptionEn: 'Temple of Dawn on the Chao Phraya.',
        ),
      ),
      RecommendedPlace.fromJson(
        placeJson(
          id: 'cz1',
          cityId: 'city-prague',
          mmName: 'ပရက်ဂ်ရဲတိုက်',
          engName: 'Prague Castle',
          latitude: 50.0911,
          longitude: 14.4016,
          catalogCityId: 'prague',
          countryId: 'czechia',
          kind: 'museum',
          whyVisitEn: 'The largest ancient castle complex.',
          descriptionEn: 'Seat of Czech rulers for a millennium.',
        ),
      ),
    ];

    test('countryId, kind and En fields parse; old rows are Myanmar', () {
      final bangkok = cities()[1];
      expect(bangkok.countryId, 'thailand');
      expect(bangkok.isMyanmar, isFalse);
      expect(bangkok.countryName(isMy: false), 'Thailand');
      expect(bangkok.countryName(isMy: true), 'ထိုင်းနိုင်ငံ');
      expect(cities()[2].countryName(isMy: false), 'Czechia');
      expect(recommendedCountryName('myanmar', isMy: false), 'Myanmar');

      final watArun = places()[1];
      expect(watArun.countryId, 'thailand');
      expect(watArun.kind, 'pagoda');
      expect(watArun.whyVisitEn, contains('riverside'));
      expect(watArun.toJson()['countryId'], 'thailand');
      expect(watArun.toJson()['whyVisitEn'], watArun.whyVisitEn);
      expect(watArun.toJson()['kind'], 'pagoda');
      // Kind reaches the card/filter bridge.
      expect(places()[2].toPagoda().kind.id, 'museum');

      // Old cache / Myanmar rows without the new fields.
      final oldCity = RecommendedCity.fromJson({
        'id': 'city-yangon',
        'mmName': 'ရန်ကုန်',
        'engName': 'Yangon',
      });
      expect(oldCity.countryId, 'myanmar');
      final oldPlace = RecommendedPlace.fromJson(placeJson());
      expect(oldPlace.countryId, 'myanmar');
      expect(oldPlace.kind, '');
      expect(oldPlace.whyVisitEn, '');
      // Round-trip through cache JSON keeps the new fields.
      final restored = RecommendedPlace.fromJson(watArun.toJson());
      expect(restored.countryId, 'thailand');
      expect(restored.descriptionEn, watArun.descriptionEn);
    });

    test('selected TH/CZ city filters to its places; All shows all', () {
      final allCities = cities();
      final allPlaces = places();
      // Catalog ids from TripSession resolve via catalogCityId.
      expect(
        resolveRecommendedCityId(allCities, 'bangkok', countryId: 'thailand'),
        'city-bangkok',
      );
      expect(
        resolveRecommendedCityId(allCities, 'prague', countryId: 'czechia'),
        'city-prague',
      );
      expect(resolveRecommendedCityId(allCities, 'bangkok'), 'city-bangkok');
      // Myanmar default is unchanged.
      expect(
        resolveRecommendedCityId(allCities, 'yangon', countryId: 'myanmar'),
        'city-yangon',
      );
      // Selected TH/CZ city: only its places, by dataset or catalog id.
      expect(
        filterRecommendedPlaces(allPlaces, cityId: 'city-bangkok').single.id,
        'th1',
      );
      expect(
        filterRecommendedPlaces(allPlaces, cityId: 'prague').single.id,
        'cz1',
      );
      expect(
        filterRecommendedPlaces(allPlaces, cityId: 'city-yangon').single.id,
        'p1',
      );
      // All (no city) within a selected country: only that country.
      expect(
        filterRecommendedPlaces(allPlaces, countryId: 'thailand')
            .map((p) => p.id),
        ['th1'],
      );
      expect(
        filterRecommendedPlaces(allPlaces, countryId: 'myanmar')
            .map((p) => p.id),
        ['p1'],
      );
      expect(
        filterRecommendedPlaces(
          allPlaces,
          countryId: 'thailand',
          cityId: 'city-yangon',
        ),
        isEmpty,
      );
      // No country selected: every country.
      expect(filterRecommendedPlaces(allPlaces), hasLength(3));
      expect(
        filterRecommendedPlaces(allPlaces).map((p) => p.countryId),
        containsAll(['myanmar', 'thailand', 'czechia']),
      );
      // Search reaches English text and country names.
      expect(
        filterRecommendedPlaces(allPlaces, query: 'riverside').single.id,
        'th1',
      );
      expect(
        filterRecommendedPlaces(allPlaces, query: 'czechia').single.id,
        'cz1',
      );
    });

    test('localized snippet/description: En, with Burmese fallback', () {
      final watArun = places()[1];
      expect(watArun.snippetText(isMy: false), contains('riverside'));
      expect(watArun.snippetText(isMy: true), 'သွားသင့်သော အကြောင်းရင်း');
      expect(watArun.beautyText(isMy: false), contains('Porcelain'));
      expect(watArun.descriptionText(isMy: false), contains('Chao Phraya'));
      expect(watArun.descriptionText(isMy: true), 'အကြောင်းအရာ');
      // Missing En field (Prague beauty) falls back to Burmese.
      expect(places()[2].beautyText(isMy: false), 'အလှအပ ဖော်ပြချက်');
      // Myanmar row without En fields: English locale shows Burmese.
      final shwedagon = places()[0];
      expect(shwedagon.snippetText(isMy: false), shwedagon.whyVisit);
      expect(shwedagon.snippet, shwedagon.whyVisit);
      expect(
        watArun.toPagoda(isMy: false).description,
        contains('riverside'),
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
      expect(data.places.first.id, 'p1');
      expect(data.places.any((place) => place.countryId == 'india'), isTrue);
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
      expect(data.places.first.id, 'p1');
      expect(data.places.any((place) => place.countryId == 'india'), isTrue);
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

  group('tripPickerPlaces (personal trip picker)', () {
    RecommendedPlace rec({
      required String id,
      required String cityId,
      String countryId = 'myanmar',
      String catalogCityId = '',
      double latitude = 16.8,
      double longitude = 96.15,
    }) => RecommendedPlace(
      id: id,
      cityId: cityId,
      mmName: 'နေရာ $id',
      engName: 'Place $id',
      latitude: latitude,
      longitude: longitude,
      catalogCityId: catalogCityId,
      countryId: countryId,
    );

    test('recommended places show for a city with no catalog places', () {
      final places = tripPickerPlaces(
        catalog: const [],
        extra: const [],
        recommended: [
          rec(id: 'y1', cityId: 'city-yangon', catalogCityId: 'yangon'),
          rec(id: 'm1', cityId: 'city-mandalay', catalogCityId: 'mandalay'),
        ],
        cityId: 'yangon',
        countryId: 'myanmar',
      );
      expect(places.map((place) => place.id), ['recommended-y1']);
      expect(places.single.isRecommendedSnapshot, isTrue);
    });

    test('Thailand city shows only Thailand places', () {
      final places = tripPickerPlaces(
        catalog: const [],
        extra: const [],
        recommended: [
          rec(
            id: 'b1',
            cityId: 'city-bangkok',
            countryId: 'thailand',
            catalogCityId: 'bangkok',
          ),
          rec(
            id: 'p1',
            cityId: 'city-prague',
            countryId: 'czechia',
            catalogCityId: 'prague',
          ),
          rec(id: 'y1', cityId: 'city-yangon', catalogCityId: 'yangon'),
        ],
        cityId: 'bangkok',
        countryId: 'thailand',
      );
      expect(places.map((place) => place.id), ['recommended-b1']);
    });

    test('trip GPS waypoints in extra are not offered as places', () {
      const waypoint = Pagoda(
        id: 'local-from-post1-0',
        mmName: 'စမှတ်',
        engName: '',
        latitude: 16.8,
        longitude: 96.15,
      );
      const sharedCopy = Pagoda(
        id: 'server-uuid',
        mmName: 'မှတ်တိုင် 2',
        engName: '',
        latitude: 16.81,
        longitude: 96.16,
        clientId: 'local-from-post1-1',
      );
      const ownPlace = Pagoda(
        id: 'local-123',
        mmName: 'ကိုယ်ပိုင်နေရာ',
        engName: 'My place',
        latitude: 16.82,
        longitude: 96.17,
      );
      final places = tripPickerPlaces(
        catalog: const [],
        extra: const [waypoint, sharedCopy, ownPlace],
        recommended: const [],
        cityId: 'yangon',
        countryId: 'myanmar',
      );
      expect(places.map((place) => place.id), ['local-123']);
    });

    test('Bagan catalog duplicate is offered once, as catalog place', () {
      const catalogPlace = Pagoda(
        id: 'ananda',
        mmName: 'အာနန္ဒာ',
        engName: 'Ananda',
        latitude: 21.17,
        longitude: 94.87,
      );
      final places = tripPickerPlaces(
        catalog: const [catalogPlace],
        extra: const [],
        recommended: [
          rec(
            id: 'ananda-rec',
            cityId: 'city-bagan',
            catalogCityId: 'bagan',
            latitude: 21.1701,
            longitude: 94.8701,
          ),
        ],
        cityId: 'bagan',
        countryId: 'myanmar',
      );
      expect(places.map((place) => place.id), ['ananda']);
    });
  });
}
