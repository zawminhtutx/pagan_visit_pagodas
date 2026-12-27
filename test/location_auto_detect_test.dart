import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/country_catalog.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/services/location_auto_detect.dart';

void main() {
  const thailand = TravelCountry(
    id: 'thailand',
    code: 'TH',
    mmName: 'ထိုင်း',
    engName: 'Thailand',
  );
  const countries = [TravelCountry.myanmar, thailand];

  const yangon = TripCity(
    id: 'yangon',
    mmName: 'ရန်ကုန်',
    engName: 'Yangon',
    latitude: 16.8409,
    longitude: 96.1735,
  );
  const bago = TripCity(
    id: 'bago',
    mmName: 'ပဲခူး',
    engName: 'Bago',
    latitude: 17.335,
    longitude: 96.4797,
  );
  const mandalay = TripCity(
    id: 'mandalay',
    mmName: 'မန္တလေး',
    engName: 'Mandalay',
    latitude: 21.9588,
    longitude: 96.0891,
  );
  const noCoords = TripCity(
    id: 'nowhere',
    mmName: '',
    engName: 'Nowhere',
    latitude: 0,
    longitude: 0,
  );

  group('matchTravelCountry', () {
    test('matches ISO code case-insensitively, ahead of the name', () {
      expect(
        matchTravelCountry(
          countries,
          isoCountryCode: 'th',
          countryName: 'Myanmar',
        ),
        thailand,
      );
      expect(
        matchTravelCountry(countries, isoCountryCode: ' MM '),
        TravelCountry.myanmar,
      );
    });

    test('falls back to English name when code is missing or unknown', () {
      expect(
        matchTravelCountry(countries, countryName: 'thailand'),
        thailand,
      );
      expect(
        matchTravelCountry(
          countries,
          isoCountryCode: 'XX',
          countryName: 'Myanmar',
        ),
        TravelCountry.myanmar,
      );
    });

    test('returns null for a country not in the catalog', () {
      expect(
        matchTravelCountry(
          countries,
          isoCountryCode: 'JP',
          countryName: 'Japan',
        ),
        isNull,
      );
      expect(matchTravelCountry(countries), isNull);
      expect(matchTravelCountry(const [], isoCountryCode: 'MM'), isNull);
    });
  });

  group('nearestCity', () {
    final nearYangon = LatLng(16.85, 96.17);

    test('picks the closest city', () {
      expect(
        nearestCity([mandalay, bago, yangon], nearYangon)?.id,
        'yangon',
      );
    });

    test('respects the max-distance threshold', () {
      // Bago is roughly 62 km from Yangon.
      expect(
        nearestCity([bago], nearYangon, maxDistanceMeters: 150000)?.id,
        'bago',
      );
      expect(
        nearestCity([bago], nearYangon, maxDistanceMeters: 50000),
        isNull,
      );
      expect(
        nearestCity([mandalay], nearYangon, maxDistanceMeters: 150000),
        isNull,
      );
    });

    test('ignores cities without coordinates and empty lists', () {
      expect(nearestCity([noCoords], nearYangon), isNull);
      expect(nearestCity(const [], nearYangon), isNull);
      expect(nearestCity([noCoords, yangon], nearYangon)?.id, 'yangon');
    });
  });

  group('mergeCitiesById', () {
    test('de-duplicates by id, first entry wins', () {
      const remoteYangon = TripCity(
        id: 'yangon',
        mmName: 'ရန်ကုန်',
        engName: 'Yangon (remote)',
        latitude: 16.8409,
        longitude: 96.1735,
        available: true,
      );
      final merged = mergeCitiesById([remoteYangon], [yangon, bago]);
      expect(merged.map((city) => city.id), ['yangon', 'bago']);
      expect(merged.first.engName, 'Yangon (remote)');
    });

    test('a later entry with coordinates replaces a (0, 0) entry', () {
      const remoteYangonNoCoords = TripCity(
        id: 'yangon',
        mmName: 'ရန်ကုန်',
        engName: 'Yangon',
        latitude: 0,
        longitude: 0,
        available: true,
      );
      final merged = mergeCitiesById([remoteYangonNoCoords], [yangon]);
      expect(merged.single.latitude, yangon.latitude);
    });
  });

  group('isPreFeatureManualSelection', () {
    test('existing selection with no manual flag counts as manual', () {
      expect(
        isPreFeatureManualSelection(
          manualFlag: null,
          hasStoredCountrySelection: true,
          hasSelectedCity: false,
        ),
        isTrue,
      );
      expect(
        isPreFeatureManualSelection(
          manualFlag: null,
          hasStoredCountrySelection: false,
          hasSelectedCity: true,
        ),
        isTrue,
      );
    });

    test('fresh install and recorded flags are not pre-feature manual', () {
      expect(
        isPreFeatureManualSelection(
          manualFlag: null,
          hasStoredCountrySelection: false,
          hasSelectedCity: false,
        ),
        isFalse,
      );
      expect(
        isPreFeatureManualSelection(
          manualFlag: false,
          hasStoredCountrySelection: true,
          hasSelectedCity: true,
        ),
        isFalse,
      );
      expect(
        isPreFeatureManualSelection(
          manualFlag: true,
          hasStoredCountrySelection: true,
          hasSelectedCity: true,
        ),
        isFalse,
      );
    });
  });
}
