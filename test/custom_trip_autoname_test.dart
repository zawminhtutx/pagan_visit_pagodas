import 'package:flutter_test/flutter_test.dart';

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
}
