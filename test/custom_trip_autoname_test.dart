import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/routes/create_custom_route_page.dart';

void main() {
  test('auto trip name lists checked locations in check order', () {
    expect(customTripAutoName(['A', 'B', 'C']), 'A → B → C');
    expect(customTripAutoName(['B', 'A']), 'B → A');
    expect(customTripAutoName(const []), '');
    expect(customTripAutoName([' A ', '', '  ', 'B']), 'A → B');
  });

  test('auto name only rewrites empty or previous auto name', () {
    expect(customTripNameIsAuto('', ''), isTrue);
    expect(customTripNameIsAuto('  ', 'A → B'), isTrue);
    expect(customTripNameIsAuto('A → B', 'A → B'), isTrue);
    // User typed their own name: never overwritten by checking places.
    expect(customTripNameIsAuto('My trip', 'A → B'), isFalse);
    expect(customTripNameIsAuto('A → B edited', 'A → B'), isFalse);
  });

  test('save guard: second Save tap cannot start a second save', () {
    final guard = CustomTripSaveGuard();
    expect(guard.isSaving, isFalse);
    expect(guard.tryBegin(), isTrue);
    expect(guard.isSaving, isTrue);
    // Double tap while the first save is in flight: rejected, so
    // only one Navigator.pop can happen (no black screen).
    expect(guard.tryBegin(), isFalse);
    guard.reset();
    expect(guard.isSaving, isFalse);
    expect(guard.tryBegin(), isTrue);
  });

  test('map picker: whole-country recommended plus own locations', () {
    const recommended = [
      RecommendedPlace(
        id: 'y1',
        cityId: 'city-yangon',
        mmName: 'ရွှေတိဂုံ',
        engName: 'Shwedagon',
        latitude: 16.7983,
        longitude: 96.1496,
        catalogCityId: 'yangon',
      ),
      RecommendedPlace(
        id: 'm1',
        cityId: 'city-mandalay',
        mmName: 'မန္တလေးတောင်',
        engName: 'Mandalay Hill',
        latitude: 21.9912,
        longitude: 96.1078,
        catalogCityId: 'mandalay',
      ),
      RecommendedPlace(
        id: 'b1',
        cityId: 'city-bangkok',
        mmName: 'ဘန်ကောက်',
        engName: 'Bangkok place',
        latitude: 13.7563,
        longitude: 100.5018,
        catalogCityId: 'bangkok',
        countryId: 'thailand',
      ),
    ];
    const own = Pagoda(
      id: 'local-1',
      mmName: 'ကိုယ်ပိုင်နေရာ',
      engName: 'My place',
      latitude: 16.84,
      longitude: 96.17,
      cityId: 'yangon',
    );
    // Selected city Yangon, country stored as ISO MM: picker still
    // shows every Myanmar recommended place + own, no Thailand.
    final places = tripPickerPlaces(
      catalog: const [],
      extra: const [own],
      recommended: recommended,
      cityId: '',
      countryId: 'MM',
    );
    expect(
      places.map((place) => place.id),
      containsAll(['recommended-y1', 'recommended-m1', 'local-1']),
    );
    expect(places.map((place) => place.id), isNot(contains('recommended-b1')));
  });

  test('country/city defaults prioritize GPS over browsing selection', () {
    const gps = TripCity(
      id: 'bangkok',
      mmName: 'ဘန်ကောက်',
      engName: 'Bangkok',
      latitude: 13.7563,
      longitude: 100.5018,
      countryId: 'thailand',
    );
    const browsing = TripCity(
      id: 'yangon',
      mmName: 'ရန်ကုန်',
      engName: 'Yangon',
      latitude: 16.8409,
      longitude: 96.1735,
    );
    final gpsDefault = customTripDefaultCountryCity(
      gpsCity: gps,
      selectedCity: browsing,
      selectedCountryId: 'myanmar',
    );
    expect(gpsDefault.countryId, 'thailand');
    expect(gpsDefault.cityId, 'bangkok');
    final fallback = customTripDefaultCountryCity(
      selectedCity: browsing,
      selectedCountryId: 'thailand',
    );
    expect(fallback.countryId, 'myanmar');
    expect(fallback.cityId, 'yangon');
    expect(customTripDefaultCountryCity().countryId, 'myanmar');
  });

  test('city select merges all sources, dedupes, nearest GPS first', () {
    const yangon = TripCity(
      id: 'yangon',
      mmName: 'ရန်ကုန်',
      engName: 'Yangon',
      latitude: 16.8409,
      longitude: 96.1735,
    );
    const mandalay = TripCity(
      id: 'mandalay',
      mmName: 'မန္တလေး',
      engName: 'Mandalay',
      latitude: 21.9588,
      longitude: 96.0891,
    );
    const bangkok = TripCity(
      id: 'bangkok',
      mmName: 'ဘန်ကောက်',
      engName: 'Bangkok',
      latitude: 13.7563,
      longitude: 100.5018,
      countryId: 'thailand',
    );
    final cities = customTripCitiesForCountry(
      local: const [mandalay, yangon, bangkok],
      remote: const [yangon],
      recommended: const [
        RecommendedCity(
          id: 'city-yangon',
          mmName: 'ရန်ကုန်',
          engName: 'Yangon',
          latitude: 16.84,
          longitude: 96.17,
          catalogCityId: 'yangon',
        ),
        RecommendedCity(
          id: 'city-bago',
          mmName: 'ပဲခူး',
          engName: 'Bago',
          latitude: 17.335,
          longitude: 96.4797,
        ),
      ],
      countryId: 'MM',
      origin: const LatLng(16.85, 96.17),
    );
    expect(cities.map((city) => city.id), ['yangon', 'bago', 'mandalay']);
  });
}
