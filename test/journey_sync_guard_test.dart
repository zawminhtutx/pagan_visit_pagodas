import 'dart:convert';
import 'dart:io';

import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/user_journey.dart';
import 'package:bagan_pilgrimage/models/user_profile.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/journey_sync.dart';
import 'package:flutter_test/flutter_test.dart';

UserJourney journey({
  Set<String> visited = const {},
  Set<String> favorites = const {},
  Map<String, String> notes = const {},
  List<Map<String, dynamic>> places = const [],
  List<Map<String, dynamic>> routes = const [],
  List<TripLog> tripLogs = const [],
  Map<String, String> stamps = const {},
}) => UserJourney(
  visitedPlaceIds: visited,
  favoritePlaceIds: favorites,
  notes: notes,
  historyOverrides: const {},
  customPlaces: places,
  customRoutes: routes,
  savedRouteIds: const {},
  routePlaceOrders: const {},
  placeStateUpdatedAt: stamps,
  tripLogs: tripLogs,
);

TripLog trip(String id, {int trackPoints = 0, String serverTripId = ''}) =>
    TripLog(
      id: id,
      routeId: 'route-1',
      routeName: 'Trip $id',
      mode: TransportMode.car,
      startedAt: DateTime.utc(2026, 12, 30, 8),
      endedAt: DateTime.utc(2026, 12, 30, 10),
      status: TripStatus.completed,
      serverTripId: serverTripId,
      track: [
        for (var i = 0; i < trackPoints; i++)
          TripTrackPoint(
            latitude: 21.17 + i * 0.001,
            longitude: 94.86,
            at: DateTime.utc(2026, 12, 30, 8, i),
          ),
      ],
    );

