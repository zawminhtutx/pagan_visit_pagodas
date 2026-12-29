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
}
