import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/city_catalog.dart';
import 'package:bagan_pilgrimage/models/country_catalog.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';

void main() {
  test('TravelCountry parses the backend shape and defaults to Myanmar', () {
    final country = TravelCountry.fromJson({
      'id': 'thailand',
      'code': 'TH',
      'mmName': 'ထိုင်း',
      'engName': 'Thailand',
      'cityCount': 3,
    });
    expect(country.id, 'thailand');
    expect(country.displayName, 'ထိုင်း');
    expect(country.cityCount, 3);
    expect(TravelCountry.myanmar.id, TravelCountry.defaultCountryId);
  });

  test('cities without a country field are Myanmar (old backend/cache)', () {
    final catalog = CityCatalog.fromJson({
      'id': 'bagan',
      'mmName': 'ပုဂံ',
      'engName': 'Bagan',
      'latitude': 21.17,
      'longitude': 94.86,
      'places': [],
      'routes': [],
    });
    expect(catalog.city.countryId, 'myanmar');
    expect(catalog.toJson()['countryId'], 'myanmar');

    final withCountry = CityCatalog.fromJson({
      'id': 'bangkok',
      'countryId': 'thailand',
      'country': {'id': 'thailand', 'mmName': 'ထိုင်း', 'engName': 'Thailand'},
      'mmName': 'ဘန်ကောက်',
      'engName': 'Bangkok',
      'latitude': 13.75,
      'longitude': 100.5,
      'places': [],
      'routes': [],
    });
    expect(withCountry.city.countryId, 'thailand');
  });

  test('citiesMatching filters by country, default list is Myanmar', () {
    final myanmar = citiesMatching('', countryId: 'myanmar');
    expect(myanmar.any((city) => city.id == 'bagan'), isTrue);
    expect(
      myanmar.every((city) => city.countryId == 'myanmar'),
      isTrue,
    );
    expect(citiesMatching('', countryId: 'thailand'), isEmpty);
  });
}
