import 'package:bagan_pilgrimage/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Start Trip starts directly with defaults', () {
    test('no settings dialog: private and live share off by default', () {
      // Tapping Start Trip goes straight to live tracking; these
      // defaults replace the old ready-map settings sheet. Activity
      // and live share stay editable on the tracking screen, title
      // and visibility after the trip.
      expect(FreeTripService.defaultVisibility, 'PRIVATE');
      expect(FreeTripService.defaultLiveShare, isFalse);
    });

    test('default title date label is stable', () {
      expect(
        FreeTripService.dateLabel(DateTime(2026, 12, 29)),
        '2026-12-29',
      );
    });
  });
}
