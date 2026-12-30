import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/trip_city.dart';

void main() {
  final yangon = cityById('yangon')!;
  final mandalay = cityById('mandalay')!;
  final mandalayPoint = LatLng(21.9588, 96.0891);
  // Far from every built-in city (no Bangkok in the local registry).
  final farPoint = LatLng(13.7563, 100.5018);

  group('Map AppBar title city follows the shown location', () {
    test('selected city titles the map before it reports anything', () {
      final city = TripSession.mapTitleCity(
        selected: yangon,
        here: mandalayPoint,
      );
      expect(city?.id, 'yangon');
    });

    test('panning / jumping to another city retitles to that city', () {
      final city = TripSession.mapTitleCity(
        displayed: mandalay,
        displayedKnown: true,
        selected: yangon,
        here: mandalayPoint,
      );
      expect(city?.id, 'mandalay');
    });

    test('map centre near no known city titles generic, not selected', () {
      final city = TripSession.mapTitleCity(
        displayed: null,
        displayedKnown: true,
        selected: yangon,
      );
      expect(city, isNull);
    });

    test('my-location far from known cities titles generic', () {
      final city = TripSession.mapTitleCity(
        displayed: TripSession.authoritativeCity(farPoint),
        displayedKnown: true,
        selected: yangon,
      );
      expect(city, isNull);
    });

    test('no selection: nearest city to the GPS fix titles the map', () {
      final city = TripSession.mapTitleCity(here: mandalayPoint);
      expect(city?.id, 'mandalay');
    });

    test('no selection and no GPS fix titles generic', () {
      expect(TripSession.mapTitleCity(), isNull);
      expect(TripSession.mapTitleCity(here: farPoint), isNull);
    });
  });

  group('TripCity.displayName', () {
    test('uses the app language', () {
      expect(yangon.displayName('my'), yangon.mmName);
      expect(yangon.displayName('en'), 'Yangon');
    });

    test('falls back to whichever name exists', () {
      const mmOnly = TripCity(
        id: 'x',
        mmName: 'မြို့',
        engName: '',
        latitude: 0,
        longitude: 0,
      );
      const engOnly = TripCity(
        id: 'y',
        mmName: '',
        engName: 'Town',
        latitude: 0,
        longitude: 0,
      );
      expect(mmOnly.displayName('en'), 'မြို့');
      expect(engOnly.displayName('my'), 'Town');
    });
  });
}
