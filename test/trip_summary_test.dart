import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/trip_summary.dart';

TripLog log({
  List<TripTrackPoint> track = const [],
  List<TripMedia> media = const [],
  String startPlaceName = '',
  String endPlaceName = '',
}) => TripLog(
  id: 't1',
  routeId: 'r1',
  routeName: 'Bagan loop',
  mode: TransportMode.bicycle,
  startedAt: DateTime(2026, 12, 28, 8),
  endedAt: DateTime(2026, 12, 28, 10),
  status: TripStatus.completed,
  distanceMeters: 12000,
  track: track,
  media: media,
  startPlaceName: startPlaceName,
  endPlaceName: endPlaceName,
);

TripTrackPoint at(double lat, double lng, int minute) => TripTrackPoint(
  latitude: lat,
  longitude: lng,
  at: DateTime(2026, 12, 28, 8, minute),
);

Pagoda place(String id, double lat, double lng) => Pagoda(
  id: id,
  mmName: 'နေရာ $id',
  engName: 'Place $id',
  latitude: lat,
  longitude: lng,
);

void main() {
  group('visitedPlaces', () {
    test('keeps places the track passed, in journey order', () {
      final trip = log(
        track: [at(21.170, 94.860, 0), at(21.180, 94.870, 30), at(21.190, 94.880, 60)],
      );
      final visited = TripSummary.visitedPlaces(
        trip,
        candidates: [
          place('far', 21.300, 95.000),
          place('second', 21.1805, 94.8705),
          place('first', 21.1705, 94.8605),
        ],
      );
      expect(visited.map((p) => p.id), ['first', 'second']);
    });

    test('moment location can mark a place visited', () {
      final trip = log(
        media: [
          TripMedia(
            id: 'm1',
            kind: TripMediaKind.photo,
            relativePath: 'a.jpg',
            capturedAt: DateTime(2026, 12, 28, 9),
            latitude: 21.1702,
            longitude: 94.8602,
          ),
        ],
      );
      final visited = TripSummary.visitedPlaces(
        trip,
        candidates: [place('near', 21.170, 94.860)],
      );
      expect(visited.single.id, 'near');
    });

    test('falls back to start/end names when no catalog place matches', () {
      final trip = log(
        track: [at(21.170, 94.860, 0), at(21.180, 94.870, 30)],
        startPlaceName: 'Old Bagan',
        endPlaceName: 'Nyaung-U',
      );
      final visited = TripSummary.visitedPlaces(
        trip,
        candidates: [place('far', 22.0, 96.0)],
      );
      expect(visited.map((p) => p.mmName), ['Old Bagan', 'Nyaung-U']);
      expect(visited.every((p) => p.id.isEmpty), isTrue);
    });

    test('duplicate candidates count once', () {
      final trip = log(track: [at(21.170, 94.860, 0)]);
      final visited = TripSummary.visitedPlaces(
        trip,
        candidates: [place('a', 21.170, 94.860), place('a', 21.170, 94.860)],
      );
      expect(visited, hasLength(1));
    });
  });

  group('share card data', () {
    test('cover photo is the first photo moment, skipping video', () {
      final trip = log(
        media: [
          TripMedia(
            id: 'v1',
            kind: TripMediaKind.video,
            relativePath: 'v.mp4',
            capturedAt: DateTime(2026, 12, 28, 8, 10),
          ),
          TripMedia(
            id: 'p1',
            kind: TripMediaKind.photo,
            relativePath: 'p.jpg',
            capturedAt: DateTime(2026, 12, 28, 8, 20),
          ),
        ],
      );
      expect(TripSummary.coverPhoto(trip)?.id, 'p1');
      expect(TripSummary.coverPhoto(log()), isNull);
    });

    test('date label is the start day', () {
      expect(TripSummary.dateLabel(log()), '2026-12-28');
    });

    test('normalized route fits the unit box and flips latitude', () {
      final points = TripSummary.normalizedRoute(const [
        LatLng(21.17, 94.86),
        LatLng(21.19, 94.88),
      ]);
      expect(points, hasLength(2));
      for (final point in points) {
        expect(point.$1, inInclusiveRange(0, 1));
        expect(point.$2, inInclusiveRange(0, 1));
      }
      // North-east end draws up and to the right.
      expect(points.last.$1, greaterThan(points.first.$1));
      expect(points.last.$2, lessThan(points.first.$2));
    });

    test('normalized route handles empty, single and straight tracks', () {
      expect(TripSummary.normalizedRoute(const []), isEmpty);
      expect(
        TripSummary.normalizedRoute(const [LatLng(21.17, 94.86)]),
        [(0.5, 0.5)],
      );
      final vertical = TripSummary.normalizedRoute(const [
        LatLng(21.17, 94.86),
        LatLng(21.19, 94.86),
      ]);
      expect(vertical.first.$1, closeTo(0.5, 0.001));
      expect(vertical.last.$2, closeTo(0, 0.001));
    });
  });
}
