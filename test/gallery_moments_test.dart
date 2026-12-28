import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/trip_clip.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/services/gallery_moments.dart';

final _start = DateTime(2026, 12, 28, 9);
final _end = DateTime(2026, 12, 28, 11);

GalleryCandidate _candidate(
  String id,
  int minutes, {
  bool isVideo = false,
  double? latitude,
  double? longitude,
}) => GalleryCandidate(
  assetId: id,
  isVideo: isVideo,
  capturedAt: _start.add(Duration(minutes: minutes)),
  latitude: latitude,
  longitude: longitude,
);

TripTrackPoint _point(double lat, double lng, int minutes) => TripTrackPoint(
  latitude: lat,
  longitude: lng,
  at: _start.add(Duration(minutes: minutes)),
);

void main() {
  group('selectGalleryMoments time window', () {
    test('keeps only captures inside the trip window, oldest first', () {
      final selected = selectGalleryMoments(
        candidates: [
          _candidate('after', 180),
          _candidate('during-video', 60, isVideo: true),
          _candidate('before', -30),
          _candidate('during-photo', 10),
        ],
        startedAt: _start,
        endedAt: _end,
      );
      expect(selected.map((item) => item.assetId), [
        'during-photo',
        'during-video',
      ]);
    });

    test('grace covers EXIF/clock rounding at the edges only', () {
      final selected = selectGalleryMoments(
        candidates: [_candidate('edge', -1), _candidate('too-early', -5)],
        startedAt: _start,
        endedAt: _end,
      );
      expect(selected.map((item) => item.assetId), ['edge']);
    });

    test('dedupes repeated assets and skips already-imported ones', () {
      final selected = selectGalleryMoments(
        candidates: [
          _candidate('a', 10),
          _candidate('a', 10),
          _candidate('b', 20),
        ],
        startedAt: _start,
        endedAt: _end,
        existingMedia: [
          TripMedia(
            id: 'gallery-b',
            kind: TripMediaKind.photo,
            relativePath: 'trip-1/b.jpg',
            capturedAt: _start.add(const Duration(minutes: 20)),
            sourceAssetId: 'b',
          ),
        ],
      );
      expect(selected.map((item) => item.assetId), ['a']);
    });

    test('removed (excluded) assets are never offered again', () {
      final selected = selectGalleryMoments(
        candidates: [_candidate('kept', 10), _candidate('removed', 20)],
        startedAt: _start,
        endedAt: _end,
        excludedAssetIds: const ['removed'],
      );
      expect(selected.map((item) => item.assetId), ['kept']);
    });

    test('GPS far from the track is rejected, near/no GPS accepted', () {
      final track = [_point(21.17, 94.86, 0), _point(21.18, 94.87, 60)];
      final selected = selectGalleryMoments(
        candidates: [
          _candidate('near', 30, latitude: 21.175, longitude: 94.865),
          // Yangon, ~600 km from the Bagan track.
          _candidate('far', 30, latitude: 16.84, longitude: 96.17),
          _candidate('no-gps', 40),
        ],
        startedAt: _start,
        endedAt: _end,
        track: track,
      );
      expect(selected.map((item) => item.assetId), ['near', 'no-gps']);
    });
  });

  group('GalleryMomentSelection removal', () {
    test('"-" removes from included and records the exclusion', () {
      final selection = GalleryMomentSelection([
        _candidate('a', 10),
        _candidate('b', 20),
        _candidate('c', 30),
      ]);
      selection.remove('b');
      selection.remove('missing');
      expect(selection.included.map((item) => item.assetId), ['a', 'c']);
      expect(selection.removedAssetIds, ['b']);
    });
  });

  group('trackPositionAt', () {
    test('interpolates the trip position at capture time', () {
      final position = trackPositionAt([
        _point(21.0, 94.0, 0),
        _point(22.0, 95.0, 60),
      ], _start.add(const Duration(minutes: 30)));
      expect(position, isNotNull);
      expect(position!.latitude, closeTo(21.5, 0.001));
      expect(position.longitude, closeTo(94.5, 0.001));
    });

    test('clamps outside the track and handles no track', () {
      final track = [_point(21.0, 94.0, 10)];
      expect(
        trackPositionAt(track, _start)?.latitude,
        21.0,
      );
      expect(trackPositionAt(const [], _start), isNull);
    });
  });

  group('posted trip media again visible', () {
    test('postMediaWithMoments merges moments into the gallery', () {
      final gallery = postMediaWithMoments(
        const [PostMedia(id: 'post-1', url: 'https://x/post.jpg')],
        [
          TripMedia(
            id: 'gallery-a',
            kind: TripMediaKind.photo,
            relativePath: '',
            capturedAt: _start.add(const Duration(minutes: 10)),
            remoteUrl: 'https://x/a.jpg',
            serverId: 'srv-a',
            syncPending: false,
          ),
          TripMedia(
            id: 'gallery-b',
            kind: TripMediaKind.video,
            relativePath: '',
            capturedAt: _start.add(const Duration(minutes: 20)),
            remoteUrl: 'https://x/b.mp4',
            serverId: 'srv-b',
            syncPending: false,
          ),
          // Duplicate of the post media URL must not repeat.
          TripMedia(
            id: 'dup',
            kind: TripMediaKind.photo,
            relativePath: '',
            capturedAt: _start.add(const Duration(minutes: 30)),
            remoteUrl: 'https://x/post.jpg',
            syncPending: false,
          ),
        ],
      );
      expect(gallery.map((item) => item.url), [
        'https://x/post.jpg',
        'https://x/a.jpg',
        'https://x/b.mp4',
      ]);
      expect(gallery.last.isVideo, isTrue);
    });

    test('PostMedia parses trip-moment type spellings', () {
      final video = PostMedia.fromJson({
        'id': '1',
        'url': 'https://x/v.mp4',
        'type': 'video',
      });
      final photo = PostMedia.fromJson({
        'clientId': '2',
        'fileUrl': 'https://x/p.jpg',
        'kind': 'photo',
      });
      expect(video.isVideo, isTrue);
      expect(photo.isVideo, isFalse);
      expect(photo.id, '2');
      expect(photo.url, 'https://x/p.jpg');
    });

    test('exclusions and sourceAssetId survive JSON round-trip', () {
      final log = TripLog(
        id: 'trip-1',
        routeId: 'here-trip-1',
        routeName: 'Test',
        mode: TransportMode.bicycle,
        startedAt: _start,
        endedAt: _end,
        status: TripStatus.completed,
        origin: TripOrigin.here,
        media: [
          TripMedia(
            id: 'gallery-a',
            kind: TripMediaKind.photo,
            relativePath: 'trip-1/a.jpg',
            capturedAt: _start,
            sourceAssetId: 'a',
          ),
        ],
        excludedGalleryAssetIds: const ['removed-1'],
      );
      final restored = TripLog.fromJson(log.toJson());
      expect(restored.excludedGalleryAssetIds, ['removed-1']);
      expect(restored.media.single.sourceAssetId, 'a');
      // A stale copy without the exclusion must not resurrect it.
      final stale = restored.copyWith(excludedGalleryAssetIds: const []);
      expect(
        stale.preserveSyncFieldsFrom(restored).excludedGalleryAssetIds,
        ['removed-1'],
      );
    });
  });
}
