import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/business_place.dart';
import 'package:bagan_pilgrimage/services/business_places.dart';

void main() {
  group('BusinessPlace parsing', () {
    test('parses the contract shape, numeric id and string coords', () {
      final places = BusinessPlace.parseList({
        'items': [
          {
            'id': 7,
            'name': 'Golden Resort',
            'category': 'RESORT',
            'latitude': '21.17',
            'longitude': 94.86,
            'city': 'Bagan',
            'country': 'Myanmar',
            'phone': '09123456789',
            'photoUrl': 'https://example.com/resort.jpg',
            'description': 'River view rooms',
            'paidUntil': '2999-01-01T00:00:00.000Z',
            'active': true,
          },
        ],
      });
      expect(places, hasLength(1));
      final place = places.single;
      expect(place.id, '7');
      expect(place.category, 'RESORT');
      expect(place.latitude, closeTo(21.17, 0.0001));
      expect(place.hasLocation, isTrue);
      expect(place.hasPhone, isTrue);
      expect(place.hasPhoto, isTrue);
    });

    test('drops inactive, expired and nameless rows; tolerates junk', () {
      final places = BusinessPlace.parseList(
        {
          'items': [
            {'id': 'a', 'name': 'Off', 'category': 'SHOP', 'active': false},
            {
              'id': 'b',
              'name': 'Expired',
              'category': 'KTV',
              'paidUntil': '2000-01-01T00:00:00.000Z',
              'active': true,
            },
            {'id': 'c', 'name': '  ', 'category': 'CAFE', 'active': true},
            'not-a-map',
            {
              'id': 'd',
              'name': 'No Coords Cafe',
              'category': 'cafe',
              'active': true,
            },
          ],
        },
        now: DateTime.utc(2026, 12, 30),
      );
      expect(places.map((place) => place.id), ['d']);
      expect(places.single.category, 'CAFE');
      expect(places.single.hasLocation, isFalse);
      expect(BusinessPlace.parseList(null), isEmpty);
      expect(BusinessPlace.parseList({'items': 'nope'}), isEmpty);
    });

    test('city matching accepts id, English and Burmese keys', () {
      const place = BusinessPlace(
        id: '1',
        name: 'Shop',
        category: 'SHOP',
        city: 'Yangon',
        country: 'Myanmar',
      );
      expect(place.matchesCityKeys(['Yangon', 'yangon', 'ရန်ကုန်']), isTrue);
      expect(place.matchesCityKeys(['Bagan', 'bagan']), isFalse);
      expect(place.matchesCountryKey('myanmar'), isTrue);
      expect(place.matchesCountryKey('thailand'), isFalse);
    });

    test('advertise contact is the admin placeholder number', () {
      expect(BusinessPlacesService.adminPhone, '092053454');
    });
  });
}
