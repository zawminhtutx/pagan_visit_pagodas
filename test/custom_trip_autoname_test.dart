import 'package:flutter_test/flutter_test.dart';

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
}
