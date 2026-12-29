import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/services/trip_voice_guidance.dart';

void main() {
  group('VoiceGuidanceEngine kilometres', () {
    test('announces each completed kilometre once', () {
      final engine = VoiceGuidanceEngine()..startTrip('trip-1', 0);
      expect(engine.update(distanceMeters: 999), isEmpty);
      final first = engine.update(distanceMeters: 1000);
      expect(first, hasLength(1));
      expect(first.single.kind, VoiceAnnouncementKind.kilometer);
      expect(first.single.km, 1);
      expect(engine.update(distanceMeters: 1500), isEmpty);
      final second = engine.update(distanceMeters: 2050);
      expect(second.single.km, 2);
    });

    test('resuming mid-trip does not re-announce past kilometres', () {
      final engine = VoiceGuidanceEngine()..startTrip('trip-1', 5200);
      expect(engine.update(distanceMeters: 5900), isEmpty);
      expect(engine.update(distanceMeters: 6000).single.km, 6);
    });

    test('a GPS jump announces only the latest kilometre', () {
      final engine = VoiceGuidanceEngine()..startTrip('trip-1', 0);
      final announcements = engine.update(distanceMeters: 3400);
      expect(announcements, hasLength(1));
      expect(announcements.single.km, 3);
    });
  });

  group('VoiceGuidanceEngine turns', () {
    // North, then east: a right turn at the middle point.
    const rightRoute = [
      LatLng(16.8000, 96.1500),
      LatLng(16.8100, 96.1500),
      LatLng(16.8100, 96.1600),
    ];
    // North, then west: a left turn at the middle point.
    const leftRoute = [
      LatLng(16.8000, 96.1500),
      LatLng(16.8100, 96.1500),
      LatLng(16.8100, 96.1400),
    ];

    test('announces turn ahead, then turn now, once each', () {
      final engine = VoiceGuidanceEngine()
        ..startTrip('trip-1', 0)
        ..setPlannedRoute(rightRoute);
      // ~150 m south of the turn point.
      final ahead = engine.update(
        distanceMeters: 900,
        position: const LatLng(16.80865, 96.1500),
      );
      expect(ahead, hasLength(1));
      expect(ahead.single.kind, VoiceAnnouncementKind.turnAhead);
      expect(ahead.single.direction, VoiceTurnDirection.right);
      // Same place again: no repeat.
      expect(
        engine.update(
          distanceMeters: 920,
          position: const LatLng(16.80865, 96.1500),
        ),
        isEmpty,
      );
      final now = engine.update(
        distanceMeters: 990,
        position: const LatLng(16.8100, 96.1500),
      );
      expect(now.single.kind, VoiceAnnouncementKind.turnNow);
      expect(now.single.direction, VoiceTurnDirection.right);
      expect(
        engine.update(
          distanceMeters: 995,
          position: const LatLng(16.8100, 96.1500),
        ),
        isEmpty,
      );
    });

    test('detects a left turn from bearing change', () {
      final engine = VoiceGuidanceEngine()
        ..startTrip('trip-1', 0)
        ..setPlannedRoute(leftRoute);
      final announcements = engine.update(
        distanceMeters: 990,
        position: const LatLng(16.8100, 96.1500),
      );
      expect(announcements.single.direction, VoiceTurnDirection.left);
    });

    test('straight route has no turn announcements', () {
      final engine = VoiceGuidanceEngine()
        ..startTrip('trip-1', 0)
        ..setPlannedRoute(const [
          LatLng(16.8000, 96.1500),
          LatLng(16.8100, 96.1500),
          LatLng(16.8200, 96.1500),
        ]);
      expect(
        engine.update(
          distanceMeters: 990,
          position: const LatLng(16.8100, 96.1500),
        ),
        isEmpty,
      );
    });
  });

  group('VoiceAnnouncement wording', () {
    test('Burmese and English texts', () {
      const km = VoiceAnnouncement.kilometer(3);
      expect(km.textMy, contains('3'));
      expect(km.textMy, contains('ကီလိုမီတာ'));
      expect(km.textEn, '3 kilometers completed');
      const left = VoiceAnnouncement.turn(
        VoiceAnnouncementKind.turnNow,
        VoiceTurnDirection.left,
      );
      expect(left.textMy, 'ဘယ်ဘက်ကွေ့ပါ');
      expect(left.textEn, 'Turn left');
      const rightAhead = VoiceAnnouncement.turn(
        VoiceAnnouncementKind.turnAhead,
        VoiceTurnDirection.right,
      );
      expect(rightAhead.textMy, 'ရှေ့မှာ ညာဘက်ကွေ့ပါ');
      expect(rightAhead.textEn, 'Turn right ahead');
    });
  });

  group('bearing helpers', () {
    test('bearing delta sign means left/right', () {
      expect(VoiceGuidanceEngine.bearingDeltaDegrees(0, 90), 90);
      expect(VoiceGuidanceEngine.bearingDeltaDegrees(0, 270), -90);
      expect(VoiceGuidanceEngine.bearingDeltaDegrees(350, 10), 20);
    });
  });
}
