import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/models.dart';

void main() {
  group('PlaceKind.fromId', () {
    test('every canonical id round-trips', () {
      for (final kind in PlaceKind.values) {
        expect(PlaceKind.fromId(kind.id), kind, reason: kind.id);
      }
    });

    test('recommended tourism kinds resolve to themselves, not pagoda', () {
      // Kind strings the backend recommended datasets serve
      // (212 places); before 2026-12-30 most fell through to pagoda.
      expect(PlaceKind.fromId('market'), PlaceKind.market);
      expect(PlaceKind.fromId('beach'), PlaceKind.beach);
      expect(PlaceKind.fromId('nature'), PlaceKind.nature);
      expect(PlaceKind.fromId('historical'), PlaceKind.historical);
      expect(PlaceKind.fromId('castle'), PlaceKind.castle);
      expect(PlaceKind.fromId('palace'), PlaceKind.palace);
      expect(PlaceKind.fromId('island'), PlaceKind.island);
      expect(PlaceKind.fromId('stupa'), PlaceKind.stupa);
      expect(PlaceKind.fromId('museum'), PlaceKind.museum);
      expect(PlaceKind.fromId('viewpoint'), PlaceKind.viewpoint);
      expect(PlaceKind.fromId('park'), PlaceKind.park);
      expect(PlaceKind.fromId('spa'), PlaceKind.spa);
      expect(PlaceKind.fromId('monastery'), PlaceKind.monastery);
      expect(PlaceKind.fromId('church'), PlaceKind.church);
    });

    test('legacy dataset and admin strings map through aliases', () {
      expect(PlaceKind.fromId('temple'), PlaceKind.pagoda);
      expect(PlaceKind.fromId('statue'), PlaceKind.pagoda);
      // Old admin default for a recommended place with no kind.
      expect(PlaceKind.fromId('place'), PlaceKind.other);
      expect(PlaceKind.fromId('landmark'), PlaceKind.historical);
      expect(PlaceKind.fromId('shopping'), PlaceKind.shop);
      expect(PlaceKind.fromId('food'), PlaceKind.restaurant);
      // Business-listing categories are upper-case.
      expect(PlaceKind.fromId('SHOP'), PlaceKind.shop);
      expect(PlaceKind.fromId('RESORT'), PlaceKind.hotel);
      expect(PlaceKind.fromId('CAFE'), PlaceKind.coffee);
      expect(PlaceKind.fromId('KTV'), PlaceKind.bar);
    });

    test('case and separators are normalized', () {
      expect(PlaceKind.fromId(' Market '), PlaceKind.market);
      expect(PlaceKind.fromId('tea-shop'), PlaceKind.teaShop);
      expect(PlaceKind.fromId('street_food'), PlaceKind.streetFood);
      expect(PlaceKind.fromId('guest house'), PlaceKind.guesthouse);
      expect(PlaceKind.fromId('hot springs'), PlaceKind.spa);
    });

    test('unknown, empty and null are other, never pagoda', () {
      // Regression: Bogyoke Aung San Market (kind missing in the
      // Myanmar dataset) and every beach/castle/bridge showed the
      // pagoda icon and label.
      expect(PlaceKind.fromId(null), PlaceKind.other);
      expect(PlaceKind.fromId(''), PlaceKind.other);
      expect(PlaceKind.fromId('   '), PlaceKind.other);
      expect(PlaceKind.fromId('city'), PlaceKind.other);
      expect(PlaceKind.fromId('something-new'), PlaceKind.other);
    });

    test('ids are unique', () {
      final ids = PlaceKind.values.map((kind) => kind.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });
}
