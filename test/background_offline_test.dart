import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  group('adaptive GPS profiles', () {
    test('paused trip samples cheaply, whatever the speed', () {
      expect(
        TripTrackingPolicy.profileFor(
          status: TripStatus.paused,
          mode: TransportMode.car,
          speedMps: 10,
        ),
        GpsProfile.paused,
      );
      final sampling = TripTrackingPolicy.samplingFor(GpsProfile.paused);
      expect(sampling.distanceFilterMeters, 50);
      expect(sampling.interval, const Duration(seconds: 30));
      expect(sampling.accuracy, LocationAccuracy.medium);
    });

    test('walking pace stays dense, vehicle pace relaxes', () {
      expect(
        TripTrackingPolicy.profileFor(
          status: TripStatus.tracking,
          mode: TransportMode.walk,
          speedMps: 1.4,
        ),
        GpsProfile.slow,
      );
      expect(
        TripTrackingPolicy.profileFor(
          status: TripStatus.tracking,
          mode: TransportMode.car,
          speedMps: 12,
        ),
        GpsProfile.moving,
      );
      expect(
        TripTrackingPolicy.samplingFor(GpsProfile.slow)
            .distanceFilterMeters,
        5,
      );
      expect(
        TripTrackingPolicy.samplingFor(GpsProfile.moving)
            .distanceFilterMeters,
        10,
      );
    });

    test('still for a minute while tracking goes stationary', () {
      expect(
        TripTrackingPolicy.profileFor(
          status: TripStatus.tracking,
          mode: TransportMode.car,
          speedMps: 0,
          stillFor: const Duration(seconds: 30),
        ),
        GpsProfile.slow,
      );
      expect(
        TripTrackingPolicy.profileFor(
          status: TripStatus.tracking,
          mode: TransportMode.car,
          speedMps: 0,
          stillFor: const Duration(seconds: 90),
        ),
        GpsProfile.stationary,
      );
    });

    test('hysteresis holds jitter, pause/resume switches at once', () {
      final t0 = DateTime.utc(2026, 12, 28, 9);
      expect(
        TripTrackingPolicy.shouldSwitch(
          current: GpsProfile.slow,
          next: GpsProfile.moving,
          lastSwitchAt: t0,
          now: t0.add(const Duration(seconds: 5)),
        ),
        isFalse,
      );
      expect(
        TripTrackingPolicy.shouldSwitch(
          current: GpsProfile.slow,
          next: GpsProfile.moving,
          lastSwitchAt: t0,
          now: t0.add(const Duration(seconds: 25)),
        ),
        isTrue,
      );
      expect(
        TripTrackingPolicy.shouldSwitch(
          current: GpsProfile.moving,
          next: GpsProfile.paused,
          lastSwitchAt: t0,
          now: t0,
        ),
        isTrue,
      );
      expect(
        TripTrackingPolicy.shouldSwitch(
          current: GpsProfile.stationary,
          next: GpsProfile.slow,
          lastSwitchAt: t0,
          now: t0,
        ),
        isTrue,
      );
    });

    test('permission mapping keeps while-in-use as degraded', () {
      expect(
        backgroundAccessFor(LocationPermission.always),
        BackgroundLocationAccess.always,
      );
      expect(
        backgroundAccessFor(LocationPermission.whileInUse),
        BackgroundLocationAccess.whileInUse,
      );
      expect(
        backgroundAccessFor(LocationPermission.deniedForever),
        BackgroundLocationAccess.denied,
      );
    });
  });

  group('offline media queue', () {
    test('backoff doubles from 30 s to a 30 min cap', () {
      expect(TripMomentSync.backoffForAttempt(1), const Duration(seconds: 30));
      expect(TripMomentSync.backoffForAttempt(2), const Duration(minutes: 1));
      expect(TripMomentSync.backoffForAttempt(3), const Duration(minutes: 2));
      expect(
        TripMomentSync.backoffForAttempt(7),
        const Duration(minutes: 30),
      );
      expect(
        TripMomentSync.backoffForAttempt(99),
        const Duration(minutes: 30),
      );
    });

    test('transient vs permanent HTTP failures', () {
      expect(TripMomentSync.isTransientStatus(null), isTrue);
      expect(TripMomentSync.isTransientStatus(401), isTrue);
      expect(TripMomentSync.isTransientStatus(429), isTrue);
      expect(TripMomentSync.isTransientStatus(503), isTrue);
      expect(TripMomentSync.isTransientStatus(400), isFalse);
      expect(TripMomentSync.isTransientStatus(403), isFalse);
      expect(TripMomentSync.isTransientStatus(413), isFalse);
      expect(
        TripMomentSync.errorCodeFor(ApiException('x', statusCode: 413)),
        'http413',
      );
      expect(
        TripMomentSync.errorCodeFor(ApiException('x', statusCode: 429)),
        'rateLimited',
      );
      expect(TripMomentSync.errorCodeFor(ApiException('x')), 'network');
    });

    test('queue bookkeeping round-trips through JSON (app restart)', () {
      final retryAt = DateTime.utc(2026, 12, 28, 10, 30);
      final moment = TripMedia(
        id: 'media-1',
        kind: TripMediaKind.video,
        relativePath: 'trip-1/a.mp4',
        capturedAt: DateTime.utc(2026, 12, 28, 9),
        syncAttempts: 3,
        syncNextRetryAt: retryAt,
        syncError: 'network',
        sizeBytes: 1234567,
      );
      final restored = TripMedia.fromJson(moment.toJson());
      expect(restored.syncPending, isTrue);
      expect(restored.syncAttempts, 3);
      expect(restored.syncNextRetryAt, retryAt.toLocal());
      expect(restored.syncError, 'network');
      expect(restored.sizeBytes, 1234567);
      expect(restored.isSyncBlocked, isFalse);
    });

    test('blocked states are recognised, transient ones are not', () {
      TripMedia withError(String error) => TripMedia(
        id: 'm',
        kind: TripMediaKind.photo,
        relativePath: 'trip-1/a.jpg',
        capturedAt: DateTime.utc(2026, 12, 28),
        syncError: error,
      );
      expect(withError('tooLarge').isSyncBlocked, isTrue);
      expect(withError('missingFile').isSyncBlocked, isTrue);
      expect(withError('http403').isSyncBlocked, isTrue);
      expect(withError('network').isSyncBlocked, isFalse);
      expect(withError('auth').isSyncBlocked, isFalse);
      expect(withError('').isSyncBlocked, isFalse);
    });

    test('old saved media defaults to queued with no attempts', () {
      final restored = TripMedia.fromJson({
        'id': 'old',
        'kind': 'photo',
        'relativePath': 'trip-1/a.jpg',
        'capturedAt': '2026-12-27T09:00:00Z',
      });
      expect(restored.syncPending, isTrue);
      expect(restored.syncAttempts, 0);
      expect(restored.syncNextRetryAt, isNull);
    });

    test('server merge clears queue state (idempotent clientId)', () {
      final local = TripMedia(
        id: 'media-1',
        kind: TripMediaKind.photo,
        relativePath: 'trip-1/a.jpg',
        capturedAt: DateTime.utc(2026, 12, 28, 9),
        syncAttempts: 2,
        syncError: 'server',
      );
      final server = TripMedia.fromServerJson({
        'id': 'srv-1',
        'clientId': 'media-1',
        'type': 'photo',
        'url': 'https://example.com/a.jpg',
        'capturedAt': '2026-12-28T09:00:00Z',
      });
      final merged = TripMomentSync.mergeMoments([local], [server]);
      expect(merged, hasLength(1));
      expect(merged.single.id, 'media-1');
      expect(merged.single.serverId, 'srv-1');
      expect(merged.single.syncPending, isFalse);
      expect(merged.single.syncAttempts, 0);
      expect(merged.single.syncError, '');
      expect(merged.single.relativePath, 'trip-1/a.jpg');
    });

    test('pending counts drive the badges', () {
      final log = TripLog(
        id: 'trip-1',
        routeId: 'here-trip-1',
        routeName: 'Yangon trip',
        mode: TransportMode.walk,
        startedAt: DateTime.utc(2026, 12, 28, 9),
        status: TripStatus.tracking,
        media: [
          TripMedia(
            id: 'a',
            kind: TripMediaKind.photo,
            relativePath: 'trip-1/a.jpg',
            capturedAt: DateTime.utc(2026, 12, 28, 9),
          ),
          TripMedia(
            id: 'b',
            kind: TripMediaKind.video,
            relativePath: 'trip-1/b.mp4',
            capturedAt: DateTime.utc(2026, 12, 28, 9, 5),
            syncError: 'tooLarge',
          ),
          TripMedia(
            id: 'c',
            kind: TripMediaKind.photo,
            relativePath: 'trip-1/c.jpg',
            capturedAt: DateTime.utc(2026, 12, 28, 9, 10),
            syncPending: false,
            serverId: 'srv-c',
          ),
        ],
      );
      expect(log.pendingMediaCount, 2);
      expect(log.blockedMediaCount, 1);
    });
  });
}
