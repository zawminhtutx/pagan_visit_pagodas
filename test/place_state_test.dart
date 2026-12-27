import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

PlaceState serverState({
  String placeId = 'ananda',
  bool wantToGo = false,
  bool visited = false,
  String wantToGoUpdatedAt = '1970-01-01T00:00:00.000Z',
  String visitedUpdatedAt = '1970-01-01T00:00:00.000Z',
}) => PlaceState.fromJson({
  'placeKey': 'bagan:$placeId',
  'cityId': 'bagan',
  'placeId': placeId,
  'sharedPlaceId': null,
  'wantToGo': wantToGo,
  'visited': visited,
  'wantToGoUpdatedAt': wantToGoUpdatedAt,
  'visitedUpdatedAt': visitedUpdatedAt,
});

void main() {
  test('PlaceState parses the server contract, including friend rows', () {
    final state = PlaceState.fromJson({
      'placeKey': 'bagan:ananda',
      'cityId': 'bagan',
      'placeId': 'ananda',
      'sharedPlaceId': null,
      'wantToGo': true,
      'visited': false,
      'wantToGoAt': '2026-12-27T10:00:00.000Z',
      'visitedAt': null,
      'wantToGoUpdatedAt': '2026-12-27T10:00:00.000Z',
      'visitedUpdatedAt': '1970-01-01T00:00:00.000Z',
      'userId': 'user-1',
      'userName': 'ကိုကို',
      'userAvatar': '',
    });
    expect(state.wantToGo, isTrue);
    expect(state.visited, isFalse);
    expect(state.valueFor(PlaceStateKind.wantToGo), isTrue);
    expect(state.displayName, 'ကိုကို');
    expect(PlaceStateKind.wantToGo.apiValue, 'WANT_TO_GO');
    expect(PlaceStateKind.visited.apiValue, 'VISITED');
  });

  test('placeStateEntries sends legacy marks with an epoch clock', () {
    final app = AppUserData(
      activeCityId: 'bagan',
      cities: {
        'bagan': UserJourney.empty().copyWith(
          favoritePlaceIds: {'ananda'},
          visitedPlaceIds: {'shwezigon'},
        ),
      },
    );
    final entries = JourneyStore.placeStateEntries(app);
    expect(entries, hasLength(2));
    for (final entry in entries) {
      expect(entry['cityId'], 'bagan');
      expect(entry['value'], isTrue);
      expect(entry['clientUpdatedAt'], '1970-01-01T00:00:00.000Z');
    }
    expect(
      entries.map((entry) => entry['state']),
      containsAll(['WANT_TO_GO', 'VISITED']),
    );
  });

  test('placeStateEntries includes removals recorded in the stamp map', () {
    final app = AppUserData(
      activeCityId: 'bagan',
      cities: {
        'bagan': UserJourney.empty().copyWith(
          placeStateUpdatedAt: {
            'ananda|WANT_TO_GO': '2026-12-27T10:00:00.000Z',
          },
        ),
      },
    );
    final entries = JourneyStore.placeStateEntries(app);
    expect(entries, hasLength(1));
    expect(entries.single['value'], isFalse);
    expect(entries.single['clientUpdatedAt'], '2026-12-27T10:00:00.000Z');
  });

  test('merge unions server marks without dropping local-only marks', () {
    final journey = UserJourney.empty().copyWith(
      favoritePlaceIds: {'local-only'},
    );
    final merged = JourneyStore.applyServerPlaceStates(journey, [
      serverState(
        wantToGo: true,
        wantToGoUpdatedAt: '2026-12-27T10:00:00.000Z',
      ),
    ]);
    expect(merged.favoritePlaceIds, containsAll(['local-only', 'ananda']));
  });

  test('a newer server removal wins over a legacy local mark', () {
    final journey = UserJourney.empty().copyWith(
      visitedPlaceIds: {'ananda'},
    );
    final merged = JourneyStore.applyServerPlaceStates(journey, [
      serverState(
        visited: false,
        visitedUpdatedAt: '2026-12-27T10:00:00.000Z',
      ),
    ]);
    expect(merged.visitedPlaceIds, isNot(contains('ananda')));
  });

  test('a newer local edit wins over an older server row', () {
    final journey = UserJourney.empty().copyWith(
      favoritePlaceIds: {'ananda'},
      placeStateUpdatedAt: {'ananda|WANT_TO_GO': '2026-12-27T12:00:00.000Z'},
    );
    final merged = JourneyStore.applyServerPlaceStates(journey, [
      serverState(
        wantToGo: false,
        wantToGoUpdatedAt: '2026-12-27T10:00:00.000Z',
      ),
    ]);
    expect(merged.favoritePlaceIds, contains('ananda'));
  });

  test('journey JSON round-trips place state stamps', () {
    final journey = UserJourney.empty().copyWith(
      favoritePlaceIds: {'ananda'},
      placeStateUpdatedAt: {'ananda|WANT_TO_GO': '2026-12-27T10:00:00.000Z'},
    );
    final restored = UserJourney.fromJson(journey.toJson());
    expect(restored.favoritePlaceIds, {'ananda'});
    expect(
      restored.placeStateUpdatedAt['ananda|WANT_TO_GO'],
      '2026-12-27T10:00:00.000Z',
    );
  });
}
