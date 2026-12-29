import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/trip_city.dart';

void main() {
  // Yangon selected for browsing catalog/recommended places.
  final yangon = cityById('yangon')!;
  final mandalayPoint = LatLng(21.9588, 96.0891);
  final yangonPoint = LatLng(16.8409, 96.1735);

  setUp(() => TripSession.city = yangon);
  tearDown(TripSession.clearCity);

  group('Trips screen current location is authoritative', () {
    test('trip started in Mandalay is filed under Mandalay, not the '
        'selected Yangon', () {
      expect(TripSession.city.id, 'yangon');
      expect(TripSession.authoritativeCityId(mandalayPoint), 'mandalay');
      expect(TripSession.authoritativeCity(mandalayPoint).id, 'mandalay');
      // Browsing selection is untouched.
      expect(TripSession.city.id, 'yangon');
    });

    test('trip started in the selected city still uses that city', () {
      expect(TripSession.authoritativeCityId(yangonPoint), 'yangon');
    });

    test('no GPS fix files under here, never the selected city', () {
      expect(TripSession.authoritativeCityId(null), TripSession.hereId);
    });

    test('GPS far from every known city files under here', () {
      // Bangkok: no built-in city within 150 km.
      final bangkok = LatLng(13.7563, 100.5018);
      expect(TripSession.nearestKnownCity(bangkok), isNull);
      expect(TripSession.authoritativeCityId(bangkok), TripSession.hereId);
      final here = TripSession.authoritativeCity(bangkok);
      expect(here.id, TripSession.hereId);
      expect(here.latitude, bangkok.latitude);
      expect(here.longitude, bangkok.longitude);
    });
  });
}
