import 'dart:convert';

import 'package:bagan_pilgrimage/local_journey_store.dart';
import 'package:bagan_pilgrimage/main.dart' hide main;
import 'package:bagan_pilgrimage/route_order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('uniquePlaces keeps first occurrence of a looped pagoda id', () {
    const start = Pagoda(
      id: 'start',
      mmName: 'အစ',
      engName: 'Start',
      latitude: 21.16,
      longitude: 94.86,
    );
    const middle = Pagoda(
      id: 'middle',
      mmName: 'အလယ်',
      engName: 'Middle',
      latitude: 21.17,
      longitude: 94.87,
    );
    final data = BaganData(places: const [start, middle], routes: const []);

    expect(
      data.uniquePlaces(['start', 'middle', 'start']).map((place) => place.id),
      ['start', 'middle'],
    );
  });

  test('uniquePlaces can resolve custom pagodas', () {
    const catalog = Pagoda(
      id: 'catalog',
      mmName: 'မူရင်း',
      engName: 'Catalog',
      latitude: 21.16,
      longitude: 94.86,
    );
    const custom = Pagoda(
      id: 'local-1',
      mmName: 'ကိုယ်ပိုင်',
      engName: 'Custom',
      latitude: 21.18,
      longitude: 94.88,
    );
    final data = BaganData(places: const [catalog], routes: const []);

    expect(
      data
          .uniquePlaces(['catalog', 'local-1'], extra: const [custom])
          .map((place) => place.id),
      ['catalog', 'local-1'],
    );
  });

  test('OsrmRoute.parse reads geojson coordinates and distance', () {
    const body = '''
{
  "code": "Ok",
  "routes": [
    {
      "distance": 2500,
      "geometry": {
        "coordinates": [
          [94.86, 21.16],
          [94.87, 21.17]
        ]
      }
    }
  ]
}
''';
    final route = OsrmRoute.parse(body);
    expect(route.distanceKm, 2.5);
    expect(route.points, [
      const LatLng(21.16, 94.86),
      const LatLng(21.17, 94.87),
    ]);
  });

  test('UserJourney round-trips custom places and routes', () {
    final journey = UserJourney.fromJson({
      'visitedPlaceIds': ['a'],
      'favoritePlaceIds': ['b'],
      'notes': {'a': 'မှတ်စု'},
      'historyOverrides': {'a': 'သမိုင်း'},
      'customPlaces': [
        {
          'id': 'local-1',
          'mmName': 'ကိုယ်ပိုင်',
          'engName': 'Custom',
          'latitude': 21.1,
          'longitude': 94.8,
        },
      ],
      'customRoutes': [
        {
          'id': 'local-route-1',
          'name': 'ကိုယ်ပိုင်ခရီး',
          'description': 'စမ်းသပ်',
          'placeIds': ['a', 'local-1'],
        },
      ],
      'savedRouteIds': ['route-1'],
      'routePlaceOrders': {
        'local-route-1': ['local-1', 'a'],
      },
      'activeRouteId': 'route-1',
    });

    final restored = UserJourney.fromJson(journey.toJson());
    expect(restored.visitedPlaceIds.toList(), ['a']);
    expect(restored.favoritePlaceIds.toList(), ['b']);
    expect(restored.notes['a'], 'မှတ်စု');
    expect(restored.customPlaces.single['id'], 'local-1');
    expect(restored.customRoutes.single['placeIds'], ['a', 'local-1']);
    expect(restored.savedRouteIds, {'route-1'});
    expect(restored.routePlaceOrders['local-route-1'], ['local-1', 'a']);
    expect(restored.placeOrderFor('local-route-1', ['a', 'local-1']), [
      'local-1',
      'a',
    ]);
    expect(restored.activeRouteId, 'route-1');
  });

  test('arrange starts at the nearest pagoda to the origin', () {
    const west = Pagoda(
      id: 'west',
      mmName: 'အနောက်',
      engName: 'West',
      latitude: 21.16,
      longitude: 94.85,
    );
    const east = Pagoda(
      id: 'east',
      mmName: 'အရှေ့',
      engName: 'East',
      latitude: 21.16,
      longitude: 94.90,
    );
    const mid = Pagoda(
      id: 'mid',
      mmName: 'အလယ်',
      engName: 'Mid',
      latitude: 21.16,
      longitude: 94.87,
    );
    final ordered = RouteOrder.arrange(
      const [east, west, mid],
      pointOf: (place) => place.point,
      start: const LatLng(21.16, 94.90),
    );
    expect(ordered.map((place) => place.id), ['east', 'mid', 'west']);
  });

  test('visited and favorite ids keep history order after json round-trip', () {
    final journey = UserJourney.fromJson({
      'visitedPlaceIds': ['c', 'a', 'b'],
      'favoritePlaceIds': ['b', 'a'],
    });
    final restored = UserJourney.fromJson(journey.toJson());
    expect(restored.visitedPlaceIds.toList(), ['c', 'a', 'b']);
    expect(restored.favoritePlaceIds.toList(), ['b', 'a']);
  });

  test('uniquePlaces resolves custom pagodas in history order', () {
    const catalog = Pagoda(
      id: 'catalog',
      mmName: 'မူရင်း',
      engName: 'Catalog',
      latitude: 21.16,
      longitude: 94.86,
    );
    const custom = Pagoda(
      id: 'local-1',
      mmName: 'ကိုယ်ပိုင်',
      engName: 'Custom',
      latitude: 21.17,
      longitude: 94.87,
    );
    final data = BaganData(places: const [catalog], routes: const []);
    expect(
      data
          .uniquePlaces(['local-1', 'catalog'], extra: const [custom])
          .map((place) => place.id),
      ['local-1', 'catalog'],
    );
  });

  test('progressFor counts unique visited stops', () {
    final journey = const UserJourney.empty().copyWith(
      visitedPlaceIds: {'a', 'b'},
    );
    final progress = journey.progressFor(['a', 'c', 'a']);
    expect(progress.visited, 1);
    expect(progress.total, 2);
    expect(progress.fraction, 0.5);
    expect(progress.isComplete, isFalse);
  });

  test('fromLocalJson keeps custom route place ids after json round-trip', () {
    final encoded = jsonEncode({
      'id': 'local-route-1',
      'name': 'ကိုယ်ပိုင်ခရီး',
      'description': 'စမ်းသပ်',
      'placeIds': ['a', 'b'],
    });
    final decoded = jsonDecode(encoded) as Map<String, dynamic>;
    final route = TravelRoute.fromLocalJson(decoded);
    expect(route.id, 'local-route-1');
    expect(route.placeIds, ['a', 'b']);
  });

  test('nearby sorts pagodas by distance from origin', () {
    const near = Pagoda(
      id: 'near',
      mmName: 'နီး',
      engName: 'Near',
      latitude: 21.165,
      longitude: 94.870,
    );
    const far = Pagoda(
      id: 'far',
      mmName: 'ဝေး',
      engName: 'Far',
      latitude: 21.20,
      longitude: 94.95,
    );
    final data = BaganData(places: const [far, near], routes: const []);
    expect(
      data
          .nearby(const [far, near], const LatLng(21.165, 94.870))
          .map((place) => place.id),
      ['near', 'far'],
    );
  });
}
