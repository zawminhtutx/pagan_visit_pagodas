import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/media_repair.dart';
import 'package:bagan_pilgrimage/services/trip_moment_sync.dart';
import 'package:bagan_pilgrimage/widgets/post_route_map.dart';

void main() {
  group('dead server media (pre-R2 file lost, URL 404)', () {
    const deadVideo = PostMedia(
      id: 'srv-video',
      url: 'https://server/uploads/gone.mp4',
      isVideo: true,
      clientId: 'media-1798447219999455',
    );
    const deadPhoto = PostMedia(
      id: 'srv-photo',
      url: 'https://server/uploads/gone.jpg',
      clientId: 'media-1798447244327391',
    );
    final locals = [
      LocalMomentFile(
        clientId: 'media-1798447219999455',
        fileUrl: 'file:/data/trip_media/t1/video.mp4',
        serverId: 'srv-video',
        remoteUrl: 'https://server/uploads/gone.mp4',
        isVideo: true,
        latitude: 21.17,
        longitude: 94.86,
        capturedAt: DateTime(2026, 12, 28, 10),
      ),
      LocalMomentFile(
        clientId: 'media-1798447244327391',
        fileUrl: 'file:/data/trip_media/t1/photo.jpg',
        serverId: 'srv-photo',
        remoteUrl: 'https://server/uploads/gone.jpg',
        latitude: 21.18,
        longitude: 94.87,
        capturedAt: DateTime(2026, 12, 28, 10, 5),
      ),
    ];

    test('owner renders local files matched by clientId', () {
      final resolved = applyLocalMomentFiles(
        const [deadVideo, deadPhoto],
        locals,
      );
      expect(resolved.map((item) => item.url), [
        'file:/data/trip_media/t1/video.mp4',
        'file:/data/trip_media/t1/photo.jpg',
      ]);
      expect(resolved.first.hasLocation, isTrue);
      expect(resolved.first.isVideo, isTrue);
    });

    test('matches by server id and by dead URL when clientId absent', () {
      const byServerId = PostMedia(
        id: 'srv-photo',
        url: 'https://server/other.jpg',
      );
      const byUrl = PostMedia(
        id: '',
        url: 'https://server/uploads/gone.mp4',
        isVideo: true,
      );
      final resolved = applyLocalMomentFiles(
        const [byServerId, byUrl],
        locals,
      );
      expect(resolved[0].url, 'file:/data/trip_media/t1/photo.jpg');
      expect(resolved[1].url, 'file:/data/trip_media/t1/video.mp4');
      expect(resolved[1].clientId, 'media-1798447219999455');
    });

    test('local trip moments missing from payload are appended', () {
      final resolved = applyLocalMomentFiles(
        const [],
        locals,
        tripLocals: locals,
      );
      expect(resolved, hasLength(2));
      expect(resolved.every((item) => item.isLocalFile), isTrue);
    });

    test('other viewers (no local copy) keep server URLs', () {
      final resolved = applyLocalMomentFiles(
        const [deadVideo, deadPhoto],
        const [],
      );
      expect(resolved.map((item) => item.url), [
        'https://server/uploads/gone.mp4',
        'https://server/uploads/gone.jpg',
      ]);
    });

    test('PostMedia parses clientId and capture location', () {
      final item = PostMedia.fromJson({
        'id': 'srv-1',
        'clientId': 'media-1',
        'url': 'https://server/x.jpg',
        'type': 'photo',
        'lat': 21.17,
        'lng': 94.86,
        'capturedAt': '2026-12-28T10:00:00Z',
      });
      expect(item.clientId, 'media-1');
      expect(item.hasLocation, isTrue);
      expect(item.capturedAt, isNotNull);
    });

    test('detail gallery: local moment copy wins over dead post URL', () {
      final gallery = postMediaWithMoments(
        const [deadPhoto],
        [
          TripMedia(
            id: 'media-1798447244327391',
            kind: TripMediaKind.photo,
            relativePath: 't1/photo.jpg',
            capturedAt: DateTime(2026, 12, 28, 10, 5),
            remoteUrl: 'file:/data/trip_media/t1/photo.jpg',
            serverId: 'srv-photo',
            syncPending: false,
          ),
        ],
      );
      expect(gallery, hasLength(1));
      expect(gallery.single.url, 'file:/data/trip_media/t1/photo.jpg');
      expect(gallery.single.clientId, 'media-1798447244327391');
    });

    test('moment pins: located pin + route-spread fallback', () {
      final line = [
        const LatLng(21.0, 94.0),
        const LatLng(21.1, 94.1),
        const LatLng(21.2, 94.2),
      ];
      final points = momentPinPoints(const [
        PostMedia(url: 'file:/a.jpg', latitude: 21.17, longitude: 94.86),
        PostMedia(url: 'https://server/gone.mp4', isVideo: true),
      ], line);
      expect(points[0]!.latitude, 21.17);
      expect(points[1], isNotNull);
      expect(momentPinPoints(const [deadPhoto], const []), [null]);
    });

    test('repair queue state survives server merge; rejected blocks', () {
      final queued = TripMedia(
        id: 'media-1',
        kind: TripMediaKind.photo,
        relativePath: 't1/photo.jpg',
        capturedAt: DateTime(2026, 12, 28),
        remoteUrl: 'https://server/gone.jpg',
        serverId: 'srv-1',
        syncPending: true,
        syncError: 'serverFileMissing',
      );
      final server = TripMedia.fromServerJson({
        'id': 'srv-1',
        'clientId': 'media-1',
        'type': 'photo',
        'url': 'https://server/gone.jpg',
        'capturedAt': '2026-12-28T00:00:00Z',
      });
      final merged = queued.mergedWithServer(server);
      expect(merged.syncPending, isTrue);
      expect(merged.syncError, 'serverFileMissing');

      final rejected = queued.copyWith(syncError: 'repairRejected');
      expect(rejected.isSyncBlocked, isTrue);
      expect(queued.isSyncBlocked, isFalse);
    });
    test('needsRepair payload queues owner re-upload, unblocks rejected', () {
      final local = TripMedia(
        id: 'media-1',
        kind: TripMediaKind.photo,
        relativePath: 't1/photo.jpg',
        capturedAt: DateTime(2026, 12, 28),
        remoteUrl: 'https://server/api/v1/trips/media/file/abc-def.jpg',
        serverId: 'srv-1',
        syncPending: true,
        syncError: 'repairRejected',
      );
      final server = TripMedia.fromServerJson({
        'id': 'srv-1',
        'clientId': 'media-1',
        'type': 'IMAGE',
        'url': 'https://server/api/v1/trips/media/file/abc-def.jpg',
        'capturedAt': '2026-12-28T00:00:00Z',
        'mediaAvailable': false,
        'needsRepair': true,
      });
      expect(server.serverFileMissing, isTrue);
      final merged = local.mergedWithServer(server);
      expect(merged.syncPending, isTrue);
      expect(merged.syncError, 'serverFileMissing');
      expect(merged.isSyncBlocked, isFalse);
      expect(merged.relativePath, 't1/photo.jpg');

      final postMedia = PostMedia.fromJson({
        'id': 'srv-1',
        'clientId': 'media-1',
        'type': 'IMAGE',
        'url': 'https://server/api/v1/trips/media/file/abc-def.jpg',
        'mediaAvailable': false,
        'needsRepair': true,
      });
      expect(postMedia.needsRepair, isTrue);
    });

    test('matches local file by stored file name across hosts', () {
      const item = PostMedia(
        id: 'srv-x',
        url: 'https://pub.r2.dev/trip-media/u/t/abc-def.jpg',
      );
      final local = LocalMomentFile(
        clientId: 'other',
        fileUrl: 'file:/data/photo.jpg',
        remoteUrl: 'https://server/api/v1/trips/media/file/abc-def.jpg',
      );
      expect(local.matches(item), isTrue);
    });

  });

  test('orphan trip_media file matches dead row by exact size', () {
    const dead = PostMedia(
      id: 'srv-video',
      url: 'https://server/gone.mp4',
      isVideo: true,
      clientId: 'media-1',
      needsRepair: true,
      sizeBytes: 15907905,
    );
    final orphan = LocalMomentFile(
      clientId: '',
      fileUrl: 'file:/data/trip_media/t1/123.mp4',
      isVideo: true,
      sizeBytes: 15907905,
    );
    expect(applyLocalMomentFiles(const [dead], [orphan]).single.url,
        'file:/data/trip_media/t1/123.mp4');
    // Ambiguous size: never guess.
    final twin = LocalMomentFile(
      clientId: '',
      fileUrl: 'file:/data/trip_media/t2/456.mp4',
      isVideo: true,
      sizeBytes: 15907905,
    );
    expect(applyLocalMomentFiles(const [dead], [orphan, twin]).single.url,
        'https://server/gone.mp4');
    final parsed = PostMedia.fromJson({
      'id': 'srv-video',
      'url': 'https://server/gone.mp4',
      'type': 'VIDEO',
      'sizeBytes': 15907905,
      'durationSec': 6,
      'needsRepair': true,
    });
    expect(parsed.sizeBytes, 15907905);
    expect(parsed.durationSec, 6);
  });

  test('broken-url heal note retries after cooldown, not once ever', () {
    final now = DateTime(2026, 12, 29, 12);
    expect(TripMomentSync.shouldNoteBroken(null, now), isTrue);
    expect(
      TripMomentSync.shouldNoteBroken(
        now.subtract(const Duration(seconds: 5)),
        now,
      ),
      isFalse,
    );
    expect(
      TripMomentSync.shouldNoteBroken(
        now.subtract(const Duration(minutes: 1)),
        now,
      ),
      isTrue,
    );
  });
}
