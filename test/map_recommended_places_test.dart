import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/services/bagan_repository.dart';

RecommendedPlace place({
  required String id,
  required String cityId,
  String catalogCityId = '',
  double latitude = 21.9588,
  double longitude = 96.0891,
}) => RecommendedPlace(
  id: id,
  cityId: cityId,
  mmName: 'နေရာ $id',
  engName: 'Place $id',
  latitude: latitude,
  longitude: longitude,
  catalogCityId: catalogCityId,
);

void main() {
  group('recommended places on the Map screen', () {
    final base = BaganRepository.baseFromRecommended([
      place(id: 'mandalay-1', cityId: 'city-mandalay'),
      place(
        id: 'yangon-1',
        cityId: 'city-yangon',
        catalogCityId: 'yangon',
        latitude: 16.7983,
        longitude: 96.1496,
      ),
      place(
        id: 'bangkok-1',
        cityId: 'city-bangkok',
        catalogCityId: 'bangkok',
        latitude: 13.75,
        longitude: 100.49,
      ),
      place(
        id: 'bagan-uuid',
        cityId: 'city-bagan',
        catalogCityId: 'bagan',
        latitude: 21.17,
        longitude: 94.86,
      ),
    ]);

    test('every city reaches the map base, not just Bagan', () {
      expect(base.places, hasLength(4));
      expect(base.forCity('mandalay').places.single.engName, 'Place mandalay-1');
      expect(base.forCity('yangon').places.single.engName, 'Place yangon-1');
      expect(base.forCity('bangkok').places.single.engName, 'Place bangkok-1');
    });

    test('non-Bagan places keep the Explore card identity', () {
      expect(base.forCity('mandalay').places.single.id, 'recommended-mandalay-1');
      expect(base.forCity('mandalay').places.single.hasLocation, isTrue);
    });

    test('unfiltered base handed to the Map has every city at once', () {
      // The Map tab receives the full base (not forCity(selected)),
      // so panning away from the selected city still shows the
      // other cities' recommended pins.
      expect(
        base.places.map((place) => place.cityId).toSet(),
        containsAll(<String>{'mandalay', 'yangon', 'bangkok', 'bagan'}),
      );
    });

    test('Bagan keeps its original place id for saved marks/routes', () {
      expect(base.forCity('bagan').places.single.id, 'bagan-uuid');
    });
  });
}
