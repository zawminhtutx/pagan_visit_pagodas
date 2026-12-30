import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/widgets/map/transit_stop_search.dart';

void main() {
  TransitStopHit hit(
    String name,
    double lat,
    double lng, {
    List<String> names = const [],
    List<String> routes = const [],
  }) => TransitStopHit(
    name: name,
    point: LatLng(lat, lng),
    names: names,
    routeLabels: routes,
  );

  test('same-name stops at different places all match', () {
    final hits = transitStopSearchHits(
      [
        hit('ဆူးလေ', 16.776, 96.160, routes: ['YBS 1']),
        // Opposite side of the road: same name, a few metres away.
        hit('ဆူးလေ', 16.7762, 96.1601, routes: ['YBS 2']),
        hit('ဗိုလ်ချုပ်စျေး', 16.780, 96.155),
      ],
      'ဆူးလေ',
    );
    expect(hits, hasLength(2));
    expect(hits.every((h) => h.name == 'ဆူးလေ'), isTrue);
  });

  test('same stop on many lines collapses with all line labels', () {
    final hits = transitStopSearchHits(
      [
        hit('Siam', 13.745, 100.534, routes: ['BTS']),
        hit('Siam', 13.745, 100.534, routes: ['MRT']),
        hit('Asok', 13.737, 100.560),
      ],
      'siam',
    );
    expect(hits, hasLength(1));
    expect(hits.single.routeLabels, ['BTS', 'MRT']);
  });

  test('searches both languages, exact before substring', () {
    final hits = transitStopSearchHits(
      [
        hit('Central World', 13.747, 100.539),
        hit(
          'ဗဟို',
          13.740,
          100.530,
          names: ['ဗဟို', 'Central'],
        ),
      ],
      'central',
    );
    expect(hits.map((h) => h.name), ['ဗဟို', 'Central World']);
  });

  test('empty query matches nothing', () {
    expect(
      transitStopSearchHits([hit('Siam', 13.745, 100.534)], '  '),
      isEmpty,
    );
  });
}
