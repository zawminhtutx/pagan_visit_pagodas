import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/trip_moment_sync.dart';

TravelPost clip({
  String authorId = 'other',
  PostVisibility visibility = PostVisibility.public,
  PostVisibility? tripVisibility,
}) => TravelPost(
  id: 'clip:c1',
  title: 'Bagan loop',
  visibility: visibility,
  createdAt: DateTime(2026, 12, 28),
  mode: TransportMode.bicycle,
  authorId: authorId,
  fromServer: true,
  feedType: 'clip',
  clipId: 'c1',
  clipKind: 'trip_replay',
  clipTripId: 't1',
  clipTripVisibility: tripVisibility,
);

TripLog log({
  String id = 'l1',
  TripStatus status = TripStatus.completed,
  double meters = 5000,
  TransportMode mode = TransportMode.walk,
  String endPlaceName = '',
}) => TripLog(
  id: id,
  routeId: '',
  routeName: 'Trip $id',
  mode: mode,
  endPlaceName: endPlaceName,
  startedAt: DateTime(2026, 12, 1, 8),
  endedAt: DateTime(2026, 12, 1, 9),
  status: status,
  distanceMeters: meters,
);

void main() {
  group('clip parsing', () {
    test('flat trip_replay item keeps clip and trip ids apart', () {
      final post = TravelPost.fromFeedItem({
        'id': 'c9',
        'type': 'clip',
        'kind': 'trip_replay',
        'tripId': 't9',
        'title': 'Sunrise ride',
        'visibility': 'PUBLIC',
        'tripVisibility': 'PRIVATE',
        'user': {'id': 'u1', 'name': 'Aye'},
        'trackPoints': [
          {'latitude': 21.17, 'longitude': 94.86, 'recordedAt': '2026-12-28T01:00:00Z'},
          {'latitude': 21.18, 'longitude': 94.87, 'recordedAt': '2026-12-28T01:10:00Z'},
        ],
      });
      expect(post.isTripReplayClip, isTrue);
      expect(post.id, 'clip:c9');
      expect(post.clipId, 'c9');
      expect(post.clipTripId, 't9');
      expect(post.serverTripId, 't9');
      expect(post.effectiveVisibility, PostVisibility.private);
      expect(post.path.first.recordedAt, isNotNull);
    });

    test('nested trip supplies title, visibility and track', () {
      final post = TravelPost.fromClipJson({
        'id': 'c2',
        'kind': 'trip_replay',
        'trip': {
          'id': 't2',
          'title': 'Nested trip',
          'visibility': 'FRIENDS',
          'distanceM': 12000,
          'startedAt': '2026-12-20T02:00:00Z',
          'endedAt': '2026-12-20T03:00:00Z',
        },
        'user': {'id': 'u2', 'name': 'Ko'},
      });
      expect(post.title, 'Nested trip');
      expect(post.clipTripId, 't2');
      expect(post.effectiveVisibility, PostVisibility.friends);
      expect(post.distanceMeters, 12000);
      expect(post.tripStartedAt, isNotNull);
    });
  });

  group('clip visibility guard', () {
    test('private clip of another user is never shown', () {
      final post = clip(visibility: PostVisibility.private);
      expect(
        clipVisibleTo(post, viewerId: 'me', friendsScope: true),
        isFalse,
      );
      expect(
        clipVisibleTo(post, viewerId: 'other', friendsScope: false),
        isTrue,
      );
    });

    test('public clip of a private trip is hidden from others', () {
      final post = clip(tripVisibility: PostVisibility.private);
      expect(
        clipVisibleTo(post, viewerId: 'me', friendsScope: true),
        isFalse,
      );
    });

    test('friends clip only renders in friends scope for others', () {
      final post = clip(visibility: PostVisibility.friends);
      expect(
        clipVisibleTo(post, viewerId: 'me', friendsScope: false),
        isFalse,
      );
      expect(
        clipVisibleTo(post, viewerId: 'me', friendsScope: true),
        isTrue,
      );
    });

    test('notice only for public/friends', () {
      expect(clipNoticeForVisibility('PUBLIC'), isTrue);
      expect(clipNoticeForVisibility('FRIENDS'), isTrue);
      expect(clipNoticeForVisibility('PRIVATE'), isFalse);
      expect(clipNoticeForVisibility(''), isFalse);
    });
  });

  group('replay log from clip', () {
    test('server track and moments are used as-is, sorted', () {
      final start = DateTime(2026, 12, 28, 7);
      final built = replayLogFromClip(
        clip(),
        track: [
          TripTrackPoint(
            latitude: 21.18,
            longitude: 94.87,
            at: start.add(const Duration(minutes: 10)),
          ),
          TripTrackPoint(latitude: 21.17, longitude: 94.86, at: start),
        ],
        moments: [
          TripMedia(
            id: 'm1',
            kind: TripMediaKind.photo,
            relativePath: '',
            capturedAt: start.add(const Duration(minutes: 5)),
            remoteUrl: 'https://example.com/a.jpg',
            syncPending: false,
          ),
        ],
      );
      expect(built.track.first.at, start);
      expect(built.media.single.remoteUrl, contains('a.jpg'));
      expect(built.serverTripId, 't1');
      expect(built.status, TripStatus.completed);
    });

    test('embedded path spreads timestamps across the trip', () {
      final post = TravelPost.fromClipJson({
        'id': 'c3',
        'kind': 'trip_replay',
        'tripId': 't3',
        'title': 'Path only',
        'visibility': 'PUBLIC',
        'durationSec': 600,
        'startedAt': '2026-12-28T01:00:00Z',
        'trackPoints': [
          {'lat': 21.17, 'lng': 94.86},
          {'lat': 21.18, 'lng': 94.87},
          {'lat': 21.19, 'lng': 94.88},
        ],
        'media': [
          {'id': 'm9', 'url': 'https://example.com/b.jpg', 'type': 'IMAGE'},
        ],
      });
      final built = replayLogFromClip(post);
      expect(built.track, hasLength(3));
      expect(
        built.track.last.at.difference(built.track.first.at),
        const Duration(minutes: 10),
      );
      expect(built.media.single.capturedAt.isAfter(built.startedAt), isTrue);
    });

    test('untimestamped server track spreads across the trip', () {
      final epoch = DateTime.fromMillisecondsSinceEpoch(0);
      final built = replayLogFromClip(
        clip(),
        track: [
          TripTrackPoint(latitude: 21.17, longitude: 94.86, at: epoch),
          TripTrackPoint(latitude: 21.18, longitude: 94.87, at: epoch),
          TripTrackPoint(latitude: 21.19, longitude: 94.88, at: epoch),
        ],
      );
      expect(built.track.first.latitude, 21.17);
      expect(built.track.last.at.isAfter(built.track.first.at), isTrue);
      expect(built.track.first.at.year, greaterThan(2000));
    });
  });

  group('track sync flag', () {
    test('authoritative clear wins, stale copy keeps the queue', () {
      final queued = log().copyWith(trackSyncPending: true);
      final cleared = log().copyWith(trackSyncPending: false);
      expect(
        cleared.preserveSyncFieldsFrom(queued).trackSyncPending,
        isTrue,
      );
      expect(
        cleared
            .preserveSyncFieldsFrom(queued, trackSyncAuthoritative: true)
            .trackSyncPending,
        isFalse,
      );
    });
  });

  group('travel stats', () {
    test('parses the documented shape and aliases', () {
      final stats = TravelStats.fromServerJson({
        'totalKm': 123.4,
        'citiesVisited': 5,
        'countriesVisited': 2,
        'tripCount': 9,
      })!;
      expect(stats.totalKm, 123.4);
      expect(stats.citiesVisited, 5);
      expect(stats.fromServer, isTrue);

      final wrapped = TravelStats.fromServerJson({
        'stats': {'distanceM': 50000, 'cities': ['a', 'b'], 'trips': '3'},
      })!;
      expect(wrapped.totalKm, 50);
      expect(wrapped.citiesVisited, 2);
      expect(wrapped.tripCount, 3);

      expect(TravelStats.fromServerJson(const {}), isNull);
    });

    test('local fallback counts completed trips, cities, countries', () {
      final stats = TravelStats.fromLocal(
        logsByCity: {
          'bagan': [log(id: 'a', meters: 10000), log(id: 'b', meters: 5000)],
          'yangon': [
            log(id: 'c', meters: 2000),
            log(id: 'd', status: TripStatus.cancelled, meters: 99999),
            log(id: 'e', status: TripStatus.tracking, meters: 99999),
          ],
          'bangkok': const [],
        },
        countryOf: (city) => city == 'bangkok' ? 'thailand' : 'myanmar',
        visitedCityIds: const {'bangkok'},
      );
      expect(stats.tripCount, 3);
      expect(stats.totalKm, 17);
      expect(stats.citiesVisited, 3);
      expect(stats.countriesVisited, 2);
    });

    test('breakdown groups km and places by transport type', () {
      final stats = TravelStats.fromLocal(
        logsByCity: {
          'yangon': [
            log(id: 'a', meters: 10000, mode: TransportMode.bus, endPlaceName: 'Bago'),
            log(id: 'b', meters: 5000, mode: TransportMode.bus, endPlaceName: 'bago'),
            log(id: 'c', meters: 3000, mode: TransportMode.train, endPlaceName: 'Mandalay'),
            log(id: 'd', meters: 99999, mode: TransportMode.plane, status: TripStatus.cancelled),
          ],
        },
        countryOf: (_) => 'myanmar',
      );
      expect(stats.byTransport.length, 2);
      expect(stats.byTransport.first.mode, TransportMode.bus);
      expect(stats.byTransport.first.totalKm, 15);
      expect(stats.byTransport.first.tripCount, 2);
      expect(stats.byTransport.first.placesReached, 1);
      expect(stats.byTransport.last.mode, TransportMode.train);
      expect(stats.byTransport.last.placesReached, 1);

      final server = TravelStats.fromServerJson({
        'totalKm': 18,
        'byMode': [
          {'mode': 'BUS', 'totalKm': 15, 'tripCount': 2, 'placesReached': 1},
          {'mode': 'TRAIN', 'distanceM': 3000, 'tripCount': 1, 'placesReached': 1},
          {'mode': 'SPACESHIP', 'totalKm': 1, 'tripCount': 1},
        ],
      })!;
      expect(server.byTransport.length, 2);
      expect(server.byTransport.last.mode, TransportMode.train);
      expect(server.byTransport.last.totalKm, 3);
    });

    test('partial server stats are filled from local', () {
      const server = TravelStats(totalKm: 100, fromServer: true);
      const local = TravelStats(
        totalKm: 80,
        citiesVisited: 4,
        countriesVisited: 1,
        tripCount: 7,
      );
      final merged = server.mergedWithLocal(local);
      expect(merged.totalKm, 100);
      expect(merged.citiesVisited, 4);
      expect(merged.tripCount, 7);
    });
  });

  group('moment pending deletes', () {
    test('tombstoned server moments are filtered from merges', () {
      TripMedia moment(String id, String serverId) => TripMedia(
        id: id,
        kind: TripMediaKind.photo,
        relativePath: '',
        capturedAt: DateTime(2026, 12, 28),
        serverId: serverId,
        syncPending: false,
      );
      final kept = TripMomentSync.withoutPendingDeletes(
        [moment('a', 's1'), moment('b', 's2')],
        {'s1'},
      );
      expect(kept.single.id, 'b');
    });
  });

  group('track point server shape', () {
    test('upload json carries coordinates and timestamps', () {
      final point = TripTrackPoint(
        latitude: 21.17,
        longitude: 94.86,
        at: DateTime.utc(2026, 12, 28, 1),
      );
      final json = point.toServerJson();
      expect(json['latitude'], 21.17);
      expect(json['recordedAt'], '2026-12-28T01:00:00.000Z');
      final parsed = TripTrackPoint.fromJson({
        'latitude': 21.17,
        'longitude': 94.86,
        'recordedAt': '2026-12-28T01:00:00Z',
      });
      expect(parsed.isValid, isTrue);
      expect(parsed.at.toUtc().hour, 1);
    });
  });
}
