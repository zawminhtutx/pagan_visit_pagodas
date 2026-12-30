import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/services/trip_route_guidance.dart';
import 'package:bagan_pilgrimage/services/trip_voice_guidance.dart';

void main() {
  // Eastbound route along one street in Yangon.
  const a = LatLng(16.8409, 96.1735);
  const b = LatLng(16.8409, 96.1835);
  const c = LatLng(16.8409, 96.1935);
  const route = [a, b, c];

  test('on the route measures ~0 m, wrong street is off-route', () {
    expect(TripRouteGuidance.distanceToRouteMeters(b, route), lessThan(5));
    // ~220 m north of the route.
    const wrongStreet = LatLng(16.8429, 96.1835);
    expect(
      TripRouteGuidance.distanceToRouteMeters(wrongStreet, route),
      greaterThan(TripRouteGuidance.offRouteThresholdMeters),
    );
    expect(TripRouteGuidance.isOffRoute(wrongStreet, route), isTrue);
    expect(TripRouteGuidance.isOffRoute(b, route), isFalse);
  });

  test('distance is to the segment, not only to vertices', () {
    // Midway between a and b, ~30 m north: on-route within GPS drift.
    const nearMid = LatLng(16.84117, 96.1785);
    expect(
      TripRouteGuidance.distanceToRouteMeters(nearMid, route),
      lessThan(TripRouteGuidance.offRouteThresholdMeters),
    );
  });

  test('connector joins current position to nearest route point', () {
    // ~220 m north of the middle of the route.
    const here = LatLng(16.8429, 96.1835);
    final connector = TripRouteGuidance.connectorRoute(here, route);
    expect(connector.length, 2);
    expect(connector.first, here);
    // Nearest point is the projection onto the route, near b.
    expect(connector.last.latitude, closeTo(b.latitude, 0.0001));
    expect(connector.last.longitude, closeTo(b.longitude, 0.0001));
    // As the traveller moves toward the route, the connector
    // shrinks, and on the route it disappears.
    const closer = LatLng(16.8414, 96.1835);
    final shorter = TripRouteGuidance.connectorRoute(closer, route);
    expect(shorter.length, 2);
    expect(
      TripRouteGuidance.distanceToRouteMeters(closer, route),
      lessThan(TripRouteGuidance.distanceToRouteMeters(here, route)),
    );
    expect(TripRouteGuidance.connectorRoute(b, route), isEmpty);
    expect(TripRouteGuidance.connectorRoute(here, const []), isEmpty);
    expect(
      TripRouteGuidance.nearestPointOnRoute(here, const []),
      isNull,
    );
  });

  test('remaining stops drop reached stops but keep the final one', () {
    expect(TripRouteGuidance.remainingStops(route, a), [b, c]);
    expect(TripRouteGuidance.remainingStops(route, c), [c]);
    expect(TripRouteGuidance.remainingStops(const [], a), isEmpty);
  });

  test('reroute announcements have my/en wording', () {
    const off = VoiceAnnouncement.simple(
      VoiceAnnouncementKind.offRouteRerouting,
    );
    expect(off.textMy, contains('လမ်းကြောင်း'));
    expect(off.textEn, contains('off route'));
    const started = VoiceAnnouncement.simple(
      VoiceAnnouncementKind.tripStarted,
    );
    expect(started.textEn, 'Trip started');
  });

  test('dense road geometry still yields turn announcements', () {
    // L-shaped road sampled every ~11 m (OSRM-style density): east,
    // then north. Without thinning, every segment is under the
    // 40 m minimum and no turn is ever announced.
    final points = <LatLng>[
      for (var i = 0; i <= 20; i++) LatLng(16.8409, 96.1735 + i * 0.0001),
      for (var i = 1; i <= 20; i++) LatLng(16.8409 + i * 0.0001, 96.1755),
    ];
    final engine = VoiceGuidanceEngine()
      ..startTrip('t1', 0)
      ..setPlannedRoute(points);
    // Stand at the corner: the left turn must become due.
    final due = engine.update(
      distanceMeters: 0,
      position: const LatLng(16.8409, 96.1755),
    );
    expect(
      due.any((item) => item.kind == VoiceAnnouncementKind.turnNow),
      isTrue,
    );
  });
}
