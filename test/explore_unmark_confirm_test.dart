import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/screens/explore/place_filter.dart';

void main() {
  group('shouldConfirmPlaceUnmark', () {
    test('want-to-go tab asks before unmarking', () {
      expect(
        shouldConfirmPlaceUnmark(
          tab: PlaceStateFilter.wantToGo,
          currentlyMarked: true,
        ),
        isTrue,
      );
    });

    test('visited tab asks before unmarking', () {
      expect(
        shouldConfirmPlaceUnmark(
          tab: PlaceStateFilter.visited,
          currentlyMarked: true,
        ),
        isTrue,
      );
    });

    test('marking never asks', () {
      for (final tab in PlaceStateFilter.values) {
        expect(
          shouldConfirmPlaceUnmark(tab: tab, currentlyMarked: false),
          isFalse,
          reason: '$tab',
        );
      }
    });

    test('not-visited tab keeps one-tap unmark', () {
      expect(
        shouldConfirmPlaceUnmark(
          tab: PlaceStateFilter.notVisited,
          currentlyMarked: true,
        ),
        isFalse,
      );
      expect(
        shouldConfirmPlaceUnmark(
          tab: PlaceStateFilter.all,
          currentlyMarked: true,
        ),
        isFalse,
      );
    });
  });
}
