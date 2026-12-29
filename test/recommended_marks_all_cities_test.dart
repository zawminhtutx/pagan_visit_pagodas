import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/explore/place_filter.dart';

UserJourney journey({
  Set<String> visited = const {},
  Set<String> favorites = const {},
  List<Map<String, dynamic>> customPlaces = const [],
}) => UserJourney(
  visitedPlaceIds: visited,
  favoritePlaceIds: favorites,
  notes: const {},
  historyOverrides: const {},
  customPlaces: customPlaces,
  customRoutes: const [],
  savedRouteIds: const {},
  routePlaceOrders: const {},
);

RecommendedPlace recommended({
  required String id,
  required String cityId,
  required String catalogCityId,
  required String countryId,
  required String engName,
}) => RecommendedPlace(
  id: id,
  cityId: cityId,
  mmName: engName,
  engName: engName,
  latitude: 1,
  longitude: 2,
  catalogCityId: catalogCityId,
  countryId: countryId,
);

void main() {
  group('recommended want-to-go / visited marks in every city', () {
    // Bagan catalog place + recommended places in Yangon (Myanmar),
    // Bangkok (Thailand) and Prague (Czechia), marked from Explore
    // cards / detail exactly as the toggles store them.
    final baganCatalog = BaganData(
      places: const [
        Pagoda(
          id: 'ananda',
          mmName: 'အာနန္ဒာ',
          engName: 'Ananda',
          latitude: 21.17,
          longitude: 94.87,
          cityId: 'bagan',
        ),
      ],
      routes: const [],
    );
    final yangon = recommended(
      id: 'shwedagon',
      cityId: 'city-yangon',
      catalogCityId: 'yangon',
      countryId: 'myanmar',
      engName: 'Shwedagon Pagoda',
    );
    final bangkok = recommended(
      id: 'wat-arun',
      cityId: 'city-bangkok',
      catalogCityId: 'bangkok',
      countryId: 'thailand',
      engName: 'Wat Arun',
    );
    final prague = recommended(
      id: 'prague-castle',
      cityId: 'city-prague',
      catalogCityId: 'prague',
      countryId: 'czechia',
      engName: 'Prague Castle',
    );

    test('toPagoda bridges carry the catalog city for every country', () {
      expect(yangon.toPagoda().id, 'recommended-shwedagon');
      expect(yangon.toPagoda().cityId, 'yangon');
      expect(bangkok.toPagoda().cityId, 'bangkok');
      expect(prague.toPagoda().cityId, 'prague');
      // Dataset-only city id (no catalogCityId) still normalizes.
      final datasetOnly = recommended(
        id: 'x',
        cityId: 'city-chiang-mai',
        catalogCityId: '',
        countryId: 'thailand',
        engName: 'X',
      );
      expect(datasetOnly.toPagoda().cityId, 'chiang-mai');
    });

    test('marks aggregate across cities, selected city first', () {
      final marks = aggregateJourneyMarks(
        {
          'bagan': journey(visited: {'ananda'}),
          'yangon': journey(favorites: {'recommended-shwedagon'}),
          'bangkok': journey(
            visited: {'recommended-wat-arun'},
            favorites: {'recommended-wat-arun'},
          ),
          'prague': journey(favorites: {'recommended-prague-castle'}),
        },
        preferredCityId: 'yangon',
      );
      expect(marks.favoriteIds, [
        'recommended-shwedagon',
        'recommended-wat-arun',
        'recommended-prague-castle',
      ]);
      expect(marks.visitedIds, ['recommended-wat-arun', 'ananda']);
    });

    test('marked places resolve in every city, not just Bagan', () {
      final marks = aggregateJourneyMarks({
        'bagan': journey(visited: {'ananda'}),
        'yangon': journey(favorites: {'recommended-shwedagon'}),
        'bangkok': journey(visited: {'recommended-wat-arun'}),
        'prague': journey(favorites: {'recommended-prague-castle'}),
      });
      final extra = [
        yangon.toPagoda(),
        bangkok.toPagoda(),
        prague.toPagoda(),
        ...marks.customPlaces,
      ];
      expect(
        resolveMarkedPlaces(
          baganCatalog,
          marks.visitedIds,
          extra: extra,
        ).map((place) => place.engName),
        ['Ananda', 'Wat Arun'],
      );
      expect(
        resolveMarkedPlaces(
          baganCatalog,
          marks.favoriteIds,
          extra: extra,
        ).map((place) => place.engName),
        ['Shwedagon Pagoda', 'Prague Castle'],
      );
    });

    test('mark snapshot resolves without the recommended cache', () {
      // Toggle stores a snapshot in customPlaces; Saved Places reads
      // it back through aggregateJourneyMarks.
      final snapshot = bangkok.toPagoda().toLocalJson();
      final marks = aggregateJourneyMarks({
        'bangkok': journey(
          favorites: {'recommended-wat-arun'},
          customPlaces: [snapshot],
        ),
      });
      final resolved = resolveMarkedPlaces(
        baganCatalog,
        marks.favoriteIds,
        extra: marks.customPlaces,
      );
      expect(resolved.single.engName, 'Wat Arun');
      expect(resolved.single.cityId, 'bangkok');
      expect(resolved.single.isRecommendedSnapshot, isTrue);
    });

    test('card state matches marks for non-Bagan recommended places', () {
      final journeys = {
        'bangkok': journey(favorites: {'recommended-wat-arun'}),
        'prague': journey(visited: {'recommended-prague-castle'}),
      };
      expect(
        placeMatchesState(
          bangkok.toPagoda(),
          journeys['bangkok'],
          PlaceStateFilter.wantToGo,
        ),
        isTrue,
      );
      expect(
        placeMatchesState(
          prague.toPagoda(),
          journeys['prague'],
          PlaceStateFilter.visited,
        ),
        isTrue,
      );
      expect(
        placeMatchesState(
          yangon.toPagoda(),
          journeys['bangkok'],
          PlaceStateFilter.wantToGo,
        ),
        isFalse,
      );
    });
  });
}