void main() {
  group('empty-push guard data check', () {
    test('empty account data is empty', () {
      expect(JourneyStore.isEmptyData(const AppUserData.empty()), isTrue);
      expect(
        JourneyStore.isEmptyData(
          const AppUserData(activeCityId: 'yangon', cities: {}),
        ),
        isTrue,
      );
    });

    test('profile, place, trip or post makes data non-empty', () {
      expect(
        JourneyStore.isEmptyData(
          const AppUserData(
            activeCityId: 'bagan',
            cities: {},
            profile: UserProfileData(displayName: 'Zaw'),
          ),
        ),
        isFalse,
      );
      expect(
        JourneyStore.isEmptyData(
          AppUserData(
            activeCityId: 'bagan',
            cities: {
              'bagan': journey(
                places: [
                  {'id': 'p1', 'mmName': 'Place'},
                ],
              ),
            },
          ),
        ),
        isFalse,
      );
      expect(
        JourneyStore.isEmptyData(
          AppUserData(
            activeCityId: 'bagan',
            cities: {
              'bagan': journey(tripLogs: [trip('t1')]),
            },
          ),
        ),
        isFalse,
      );
    });
  });

  group('corrupt file parsing', () {
    test('torn / non-journey content parses as null, never empty data', () {
      expect(JourneyStore.tryParseAppData(''), isNull);
      expect(JourneyStore.tryParseAppData('{"cities":'), isNull);
      expect(JourneyStore.tryParseAppData('[]'), isNull);
      expect(JourneyStore.tryParseAppData('{}'), isNull);
      expect(JourneyStore.tryParseAppData('{"unrelated": 1}'), isNull);
    });

    test('valid journey document parses', () {
      final data = AppUserData(
        activeCityId: 'bagan',
        cities: {
          'bagan': journey(visited: {'p1'}),
        },
      );
      final parsed = JourneyStore.tryParseAppData(jsonEncode(data.toJson()));
      expect(parsed, isNotNull);
      expect(parsed!.journeyFor('bagan').visitedPlaceIds, {'p1'});
    });
  });

  group('pull-first merge', () {
    test('empty local adopts server collections', () {
      final server = AppUserData(
        activeCityId: 'bagan',
        cities: {
          'bagan': journey(
            places: [
              {'id': 'p1', 'mmName': 'Server place'},
            ],
            tripLogs: [trip('t1')],
          ),
        },
        profile: const UserProfileData(displayName: 'Server Name'),
      );
      final merged = JourneyStore.mergeAppData(
        primary: const AppUserData.empty(),
        secondary: server,
      );
      expect(merged.journeyFor('bagan').customPlaces.single['id'], 'p1');
      expect(merged.journeyFor('bagan').tripLogs.single.id, 't1');
      expect(merged.profile.displayName, 'Server Name');
    });

    test('union keeps both sides, newer updatedAt wins a conflict', () {
      final local = AppUserData(
        activeCityId: 'bagan',
        cities: {
          'bagan': journey(
            places: [
              {
                'id': 'p1',
                'mmName': 'Local newer',
                'updatedAt': '2026-12-30T10:00:00Z',
              },
              {'id': 'p2', 'mmName': 'Local only'},
            ],
            notes: {'p1': 'local note'},
            tripLogs: [trip('t1', trackPoints: 3)],
          ),
        },
      );
      final server = AppUserData(
        activeCityId: 'bagan',
        cities: {
          'bagan': journey(
            places: [
              {
                'id': 'p1',
                'mmName': 'Server older',
                'updatedAt': '2026-12-29T10:00:00Z',
              },
              {'id': 'p3', 'mmName': 'Server only'},
            ],
            routes: [
              {'id': 'r1', 'name': 'Server route'},
            ],
            tripLogs: [
              trip('t1', trackPoints: 1, serverTripId: 'srv-1'),
              trip('t2'),
            ],
          ),
        },
      );
      final merged = JourneyStore.mergeAppData(
        primary: local,
        secondary: server,
      );
      final bagan = merged.journeyFor('bagan');
      expect(
        bagan.customPlaces.map((place) => place['id']),
        containsAll(['p1', 'p2', 'p3']),
      );
      expect(
        bagan.customPlaces.firstWhere((place) => place['id'] == 'p1')['mmName'],
        'Local newer',
      );
      expect(bagan.customRoutes.single['id'], 'r1');
      expect(bagan.notes['p1'], 'local note');
      expect(bagan.tripLogs.map((log) => log.id), containsAll(['t1', 't2']));
      final t1 = bagan.tripLogs.firstWhere((log) => log.id == 't1');
      expect(t1.track.length, 3);
      expect(t1.serverTripId, 'srv-1');
    });

    test('newer stamped removal wins, newer stamped mark wins', () {
      final local = AppUserData(
        activeCityId: 'bagan',
        cities: {
          'bagan': journey(
            favorites: {'keep', 'removed-on-server'},
            stamps: {
              'keep|WANT_TO_GO': '2026-12-30T10:00:00Z',
              'removed-on-server|WANT_TO_GO': '2026-12-28T10:00:00Z',
            },
          ),
        },
      );
      final server = AppUserData(
        activeCityId: 'bagan',
        cities: {
          'bagan': journey(
            favorites: const {},
            stamps: {
              'keep|WANT_TO_GO': '2026-12-29T10:00:00Z',
              'removed-on-server|WANT_TO_GO': '2026-12-30T10:00:00Z',
            },
          ),
        },
      );
      final merged = JourneyStore.mergeAppData(
        primary: local,
        secondary: server,
      );
      expect(merged.journeyFor('bagan').favoritePlaceIds, {'keep'});
    });

    test('posts union by id without duplicates', () {
      TravelPost post(String id) => TravelPost(
        id: id,
        title: 'Post $id',
        visibility: PostVisibility.private,
        createdAt: DateTime.utc(2026, 12, 30),
        mode: TransportMode.car,
      );
      final merged = JourneyStore.mergeAppData(
        primary: AppUserData(
          activeCityId: 'bagan',
          cities: const {},
          posts: [post('a')],
        ),
        secondary: AppUserData(
          activeCityId: 'bagan',
          cities: const {},
          posts: [post('a'), post('b')],
        ),
      );
      expect(merged.posts.map((item) => item.id), ['a', 'b']);
    });
  });

  group('atomic write and quarantine', () {
    test('atomic write replaces content and leaves no temp file', () async {
      final dir = await Directory.systemTemp.createTemp('journey-store-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/data.json');
      await JourneyStore.writeFileAtomically(file, '{"v":1}');
      await JourneyStore.writeFileAtomically(file, '{"v":2}');
      expect(await file.readAsString(), '{"v":2}');
      final leftovers = await dir
          .list()
          .where((entity) => entity.path.contains('.tmp.'))
          .toList();
      expect(leftovers, isEmpty);
    });

    test('quarantine moves corrupt bytes aside instead of deleting', () async {
      final dir = await Directory.systemTemp.createTemp('journey-store-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/data.json');
      await file.writeAsString('{"cities": torn');
      final quarantined = await JourneyStore.quarantineCorruptFile(file);
      expect(quarantined, isNotNull);
      expect(await file.exists(), isFalse);
      expect(await File(quarantined!).readAsString(), '{"cities": torn');
    });
  });

  group('server version handling', () {
    test('parses int and string versions, tolerates absence', () {
      expect(JourneySync.parseServerVersion(7), 7);
      expect(JourneySync.parseServerVersion('8'), 8);
      expect(JourneySync.parseServerVersion(null), isNull);
      expect(JourneySync.parseServerVersion('v9'), isNull);
    });

    test('409 exception carries conflict details', () {
      final error = ApiException(
        'conflict',
        statusCode: 409,
        details: {'version': 3},
      );
      expect(error.isConflict, isTrue);
      expect(error.details?['version'], 3);
    });
  });
}
