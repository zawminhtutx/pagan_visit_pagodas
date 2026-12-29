import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/models/transit.dart';
import 'package:bagan_pilgrimage/services/recommended_places.dart';

void main() {
  test('transitEntryCityIdFor covers Yangon, Bangkok and Prague', () {
    expect(transitEntryCityIdFor('yangon'), 'yangon');
    expect(transitEntryCityIdFor('city-yangon'), 'yangon');
    expect(transitEntryCityIdFor('custom-1', engName: 'Yangon'), 'yangon');
    expect(transitEntryCityIdFor('bangkok'), 'bangkok');
    expect(transitEntryCityIdFor('city-bangkok'), 'bangkok');
    expect(transitEntryCityIdFor('prague'), 'prague');
    expect(transitEntryCityIdFor('city-prague'), 'prague');
    expect(transitEntryCityIdFor('praha'), 'prague');
    expect(transitEntryCityIdFor('bagan', engName: 'Bagan'), isNull);
    expect(transitEntryCityIdFor('here'), isNull);
  });

  test('empty recommended download keeps the cached dataset', () async {
    final cached = RecommendedPlacesData(
      cities: const [],
      places: const [
        RecommendedPlace(
          id: 'p1',
          cityId: 'city-yangon',
          mmName: 'ရွှေတိဂုံ',
          engName: 'Shwedagon',
          catalogCityId: 'yangon',
        ),
      ],
      version: 'v2',
    );
    var saves = 0;
    final loader = RecommendedPlacesLoader(
      fetchVersion: () async => const RecommendedVersion(version: 'v3'),
      fetchCities: () async => const [],
      fetchPlaces: () async => const [],
      loadCache: () async => cached,
      saveCache: (_) async => saves++,
    );
    final data = await loader.load();
    expect(data.places.single.id, 'p1');
    expect(data.stale, isTrue);
    expect(saves, 0);
  });

  test('Explore: selected Yangon shows all its recommended places', () {
    const cities = [
      RecommendedCity(
        id: 'city-yangon',
        mmName: 'ရန်ကုန်',
        engName: 'Yangon',
        catalogCityId: 'yangon',
      ),
    ];
    const places = [
      RecommendedPlace(
        id: 'p1',
        cityId: 'city-yangon',
        mmName: 'ရွှေတိဂုံ',
        engName: 'Shwedagon',
        catalogCityId: 'yangon',
      ),
      RecommendedPlace(
        id: 'p2',
        cityId: 'city-bangkok',
        mmName: 'ဘန်ကောက်',
        engName: 'Bangkok place',
        catalogCityId: 'bangkok',
        countryId: 'thailand',
      ),
    ];
    // Remote catalog Yangon row: unknown id, ISO country id. Resolve
    // by name, and the country scope must not filter its places out.
    final resolved = resolveRecommendedCityId(
      cities,
      'remote-yangon-uuid',
      countryId: 'MM',
      cityMmName: 'ရန်ကုန်',
      cityEngName: 'Yangon',
    );
    expect(resolved, 'city-yangon');
    final shown = filterRecommendedPlaces(
      places,
      cityId: resolved,
      countryId: 'MM',
    );
    expect(shown.map((place) => place.id), ['p1']);
    // No city selected: all recommended places show.
    expect(filterRecommendedPlaces(places).length, 2);
    expect(normalizeRecommendedCountryId('MM'), 'myanmar');
  });

  test('Trips transit: current location only', () {
    expect(
      tripsTransitEntryCityIdFor(
        hasCurrentLocation: true,
        currentCityId: 'yangon',
      ),
      'yangon',
    );
    // Browsing Yangon from elsewhere / no fix: no YBS card on Trips.
    expect(
      tripsTransitEntryCityIdFor(
        hasCurrentLocation: false,
        currentCityId: 'yangon',
      ),
      isNull,
    );
    expect(
      tripsTransitEntryCityIdFor(
        hasCurrentLocation: true,
        currentCityId: 'bagan',
        currentCityEngName: 'Bagan',
      ),
      isNull,
    );
  });
}
