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

  group('isExploreCardPlace (trip waypoints stay out of Explore)', () {
    test('auto route waypoint by id is excluded in every tab', () {
      // Sampled GPS point stored by saveSharedPostRoute.
      final waypoint = place(id: 'local-from-post1-0');
      expect(isExploreCardPlace(waypoint), isFalse);
      for (final tab in PlaceStateFilter.values) {
        expect(
          placeMatchesFilters(
            waypoint,
            journey: null,
            state: tab,
            kind: null,
          ),
          isFalse,
          reason: tab.name,
        );
      }
    });

    test('synced server copy (clientId local-from-) is excluded', () {
      // _pushPlace syncs the waypoint; sharedPlaces returns it with a
      // server id and the waypoint id as clientId.
      final sharedCopy = place(
        id: 'server-uuid',
        clientId: 'local-from-post1-1',
      );
      expect(isExploreCardPlace(sharedCopy), isFalse);
      expect(
        placeMatchesFilters(
          sharedCopy,
          journey: const UserJourney.empty().copyWith(
            visitedPlaceIds: {'local-from-post1-1'},
          ),
          state: PlaceStateFilter.visited,
          kind: null,
        ),
        isFalse,
      );
    });

    test('genuine custom, community and recommended places pass', () {
      expect(isExploreCardPlace(place(id: 'local-123')), isTrue);
      expect(
        isExploreCardPlace(place(id: 'server-uuid', clientId: 'local-123')),
        isTrue,
      );
      expect(isExploreCardPlace(place(id: 'recommended-y1')), isTrue);
      // Regression: the server recommended card itself carries id /
      // clientId `recommended-<id>`; it must survive the Explore
      // state/kind filters or no recommended place ever shows.
      expect(
        placeMatchesFilters(
          place(id: 'recommended-y1', clientId: 'recommended-y1'),
          journey: null,
          state: PlaceStateFilter.notVisited,
          kind: null,
        ),
        isTrue,
      );
      expect(isExploreCardPlace(place(id: 'ananda')), isTrue);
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
