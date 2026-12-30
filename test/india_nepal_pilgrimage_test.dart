import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/country_catalog.dart';
import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/services/bundled_pilgrimage.dart';

void main() {
  group('bundled India/Nepal pilgrimage', () {
    test('all pilgrimage cities and places carry photos', () {
      expect(
        bundledPilgrimageCities.map((city) => city.engName),
        containsAll([
          'Bodh Gaya',
          'Rajgir',
          'Nalanda',
          'Varanasi (Sarnath)',
          'Kushinagar',
          'Vaishali',
          'Sankassa',
          'Sravasti',
          'Lumbini',
          'Kapilavastu',
          'Kathmandu',
        ]),
      );
      for (final place in bundledPilgrimagePlaces) {
        expect(place.photoUrl, contains('commons.wikimedia.org'));
        expect(place.hasLocation, isTrue);
        expect(place.mmName, isNotEmpty);
        expect(place.engName, isNotEmpty);
        expect(place.toPagoda().images, [place.photoUrl]);
      }
    });

    test('route order runs Lumbini to Kushinagar via Bodh Gaya/Sarnath', () {
      final names = [
        for (final stop in bundledPilgrimageRouteStops) stop.engName,
      ];
      expect(names.first, 'Lumbini');
      expect(names.indexOf('Bodh Gaya'), lessThan(names.indexOf('Varanasi (Sarnath)')));
      expect(
        names.indexOf('Varanasi (Sarnath)'),
        lessThan(names.indexOf('Kushinagar')),
      );
      expect(
        [for (final stop in bundledPilgrimageRouteStops) stop.order],
        [for (var i = 1; i <= bundledPilgrimageRouteStops.length; i++) i],
      );
    });

    test('server rows win over bundled duplicates', () {
      final serverPlace = RecommendedPlace.fromJson({
        'id': 'server-mahabodhi',
        'cityId': 'city-bodh-gaya',
        'mmName': 'မဟာဗောဓိ',
        'engName': 'Mahabodhi Temple',
        'countryId': 'IN',
        'photoUrls': ['https://example.com/mahabodhi.jpg'],
      });
      expect(serverPlace.countryId, 'in');
      expect(serverPlace.photoUrl, 'https://example.com/mahabodhi.jpg');
      final merged = mergeBundledPilgrimagePlaces([serverPlace]);
      expect(
        merged.where((place) => place.engName == 'Mahabodhi Temple'),
        hasLength(1),
      );
      expect(merged.first.photoUrl, 'https://example.com/mahabodhi.jpg');
    });

    test('photoUrl spellings parse and round-trip', () {
      final place = RecommendedPlace.fromJson({
        'id': 'x',
        'cityId': 'city-lumbini',
        'mmName': 'လုမ္ဗိနီ',
        'engName': 'Lumbini',
        'countryId': 'nepal',
        'photoUrl': 'https://example.com/a.jpg',
        'photoUrls': ['https://example.com/b.jpg'],
      });
      expect(place.photoUrl, 'https://example.com/a.jpg');
      expect(place.photoUrls, [
        'https://example.com/a.jpg',
        'https://example.com/b.jpg',
      ]);
      final restored = RecommendedPlace.fromJson(place.toJson());
      expect(restored.photoUrls, place.photoUrls);
    });

    test('country selects always include India and Nepal once', () {
      final merged = withPilgrimageCountries(const [
        TravelCountry.myanmar,
        TravelCountry(id: 'IN', code: 'IN', mmName: '', engName: 'India'),
      ]);
      expect(
        merged.where(
          (country) => normalizeRecommendedCountryId(country.id) == 'india',
        ),
        hasLength(1),
      );
      expect(
        merged.where(
          (country) => normalizeRecommendedCountryId(country.id) == 'nepal',
        ),
        hasLength(1),
      );
      expect(recommendedCountryName('NP', isMy: false), 'Nepal');
      expect(recommendedCountryName('india', isMy: true), 'အိန္ဒိယ');
    });

    test('featured countries pin to the top of the ISO country list', () {
      // Backend /countries is ~249 alphabetical rows: India/Nepal
      // buried ~100/~160 rows down read as "not showing" on the
      // phone, so Myanmar/India/Nepal/Thailand/Czechia pin first
      // and the rest keep server order, with no duplicates.
      TravelCountry row(String id, String code) =>
          TravelCountry(id: id, code: code, mmName: id, engName: id);
      final merged = withPilgrimageCountries([
        row('afghanistan', 'AF'),
        row('czechia', 'CZ'),
        row('india', 'IN'),
        row('myanmar', 'MM'),
        row('nepal', 'NP'),
        row('thailand', 'TH'),
        row('zimbabwe', 'ZW'),
      ]);
      expect(
        [for (final country in merged) country.id],
        [
          'myanmar',
          'india',
          'nepal',
          'thailand',
          'czechia',
          'afghanistan',
          'zimbabwe',
        ],
      );
      // Offline seed (Myanmar only) still offers India/Nepal up top.
      final offline = withPilgrimageCountries(const [TravelCountry.myanmar]);
      expect(
        [for (final country in offline) country.id],
        ['myanmar', 'india', 'nepal'],
      );
    });

    test('bundled picker cities exist for India/Nepal only', () {
      expect(
        bundledPilgrimageTripCities('india').map((city) => city.id),
        containsAll(['bodh-gaya', 'rajgir', 'varanasi', 'kushinagar']),
      );
      expect(
        bundledPilgrimageTripCities('NP').map((city) => city.id),
        containsAll(['lumbini', 'kapilavastu', 'kathmandu']),
      );
      expect(bundledPilgrimageTripCities('myanmar'), isEmpty);
      for (final city in bundledPilgrimageTripCities('india')) {
        expect(city.countryId, 'india');
        expect(city.available, isTrue);
        expect(city.latitude, isNonZero);
      }
    });

    test('route card only shows for India/Nepal selections', () {
      // Mandalay / Myanmar and other countries: never.
      expect(
        showPilgrimageRouteCard(countryId: 'myanmar', cityId: 'mandalay'),
        isFalse,
      );
      expect(
        showPilgrimageRouteCard(countryId: 'myanmar', cityId: ''),
        isFalse,
      );
      expect(
        showPilgrimageRouteCard(countryId: 'thailand', cityId: ''),
        isFalse,
      );
      expect(showPilgrimageRouteCard(countryId: '', cityId: ''), isFalse);
      // India/Nepal all-cities and pilgrimage cities: yes.
      expect(
        showPilgrimageRouteCard(countryId: 'india', cityId: ''),
        isTrue,
      );
      expect(
        showPilgrimageRouteCard(countryId: 'nepal', cityId: ''),
        isTrue,
      );
      expect(
        showPilgrimageRouteCard(
          countryId: 'india',
          cityId: 'city-bodh-gaya',
        ),
        isTrue,
      );
      expect(
        showPilgrimageRouteCard(countryId: 'nepal', cityId: 'lumbini'),
        isTrue,
      );
      // A non-pilgrimage city, or a city of the other country: no.
      expect(
        showPilgrimageRouteCard(countryId: 'india', cityId: 'city-delhi'),
        isFalse,
      );
      expect(
        showPilgrimageRouteCard(countryId: 'india', cityId: 'city-lumbini'),
        isFalse,
      );
    });
  });
}
