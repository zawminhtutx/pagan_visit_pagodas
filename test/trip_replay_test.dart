import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/services/trip_moment_sync.dart';
import 'package:bagan_pilgrimage/services/trip_replay.dart';

TripLog _log({
  List<TripTrackPoint> track = const [],
  List<TripMedia> media = const [],
  DateTime? startedAt,
  DateTime? endedAt,
}) {
  final start = startedAt ?? DateTime(2026, 12, 28, 9);
  return TripLog(
    id: 'trip-1',
    routeId: 'here-trip-1',
    routeName: 'Test trip',
    mode: TransportMode.bicycle,
    startedAt: start,
    endedAt: endedAt ?? start.add(const Duration(hours: 1)),
    status: TripStatus.completed,
    origin: TripOrigin.here,
    track: track,
    media: media,
    serverTripId: 'server-1',
    syncState: TripSyncState.synced,
  );
}

TripTrackPoint _point(double lat, double lng, int minutes) =>
    TripTrackPoint(
      latitude: lat,
      longitude: lng,
      at: DateTime(2026, 12, 28, 9).add(Duration(minutes: minutes)),
    );

TripMedia _moment(
  String id,
  int minutes, {
  TripMediaKind kind = TripMediaKind.photo,
  int? durationSec,
  String relativePath = 'trip-1/a.jpg',
  String remoteUrl = '',
  String serverId = '',
  bool syncPending = true,
}) => TripMedia(
  id: id,
  kind: kind,
  relativePath: relativePath,
  capturedAt: DateTime(2026, 12, 28, 9).add(Duration(minutes: minutes)),
  latitude: 21.17,
  longitude: 94.86,
  durationSec: durationSec,
  remoteUrl: remoteUrl,
  serverId: serverId,
  syncPending: syncPending,
);

