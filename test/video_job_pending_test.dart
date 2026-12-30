import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/trip_video_job.dart';

void main() {
  group('pending create-video request', () {
    test('round-trips through JSON for the local DB queue', () {
      final request = PendingVideoRequest(
        tripId: 'trip-1',
        localTripId: 'local-1',
        style: 'premium',
        title: 'Bagan morning',
        queuedAt: DateTime.utc(2026, 12, 30, 10),
      );
      final restored = PendingVideoRequest.fromJson(request.toJson());
      expect(restored.tripId, 'trip-1');
      expect(restored.localTripId, 'local-1');
      expect(restored.style, 'premium');
      expect(restored.title, 'Bagan morning');
      expect(restored.queuedAt, DateTime.utc(2026, 12, 30, 10));
      expect(restored.key, 'srv:trip-1');
    });

    test('unknown style falls back to standard', () {
      final restored = PendingVideoRequest.fromJson({
        'tripId': '',
        'localTripId': 'local-9',
        'style': 'cinematic',
      });
      expect(restored.style, 'standard');
      expect(restored.key, 'loc:local-9');
    });

    test('matches by server id or by local id', () {
      const request = PendingVideoRequest(
        tripId: '',
        localTripId: 'local-1',
        style: 'standard',
      );
      expect(request.matches(localTripId: 'local-1'), isTrue);
      expect(request.matches(localTripId: 'local-2'), isFalse);
      expect(request.matches(serverTripId: 'trip-1'), isFalse);
    });

    test('upsert keeps one pending request per trip, newest style wins', () {
      var pending = PendingVideoRequests.upsert(const [], const PendingVideoRequest(
        tripId: 'trip-1',
        localTripId: 'local-1',
        style: 'standard',
      ));
      pending = PendingVideoRequests.upsert(pending, const PendingVideoRequest(
        tripId: 'trip-2',
        localTripId: 'local-2',
        style: 'standard',
      ));
      // Same trip again (matched by local id) with Premium: replace,
      // do not queue a second render for the same trip.
      pending = PendingVideoRequests.upsert(pending, const PendingVideoRequest(
        tripId: '',
        localTripId: 'local-1',
        style: 'premium',
      ));
      expect(pending, hasLength(2));
      expect(
        PendingVideoRequests.forTrip(pending, localTripId: 'local-1')?.style,
        'premium',
      );
      expect(
        PendingVideoRequests.forTrip(pending, serverTripId: 'trip-2'),
        isNotNull,
      );
    });

    test('remove clears only the sent trip', () {
      const pending = [
        PendingVideoRequest(
          tripId: 'trip-1',
          localTripId: 'local-1',
          style: 'standard',
        ),
        PendingVideoRequest(
          tripId: 'trip-2',
          localTripId: 'local-2',
          style: 'premium',
        ),
      ];
      final next = PendingVideoRequests.remove(
        pending,
        serverTripId: 'trip-1',
        localTripId: 'local-1',
      );
      expect(next, hasLength(1));
      expect(next.single.tripId, 'trip-2');
    });
  });

  group('trip video job', () {
    test('parses the contract job and status helpers', () {
      final job = TripVideoJob.fromJson({
        'id': 'job-1',
        'tripId': 'trip-1',
        'status': 'rendering',
        'style': 'premium',
        'quality': '1080p',
        'watermark': false,
        'videoUrl': null,
        'error': null,
        'createdAt': '2026-12-30T10:00:00Z',
        'updatedAt': '2026-12-30T10:01:00Z',
      });
      expect(job.isActive, isTrue);
      expect(job.isReady, isFalse);
      expect(job.videoUrl, '');
      expect(job.createdAt, DateTime.utc(2026, 12, 30, 10));
    });

    test('ready needs a video url', () {
      final job = TripVideoJob.fromJson({
        'id': 'job-2',
        'tripId': 'trip-1',
        'status': 'ready',
        'style': 'standard',
        'quality': '720p',
        'watermark': true,
        'videoUrl': 'https://example.com/v.mp4',
      });
      expect(job.isReady, isTrue);
      expect(job.watermark, isTrue);
    });
  });
}
