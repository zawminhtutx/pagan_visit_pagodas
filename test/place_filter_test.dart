import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/explore/place_filter.dart';

Pagoda place({
  String id = 'p1',
  String clientId = '',
  PlaceKind kind = PlaceKind.pagoda,
}) => Pagoda(
  id: id,
  mmName: 'နေရာ',
  engName: 'Place',
  latitude: null,
  longitude: null,
  kind: kind,
  clientId: clientId,
);

void main() {
  group('placeMatchesState', () {
    test('all matches everything, even without a journey', () {
      expect(
        placeMatchesState(place(), null, PlaceStateFilter.all),
        isTrue,
      );
    });

    test('not visited excludes visited but keeps want-to-go', () {
      final journey = const UserJourney.empty().copyWith(
        visitedPlaceIds: {'p1'},
        favoritePlaceIds: {'p2'},
      );
      expect(
        placeMatchesState(place(), journey, PlaceStateFilter.notVisited),
        isFalse,
      );
      expect(
        placeMatchesState(
          place(id: 'p2'),
          journey,
          PlaceStateFilter.notVisited,
        ),
        isTrue,
      );
      expect(
        placeMatchesState(
          place(id: 'p3'),
          journey,
          PlaceStateFilter.notVisited,
        ),
        isTrue,
      );
    });

    test('want-to-go and visited read their own mark sets', () {
      final journey = const UserJourney.empty().copyWith(
        visitedPlaceIds: {'p1'},
        favoritePlaceIds: {'p2'},
      );
      expect(
        placeMatchesState(place(), journey, PlaceStateFilter.visited),
        isTrue,
      );
      expect(
        placeMatchesState(place(), journey, PlaceStateFilter.wantToGo),
        isFalse,
      );
      expect(
        placeMatchesState(place(id: 'p2'), journey, PlaceStateFilter.wantToGo),
        isTrue,
      );
    });

    test('a mark stored under the client id still matches', () {
      final journey = const UserJourney.empty().copyWith(
        favoritePlaceIds: {'local-1'},
      );
      expect(
        placeMatchesState(
          place(id: 'server-uuid', clientId: 'local-1'),
          journey,
          PlaceStateFilter.wantToGo,
        ),
        isTrue,
      );
    });

    test('without a journey nothing is want-to-go or visited', () {
      expect(
        placeMatchesState(place(), null, PlaceStateFilter.wantToGo),
        isFalse,
      );
      expect(
        placeMatchesState(place(), null, PlaceStateFilter.visited),
        isFalse,
      );
      expect(
        placeMatchesState(place(), null, PlaceStateFilter.notVisited),
        isTrue,
      );
    });
  });

  group('placeMatchesFilters', () {
    final journey = const UserJourney.empty().copyWith(
      visitedPlaceIds: {'p1'},
    );

    test('state and kind must both match', () {
      expect(
        placeMatchesFilters(
          place(kind: PlaceKind.restaurant),
          journey: journey,
          state: PlaceStateFilter.visited,
          kind: PlaceKind.restaurant,
        ),
        isTrue,
      );
      expect(
        placeMatchesFilters(
          place(kind: PlaceKind.restaurant),
          journey: journey,
          state: PlaceStateFilter.notVisited,
          kind: PlaceKind.restaurant,
        ),
        isFalse,
      );
      expect(
        placeMatchesFilters(
          place(kind: PlaceKind.restaurant),
          journey: journey,
          state: PlaceStateFilter.visited,
          kind: PlaceKind.hotel,
        ),
        isFalse,
      );
    });

    test('null kind means every kind', () {
      for (final kind in PlaceKind.values) {
        expect(
          placeMatchesFilters(
            place(kind: kind),
            journey: journey,
            state: PlaceStateFilter.all,
            kind: null,
          ),
          isTrue,
          reason: kind.id,
        );
      }
    });
  });
}
