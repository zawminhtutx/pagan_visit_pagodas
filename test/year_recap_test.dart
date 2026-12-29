import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/year_recap.dart';
import 'package:flutter_test/flutter_test.dart';

TripLog trip({
  required String id,
  required DateTime startedAt,
  TransportMode mode = TransportMode.car,
  TripStatus status = TripStatus.completed,
  double distanceMeters = 0,
  String startPlaceName = '',
  String endPlaceName = '',
  double? startLatitude,
  double? startLongitude,
  double? endLatitude,
  double? endLongitude,
}) => TripLog(
  id: id,
  routeId: '',
  routeName: id,
  mode: mode,
  startedAt: startedAt,
  status: status,
  distanceMeters: distanceMeters,
  startPlaceName: startPlaceName,
  endPlaceName: endPlaceName,
  startLatitude: startLatitude,
  startLongitude: startLongitude,
  endLatitude: endLatitude,
  endLongitude: endLongitude,
);

void main() {
  final yangon = TripCity(
    id: 'yangon',
    mmName: 'ရန်ကုန်',
    engName: 'Yangon',
    latitude: 16.8409,
    longitude: 96.1735,
  );
  final bangkok = TripCity(
    id: 'bangkok',
    mmName: 'ဘန်ကောက်',
    engName: 'Bangkok',
    latitude: 13.7563,
    longitude: 100.5018,
    countryId: 'thailand',
  );
  TripCity? cityOf(String id) => switch (id) {
    'yangon' => yangon,
    'bangkok' => bangkok,
    _ => null,
  };

  final logs = {
    'yangon': [
      trip(
        id: 'flight',
        startedAt: DateTime(2026, 3, 1),
        mode: TransportMode.plane,
        distanceMeters: 1200000,
        startPlaceName: 'Yangon',
        endPlaceName: 'Bangkok',
        startLatitude: 16.8409,
        startLongitude: 96.1735,
        endLatitude: 13.7563,
        endLongitude: 100.5018,
      ),
      trip(
        id: 'drive',
        startedAt: DateTime(2026, 1, 15),
        distanceMeters: 300000,
        startPlaceName: 'Yangon',
        endPlaceName: 'Bagan',
        startLatitude: 16.8409,
        startLongitude: 96.1735,
        endLatitude: 21.1717,
        endLongitude: 94.8585,
      ),
      trip(
        id: 'open',
        startedAt: DateTime(2026, 5, 1),
        status: TripStatus.tracking,
      ),
      trip(id: 'old', startedAt: DateTime(2025, 5, 1)),
    ],
  };

  test('builds chronological legs, places, countries and totals', () {
    final recap = YearRecap.fromLogs(
      year: 2026,
      logsByCity: logs,
      coverPhotoUrl: 'file:/cover.jpg',
      cityOf: cityOf,
    );
    expect(recap.title, 'My 2026 Recap Trip');
    expect(recap.tripCount, 2);
    expect(recap.legs.length, 2);
    // January drive comes before the March flight.
    expect(recap.legs.first.mode, TransportMode.car);
    expect(recap.legs.last.mode, TransportMode.plane);
    expect(recap.legs.first.cumulativeKm, 300);
    expect(recap.legs.last.cumulativeKm, 1500);
    expect(recap.totalKm, 1500);
    expect(recap.placeCount, 3);
    expect(recap.countryCount, 2);
    expect(recap.coverPhotoUrl, 'file:/cover.jpg');
    expect(recap.legs.last.to.label, contains('Bangkok'));
    expect(recap.legs.last.to.label, contains('Thailand'));
  });

  test('cover falls back to avatar, then empty', () {
    final recap = YearRecap.fromLogs(
      year: 2026,
      logsByCity: logs,
      avatarUrl: 'https://example.com/a.jpg',
      cityOf: cityOf,
    );
    expect(recap.coverPhotoUrl, 'https://example.com/a.jpg');
  });

  test('yearsIn lists finished-trip years newest first', () {
    expect(YearRecap.yearsIn(logs), [2026, 2025]);
  });

  test('sceneAt walks cover, legs, stats', () {
    final recap = YearRecap.fromLogs(
      year: 2026,
      logsByCity: logs,
      cityOf: cityOf,
    );
    expect(recap.sceneAt(Duration.zero).kind, RecapSceneKind.cover);
    expect(
      recap.sceneAt(const Duration(milliseconds: 3000)).kind,
      RecapSceneKind.leg,
    );
    expect(
      recap.sceneAt(recap.duration).kind,
      RecapSceneKind.stats,
    );
  });

  test('flight legs arc, ground legs stay straight', () {
    final recap = YearRecap.fromLogs(
      year: 2026,
      logsByCity: logs,
      cityOf: cityOf,
    );
    final flight = recap.legs.last;
    final mid = flight.pointAt(0.5);
    final straightLat =
        (flight.from.point.latitude + flight.to.point.latitude) / 2;
    final straightLng =
        (flight.from.point.longitude + flight.to.point.longitude) / 2;
    expect(
      (mid.latitude - straightLat).abs() + (mid.longitude - straightLng).abs(),
      greaterThan(0.1),
    );
    final drive = recap.legs.first;
    expect(drive.pointAt(0), drive.from.point);
    expect(drive.pointAt(1), drive.to.point);
  });
}