void main() {
  group('TripReplayTimeline position', () {
    final timeline = TripReplayTimeline(
      log: _log(
        track: [_point(21.0, 94.0, 0), _point(21.1, 94.1, 30), _point(21.3, 94.3, 60)],
      ),
    );

    test('interpolates by timestamp between track points', () {
      // 15 minutes into a 60-minute trip: halfway to the 30-min point.
      final at = timeline.positionAt(0.25)!;
      expect(at.latitude, closeTo(21.05, 0.0001));
      expect(at.longitude, closeTo(94.05, 0.0001));
      // 45 minutes: halfway between the 30- and 60-minute points.
      final later = timeline.positionAt(0.75)!;
      expect(later.latitude, closeTo(21.2, 0.0001));
    });

    test('clamps before first and after last point', () {
      expect(timeline.positionAt(0)!.latitude, 21.0);
      expect(timeline.positionAt(1)!.latitude, 21.3);
      expect(timeline.positionAt(-1)!.latitude, 21.0);
      expect(timeline.positionAt(2)!.latitude, 21.3);
    });

    test('travelled points end at the marker', () {
      final travelled = timeline.travelledPoints(0.25);
      expect(travelled.length, 2);
      expect(travelled.last.latitude, closeTo(21.05, 0.0001));
    });

    test('no track means no marker but moments still frame', () {
      final noTrack = TripReplayTimeline(log: _log(media: [_moment('m1', 10)]));
      expect(noTrack.hasRoute, isFalse);
      expect(noTrack.positionAt(0.5), isNull);
      expect(noTrack.isEmpty, isFalse);
      expect(noTrack.framingPoints, isNotEmpty);
    });

    test('empty trip is empty', () {
      final empty = TripReplayTimeline(log: _log());
      expect(empty.isEmpty, isTrue);
      expect(empty.momentsCrossed(-1, 1), isEmpty);
    });
  });

  group('moment triggering', () {
    final timeline = TripReplayTimeline(
      log: _log(
        track: [_point(21.0, 94.0, 0), _point(21.3, 94.3, 60)],
        media: [_moment('early', 0), _moment('mid', 30), _moment('late', 90)],
      ),
    );

    test('moment at trip start triggers from armed -1', () {
      final crossed = timeline.momentsCrossed(-1, 0.01);
      expect(crossed.map((m) => m.id), ['early']);
    });

    test('crossing is (from, to] and forward only', () {
      // Span widens to 90 minutes for the late moment, so the
      // 30-minute moment sits at progress 1/3.
      expect(
        timeline.momentsCrossed(0.3, 0.34).map((m) => m.id),
        ['mid'],
      );
      // Already passed: scrubbing back does not re-trigger by itself.
      expect(timeline.momentsCrossed(0.34, 0.3), isEmpty);
      expect(timeline.momentsCrossed(0.34, 0.6), isEmpty);
    });

    test('moment after trip end clamps to the end and still shows', () {
      // Span widens to include the 90-minute moment.
      expect(timeline.progressForMoment(_moment('late', 90)), 1);
      expect(
        timeline.momentsCrossed(0.9, 1).map((m) => m.id),
        ['late'],
      );
    });

    test('same-timestamp moments spread evenly without track times', () {
      final at = DateTime(2026, 12, 28, 9);
      final flat = TripReplayTimeline(
        log: _log(
          startedAt: at,
          endedAt: at,
          media: [_moment('a', 0), _moment('b', 0), _moment('c', 0)],
        ),
      );
      expect(flat.progressForMoment(flat.moments[0]), 0);
      expect(flat.progressForMoment(flat.moments[1]), 0.5);
      expect(flat.progressForMoment(flat.moments[2]), 1);
    });
  });

  group('moment display duration', () {
    test('photo holds a few seconds', () {
      expect(
        TripReplayTimeline.displayDurationFor(_moment('p', 0)),
        const Duration(milliseconds: 3500),
      );
    });

    test('video uses its length capped at 20 seconds', () {
      expect(
        TripReplayTimeline.displayDurationFor(
          _moment('v', 0, kind: TripMediaKind.video, durationSec: 8),
        ),
        const Duration(seconds: 8),
      );
      expect(
        TripReplayTimeline.displayDurationFor(
          _moment('v', 0, kind: TripMediaKind.video, durationSec: 300),
        ),
        const Duration(seconds: 20),
      );
      expect(
        TripReplayTimeline.displayDurationFor(
          _moment('v', 0, kind: TripMediaKind.video),
        ),
        const Duration(seconds: 20),
      );
    });
  });

  group('TripMedia server contract', () {
    test('fromServerJson keeps clientId as local id', () {
      final moment = TripMedia.fromServerJson({
        'id': 'srv-9',
        'clientId': 'media-123',
        'type': 'video',
        'url': 'https://example.com/v.mp4',
        'capturedAt': '2026-12-28T03:30:00.000Z',
        'lat': 21.17,
        'lng': 94.86,
        'caption': 'Sunrise',
        'durationSec': 42,
      });
      expect(moment.id, 'media-123');
      expect(moment.serverId, 'srv-9');
      expect(moment.isVideo, isTrue);
      expect(moment.remoteUrl, 'https://example.com/v.mp4');
      expect(moment.caption, 'Sunrise');
      expect(moment.durationSec, 42);
      expect(moment.syncPending, isFalse);
      expect(moment.hasLocation, isTrue);
    });

    test('toServerFields sends contract field names', () {
      final fields = _moment(
        'media-1',
        5,
        kind: TripMediaKind.video,
        durationSec: 12,
      ).toServerFields();
      expect(fields['clientId'], 'media-1');
      expect(fields['type'], 'video');
      expect(fields['lat'], '21.17');
      expect(fields['lng'], '94.86');
      expect(fields['durationSec'], '12');
      expect(fields['capturedAt'], contains('T'));
    });

    test('local json round-trips new fields, old json defaults queued', () {
      final moment = _moment(
        'media-1',
        5,
        remoteUrl: 'https://example.com/a.jpg',
        serverId: 'srv-1',
        syncPending: false,
      );
      final restored = TripMedia.fromJson(moment.toJson());
      expect(restored.serverId, 'srv-1');
      expect(restored.remoteUrl, 'https://example.com/a.jpg');
      expect(restored.syncPending, isFalse);

      final legacy = TripMedia.fromJson({
        'id': 'old',
        'kind': 'photo',
        'relativePath': 'trip-1/old.jpg',
        'capturedAt': '2026-12-28T09:00:00.000Z',
        'latitude': 21.0,
        'longitude': 94.0,
      });
      expect(legacy.syncPending, isTrue);
      expect(legacy.caption, '');
    });
  });

  group('mergeMoments', () {
    test('server copy fills id/url without losing local file', () {
      final local = [_moment('media-1', 5)];
      final server = [
        TripMedia.fromServerJson({
          'id': 'srv-1',
          'clientId': 'media-1',
          'type': 'photo',
          'url': 'https://example.com/a.jpg',
          'capturedAt': '2026-12-28T09:05:00.000',
          'lat': 21.17,
          'lng': 94.86,
        }),
      ];
      final merged = TripMomentSync.mergeMoments(local, server);
      expect(merged.length, 1);
      expect(merged.single.relativePath, 'trip-1/a.jpg');
      expect(merged.single.serverId, 'srv-1');
      expect(merged.single.syncPending, isFalse);
    });

    test('server-only moments are added, sorted by capture time', () {
      final local = [_moment('media-2', 30)];
      final server = [
        TripMedia.fromServerJson({
          'id': 'srv-1',
          'clientId': 'media-1',
          'type': 'photo',
          'url': 'https://example.com/a.jpg',
          'capturedAt': '2026-12-28T09:05:00.000',
        }),
      ];
      final merged = TripMomentSync.mergeMoments(local, server);
      expect(merged.map((m) => m.id), ['media-1', 'media-2']);
      expect(merged.first.relativePath, '');
    });
  });

  test('stale log copy does not revert moment sync flags', () {
    final synced = _log(
      media: [
        _moment(
          'media-1',
          5,
          remoteUrl: 'https://example.com/a.jpg',
          serverId: 'srv-1',
          syncPending: false,
        ),
      ],
    );
    final stale = _log(media: [_moment('media-1', 5)]);
    final preserved = stale.preserveSyncFieldsFrom(synced);
    expect(preserved.media.single.serverId, 'srv-1');
    expect(preserved.media.single.syncPending, isFalse);
    // A moment deleted from the stale copy is not resurrected.
    final deleted = _log().preserveSyncFieldsFrom(synced);
    expect(deleted.media, isEmpty);
  });
}
