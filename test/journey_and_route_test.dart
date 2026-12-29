import 'dart:convert';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  setUp(() {
    CityRegistry.setCustom(const []);
    CatalogRegistry.reset();
  });
  test('mergeUnique hides shared copy of the same local place', () {
    const local = Pagoda(
      id: 'local-1',
      mmName: 'ဆိုင်',
      engName: 'Shop',
      latitude: 16.8,
      longitude: 96.15,
      clientId: 'local-1',
    );
    const shared = Pagoda(
      id: 'server-uuid',
      mmName: 'ဆိုင်',
      engName: 'Shop',
      latitude: 16.8,
      longitude: 96.15,
      authorId: 'user-1',
      authorName: 'ကိုကို',
      clientId: 'local-1',
    );
    expect(
      Pagoda.mergeUnique([local, shared]).map((place) => place.id),
      ['local-1'],
    );
  });

  test('auto route waypoints are not user-saved places', () {
    const waypoint = Pagoda(
      id: 'local-from-post-1-2',
      mmName: 'မှတ်တိုင် 3',
      engName: '',
      latitude: 16.8,
      longitude: 96.15,
    );
    const serverCopy = Pagoda(
      id: 'server-uuid',
      mmName: 'မှတ်တိုင် 3',
      engName: '',
      latitude: 16.8,
      longitude: 96.15,
      authorId: 'user-1',
      clientId: 'local-from-post-1-2',
    );
    const userPlace = Pagoda(
      id: 'local-123',
      mmName: 'ဆိုင်',
      engName: 'Shop',
      latitude: 16.8,
      longitude: 96.15,
    );
    expect(waypoint.isAutoRouteWaypoint, isTrue);
    expect(serverCopy.isAutoRouteWaypoint, isTrue);
    expect(userPlace.isAutoRouteWaypoint, isFalse);
  });

  test('legacy trip points group into their trip unit', () {
    final journey = UserJourney.fromJson({
      'customPlaces': [
        {
          'id': 'local-from-post1-0',
          'mmName': 'စမှတ်',
          'engName': '',
          'latitude': 16.8,
          'longitude': 96.15,
          'cityId': 'yangon',
        },
        {
          'id': 'local-from-post1-1',
          'mmName': 'ဆုံးမှတ်',
          'engName': '',
          'latitude': 16.81,
          'longitude': 96.16,
          'cityId': 'yangon',
        },
        {
          'id': 'local-from-post2-1',
          'mmName': 'မှတ်တိုင် 2',
          'engName': '',
          'latitude': 16.82,
          'longitude': 96.17,
          'cityId': 'yangon',
        },
        {
          'id': 'local-from-post2-0',
          'mmName': 'စမှတ်',
          'engName': '',
          'latitude': 16.83,
          'longitude': 96.18,
          'cityId': 'yangon',
        },
        {
          'id': 'local-123',
          'mmName': 'ကိုယ်ပိုင်နေရာ',
          'engName': 'Mine',
          'latitude': 16.84,
          'longitude': 96.19,
          'cityId': 'yangon',
        },
      ],
      'customRoutes': [
        {
          'id': 'local-route-from-post1',
          'name': 'မျှဝေခရီးစဉ်',
          'description': '',
          'placeIds': ['local-from-post1-0', 'local-from-post1-1'],
          'cityId': 'yangon',
          'sourcePostId': 'post1',
        },
      ],
    });
    final grouped = JourneyStore.groupTripPoints(journey);
    // Only the genuine user place stays an individual place.
    expect(grouped.customPlaces.map((place) => place['id']), ['local-123']);
    // Referenced points embed in their route; orphans group into one
    // synthesized trip, ordered start -> end.
    expect(grouped.customRoutes.length, 2);
    final route = TravelRoute.fromLocalJson(grouped.customRoutes.first);
    expect(route.waypoints.map((place) => place.mmName), [
      'စမှတ်',
      'ဆုံးမှတ်',
    ]);
    final orphan = TravelRoute.fromLocalJson(grouped.customRoutes.last);
    expect(orphan.id, 'local-route-from-post2');
    expect(orphan.sourcePostId, 'post2');
    expect(orphan.placeIds, ['local-from-post2-0', 'local-from-post2-1']);
    expect(orphan.waypoints.length, 2);
    // Stops still resolve, and grouping is idempotent.
    expect(
      grouped.placeExtras.map((place) => place.id),
      containsAll([
        'local-123',
        'local-from-post1-0',
        'local-from-post2-1',
      ]),
    );
    final again = JourneyStore.groupTripPoints(grouped);
    expect(again.customPlaces.length, 1);
    expect(again.customRoutes.length, 2);
    // Embedded waypoints round-trip through local json.
    final restored = TravelRoute.fromLocalJson(route.toLocalJson());
    expect(restored.waypoints.map((place) => place.id), route.placeIds);
    expect(restored.sourcePostId, 'post1');
  });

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

  test('fromLocalJson reads place kind and defaults to pagoda', () {
    final plain = Pagoda.fromLocalJson({
      'id': 'local-1',
      'mmName': 'ကိုယ်ပိုင်',
      'engName': 'Custom',
      'latitude': 21.1,
      'longitude': 94.8,
    });
    final coffee = Pagoda.fromLocalJson({
      'id': 'local-2',
      'kind': 'coffee',
      'mmName': 'ကော်ဖီ',
      'engName': 'Cafe',
      'latitude': 21.1,
      'longitude': 94.8,
    });
    expect(plain.kind, PlaceKind.pagoda);
    expect(coffee.kind, PlaceKind.coffee);
    expect(PlaceKind.fromId('restaurant').label, 'စားသောက်ဆိုင်');
    expect(PlaceKind.fromId('hospital').group, PlaceGroup.health);
    expect(PlaceKind.fromId('unknown'), PlaceKind.pagoda);
    expect(PlaceKind.matching('ကော်ဖီ'), contains(PlaceKind.coffee));
    expect(PlaceKind.values.length, greaterThan(30));
  });

  test('custom place edit keeps id and updates kind in local json', () {
    const place = Pagoda(
      id: 'local-1',
      mmName: 'ကော်ဖီဆိုင်',
      engName: 'Cafe',
      latitude: 21.16,
      longitude: 94.86,
      kind: PlaceKind.coffee,
    );
    expect(place.isCustom, isTrue);
    final edited = Pagoda.fromLocalJson({
      ...place.toLocalJson(),
      'kind': 'hotel',
      'mmName': 'ဟိုတယ်',
    });
    expect(edited.id, 'local-1');
    expect(edited.kind, PlaceKind.hotel);
    expect(edited.mmName, 'ဟိုတယ်');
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
    expect(route.isCustom, isTrue);
  });

  test('citiesMatching filters by name and sorts nearest first', () {
    final bagan = citiesMatching('ပုဂံ').single;
    expect(bagan.id, 'bagan');
    expect(bagan.available, isTrue);
    final fromBagan = citiesMatching(
      '',
      origin: const LatLng(21.1717, 94.8585),
    );
    expect(fromBagan.first.id, 'bagan');
    expect(fromBagan.map((city) => city.id), isNot(contains('missing')));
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

  test('AppUserData treats a missing city pick as not selected', () {
    final app = AppUserData.fromJson({
      'activeCityId': 'bagan',
      'cities': {'bagan': <String, dynamic>{}},
    });
    expect(app.hasSelectedCity, isFalse);
    expect(AppUserData.fromJson(app.toJson()).hasSelectedCity, isFalse);
    final picked = app.copyWith(hasSelectedCity: true, activeCityId: 'yangon');
    expect(picked.hasSelectedCity, isTrue);
    expect(picked.activeCityId, 'yangon');
  });

  test('AppUserData migrates a flat Bagan file into city-scoped v5', () {
    final app = AppUserData.fromJson({
      'visitedPlaceIds': ['ananda'],
      'customPlaces': [
        {'id': 'local-1', 'mmName': 'ကော်ဖီ', 'engName': 'Cafe'},
      ],
    });
    expect(app.activeCityId, 'bagan');
    expect(app.journeyFor('bagan').visitedPlaceIds, {'ananda'});
    expect(app.journeyFor('yangon').customPlaces, isEmpty);
    final encoded = app.toJson();
    expect(encoded['version'], 8);
    expect(encoded['pendingSync'], isTrue);
    expect((encoded['cities'] as Map).containsKey('bagan'), isTrue);
  });

  test('AppUserData keeps other-city places isolated from Bagan', () {
    const bagan = UserJourney.empty();
    final yangon = const UserJourney.empty().copyWith(
      customPlaces: [
        {
          'id': 'local-ygn',
          'mmName': 'ရွှေတိဂုံ',
          'cityId': 'yangon',
          'syncStatus': 'local',
        },
      ],
    );
    final app = AppUserData(
      activeCityId: 'yangon',
      cities: {'bagan': bagan, 'yangon': yangon},
    );
    expect(app.journeyFor('yangon').customPlaces.single['id'], 'local-ygn');
    expect(app.journeyFor('bagan').customPlaces, isEmpty);
    final restored = AppUserData.fromJson(app.toJson());
    expect(restored.activeCityId, 'yangon');
    expect(restored.journeyFor('yangon').customPlaces.single['cityId'], 'yangon');
    expect(restored.journeyFor('mandalay').customPlaces, isEmpty);
  });

  test('non-Bagan cities have no catalog but keep a map center', () {
    final yangon = cityById('yangon')!;
    expect(yangon.hasCatalog, isFalse);
    expect(cityById('bagan')!.hasCatalog, isTrue);
    expect(yangon.point.latitude, closeTo(16.8409, 0.001));
  });

  test('custom cities stay local and do not duplicate built-in catalog', () {
    const custom = TripCity(
      id: 'local-city-1',
      mmName: 'ကျိုင်းတုံ',
      engName: 'Kengtung',
      latitude: 21.291,
      longitude: 99.606,
    );
    CityRegistry.setCustom([custom]);
    expect(cityById('local-city-1')?.mmName, 'ကျိုင်းတုံ');
    expect(custom.isCustom, isTrue);
    expect(cityById('bagan')!.isCustom, isFalse);
    expect(citiesMatching('ကျိုင်း').single.id, 'local-city-1');
    expect(citiesMatching('ပုဂံ').single.id, 'bagan');
    final app = AppUserData.fromJson({
      'activeCityId': 'local-city-1',
      'customCities': [custom.toLocalJson()],
      'cities': <String, dynamic>{},
    });
    expect(app.customCities.single['id'], 'local-city-1');
    expect(AppUserData.fromJson(app.toJson()).customCities.single['engName'], 'Kengtung');
  });

  test('AppUserData keeps profile and public travel posts', () {
    final post = TravelPost(
      id: 'post-1',
      title: 'နံနက်ခရီး',
      caption: 'အာနန္ဒာမှ စခဲ့သည်',
      visibility: PostVisibility.public,
      createdAt: DateTime.utc(2026, 12, 26, 7),
      mode: TransportMode.walk,
      stops: const [
        ItineraryStop(id: 'ananda', name: 'အာနန္ဒာ', subtitle: 'Ananda'),
        ItineraryStop(id: 'shwezigon', name: 'ရွှေစည်းခုံ'),
      ],
      authorName: 'မောင်ခရီး',
      authorUsername: 'mgk',
    );
    const profile = UserProfileData(
      displayName: 'မောင်ခရီး',
      username: 'mgk',
      city: 'ပုဂံ',
    );
    final app = AppUserData(
      activeCityId: 'bagan',
      cities: const {},
      profile: profile,
      posts: [post],
    );
    final roundTrip = AppUserData.fromJson(app.toJson());
    expect(roundTrip.profile.username, 'mgk');
    expect(roundTrip.posts.single.isPublic, isTrue);
    expect(roundTrip.posts.single.visibility, PostVisibility.public);
    expect(PostVisibility.private, isNot(PostVisibility.public));
    expect(
      TravelPost.fromServerTrip({
        'id': 'srv-like',
        'title': 'Liked walk',
        'visibility': 'PUBLIC',
        'mode': 'WALK',
        'liked': true,
        'likeCount': 4,
        'commentCount': 2,
        'user': {'name': 'Aye'},
      }).likeCount,
      4,
    );
    expect(
      TravelPost.fromServerTrip({
        'id': 'srv-like',
        'title': 'Liked walk',
        'visibility': 'PUBLIC',
        'mode': 'WALK',
        'liked': true,
        'likeCount': 4,
        'user': {'name': 'Aye'},
      }).reaction,
      '👍',
    );
    expect(roundTrip.posts.single.stops.map((stop) => stop.name), [
      'အာနန္ဒာ',
      'ရွှေစည်းခုံ',
    ]);
    expect(
      TravelPost.fromServerTrip({
        'id': 'srv-track',
        'title': 'Tracked walk',
        'visibility': 'PUBLIC',
        'mode': 'WALK',
        'caption': 'ညနေခရီး',
        'media': [
          {'url': 'https://img.example/a.jpg', 'type': 'IMAGE'},
        ],
        'trackPoints': [
          {'latitude': 21.17, 'longitude': 94.86},
          {'lat': 21.18, 'lng': 94.87},
        ],
        'user': {'name': 'Aye'},
      }).path.map((point) => point.latitude).toList(),
      [21.17, 21.18],
    );
    expect(
      TravelPost.fromServerTrip({
        'id': 'srv-1',
        'title': 'Sunset walk',
        'visibility': 'PUBLIC',
        'mode': 'WALK',
        'durationSec': 90,
        'distanceM': 400,
        'user': {'name': 'Aye'},
        'tags': [
          {'name': 'အာနန္ဒာ'},
          {'name': 'ဓမ္မရံကြီး'},
        ],
      }).stops.map((stop) => stop.name),
      ['အာနန္ဒာ', 'ဓမ္မရံကြီး'],
    );
  });

  test('Google Sign-In keeps Travel Note web client and this app Android SHA', () {
    expect(
      GoogleAuth.webClientId,
      '1045153833295-mbqckaa62napsqhlo8jbq40k63cv4vpv.apps.googleusercontent.com',
    );
    expect(
      GoogleAuth.androidClientId,
      '1045153833295-cp58ifl54i6c64oia86bvv3egnu8m12j.apps.googleusercontent.com',
    );
    expect(GoogleAuth.androidPackage, 'com.baganpilgrimage.bagan_pilgrimage');
    expect(
      GoogleAuth.androidSetupMessage,
      contains('release SHA-1'),
    );
    expect(GoogleAuth.androidSetupMessage, contains(GoogleAuth.releaseSha1));
  });

  test('SavedAccount round-trips login fields for account switching', () {
    const account = SavedAccount(
      userId: 'u1',
      email: 'a@b.com',
      name: 'Aung',
      token: 'tok',
      provider: 'google',
      avatarUrl: 'https://example.com/a.png',
    );
    final restored = SavedAccount.fromJson(account.toJson());
    expect(restored.userId, 'u1');
    expect(restored.email, 'a@b.com');
    expect(restored.displayName, 'Aung');
    expect(restored.token, 'tok');
  });

  test('Render is the default API and local URLs are treated as legacy', () {
    expect(
      AppSettings.defaultApiBaseUrl,
      'https://travel-note-4cr8.onrender.com/api/v1',
    );
    expect(AppSettings.isLegacyLocalUrl('http://10.0.2.2:3000/api/v1'), isTrue);
    expect(
      AppSettings.isLegacyLocalUrl(
        'https://travel-note-4cr8.onrender.com/api/v1',
      ),
      isFalse,
    );
    expect(
      TravelPost(
        id: 'p1',
        title: 'ညနေခရီး',
        visibility: PostVisibility.private,
        createdAt: DateTime.utc(2026, 12, 26),
        mode: TransportMode.walk,
      ).needsSync,
      isTrue,
    );
  });

  test('formatClock always uses 00:00:00', () {
    expect(TripLog.formatClock(Duration.zero), '00:00:00');
    expect(TripLog.formatClock(const Duration(seconds: 9)), '00:00:09');
    expect(TripLog.formatClock(const Duration(minutes: 3, seconds: 5)), '00:03:05');
    expect(TripLog.formatClock(const Duration(hours: 1, minutes: 2, seconds: 3)), '01:02:03');
  });

  test('TransportMode falls back to car and keeps pause thresholds', () {
    expect(TransportMode.fromId('motorcycle').label, 'ဆိုင်ကယ်');
    expect(TransportMode.fromId('unknown'), TransportMode.car);
    expect(TransportMode.walk.pauseAfter, const Duration(seconds: 10));
  });

  test('TripLog round-trips media in capture order', () {
    final started = DateTime.utc(2026, 12, 26, 6);
    final log = TripLog.start(
      id: 'trip-1',
      routeId: 'route-1',
      routeName: 'နံနက်ခရီး',
      mode: TransportMode.motorcycle,
      now: started,
    );
    final withMedia = TripEngine.addMedia(
      TripEngine.addMedia(
        log,
        TripMedia(
          id: 'm2',
          kind: TripMediaKind.video,
          relativePath: 'trip-1/b.mp4',
          capturedAt: started.add(const Duration(minutes: 12)),
          latitude: 21.17,
          longitude: 94.87,
        ),
      ),
      TripMedia(
        id: 'm1',
        kind: TripMediaKind.photo,
        relativePath: 'trip-1/a.jpg',
        capturedAt: started.add(const Duration(minutes: 5)),
        latitude: 21.16,
        longitude: 94.86,
      ),
    );
    final restored = TripLog.fromJson(withMedia.toJson());
    expect(restored.mode, TransportMode.motorcycle);
    expect(restored.timeline.map((item) => item.id), ['m1', 'm2']);
    expect(restored.timeline.first.hasLocation, isTrue);
  });

  test('TripEngine auto-pauses when still then resumes when moving', () {
    final start = DateTime.utc(2026, 12, 26, 6);
    var log = TripLog.start(
      id: 'trip-2',
      routeId: 'route-1',
      routeName: 'လမ်းလျှောက်',
      mode: TransportMode.walk,
      now: start,
    );
    const origin = LatLng(21.16, 94.86);
    log = TripEngine.begin(log, start);
    expect(log.status, TripStatus.tracking);
    log = TripEngine.ingest(
      log,
      TripSample(point: origin, at: start, speedMps: 1.2, accuracyMeters: 5),
    );
    expect(log.status, TripStatus.tracking);
    expect(log.track, isNotEmpty);

    log = TripEngine.ingest(
      log,
      TripSample(
        point: origin,
        at: start.add(const Duration(seconds: 1)),
        speedMps: 0,
        accuracyMeters: 5,
      ),
    );
    expect(log.stillSince, isNotNull);
    expect(log.status, TripStatus.tracking);

    log = TripEngine.ingest(
      log,
      TripSample(
        point: origin,
        at: start.add(const Duration(seconds: 12)),
        speedMps: 0,
        accuracyMeters: 5,
      ),
    );
    expect(log.status, TripStatus.paused);
    expect(log.autoPaused, isTrue);

    log = TripEngine.ingest(
      log,
      TripSample(
        point: const LatLng(21.161, 94.861),
        at: start.add(const Duration(seconds: 20)),
        speedMps: 1.4,
        accuracyMeters: 5,
      ),
    );
    expect(log.status, TripStatus.tracking);
    expect(log.distanceMeters, greaterThan(8));
  });

  test('UserJourney keeps tripLogs after json round-trip', () {
    final journey = UserJourney.fromJson({
      'tripLogs': [
        {
          'id': 'trip-1',
          'routeId': 'route-1',
          'routeName': 'နံနက်ခရီး',
          'mode': 'car',
          'startedAt': '2026-12-26T06:00:00Z',
          'status': 'tracking',
          'distanceMeters': 1500,
        },
      ],
    });
    final restored = UserJourney.fromJson(journey.toJson());
    expect(restored.openTrip?.id, 'trip-1');
    expect(restored.tripsFor('route-1').single.distanceKm, 1.5);
  });

  test('AppUserData finds a live started trip across cities', () {
    const ready = AppUserData(
      activeCityId: 'bagan',
      cities: {
        'bagan': UserJourney.empty(),
      },
    );
    expect(ready.liveTrip, isNull);
    expect(TripKeepAlive.shouldRun(ready.liveTrip?.log), isFalse);

    final app = AppUserData(
      activeCityId: 'bagan',
      cities: {
        'bagan': const UserJourney.empty(),
        'mandalay': UserJourney.fromJson({
          'tripLogs': [
            {
              'id': 'trip-live',
              'routeId': 'route-1',
              'routeName': 'ညနေခရီး',
              'mode': 'car',
              'startedAt': '2026-12-26T06:00:00Z',
              'status': 'tracking',
            },
          ],
        }),
      },
    );
    expect(app.liveTrip?.cityId, 'mandalay');
    expect(app.liveTrip?.log.id, 'trip-live');
    expect(TripKeepAlive.shouldRun(app.liveTrip?.log), isTrue);
  });

  test('TripEngine does not ingest until start and can trim a track', () {
    final start = DateTime.utc(2026, 12, 26, 7);
    var log = TripLog.start(
      id: 'trip-3',
      routeId: 'route-1',
      routeName: 'trim',
      mode: TransportMode.car,
      now: start,
    );
    log = TripEngine.ingest(
      log,
      TripSample(
        point: const LatLng(21.16, 94.86),
        at: start,
        speedMps: 5,
        accuracyMeters: 5,
      ),
    );
    expect(log.status, TripStatus.ready);
    expect(log.track, isEmpty);

    log = TripEngine.begin(log, start);
    const a = LatLng(21.16, 94.86);
    const b = LatLng(21.17, 94.86);
    const c = LatLng(21.18, 94.86);
    log = TripEngine.ingest(
      log,
      TripSample(point: a, at: start, speedMps: 5, accuracyMeters: 5),
    );
    log = TripEngine.ingest(
      log,
      TripSample(
        point: b,
        at: start.add(const Duration(minutes: 2)),
        speedMps: 8,
        accuracyMeters: 5,
      ),
    );
    log = TripEngine.ingest(
      log,
      TripSample(
        point: c,
        at: start.add(const Duration(minutes: 4)),
        speedMps: 8,
        accuracyMeters: 5,
      ),
    );
    expect(log.track.length, 3);
    final trimmed = TripEngine.trimTrack(log, 1, 2);
    expect(trimmed.track.length, 2);
    expect(trimmed.track.first.point, b);
    expect(trimmed.distanceMeters, lessThan(log.distanceMeters));
  });

  test('TripEngine skips auto-pause when disabled', () {
    final start = DateTime.utc(2026, 12, 26, 8);
    var log = TripEngine.begin(
      TripLog.start(
        id: 'trip-4',
        routeId: 'route-1',
        routeName: 'walk',
        mode: TransportMode.walk,
        now: start,
      ),
      start,
    );
    const origin = LatLng(21.16, 94.86);
    log = TripEngine.ingest(
      log,
      TripSample(point: origin, at: start, speedMps: 1, accuracyMeters: 5),
    );
    log = TripEngine.ingest(
      log,
      TripSample(
        point: origin,
        at: start.add(const Duration(seconds: 1)),
        speedMps: 0,
        accuracyMeters: 5,
      ),
      autoPause: false,
    );
    log = TripEngine.ingest(
      log,
      TripSample(
        point: origin,
        at: start.add(const Duration(seconds: 20)),
        speedMps: 0,
        accuracyMeters: 5,
      ),
      autoPause: false,
    );
    expect(log.status, TripStatus.tracking);
  });

  test('server catalog JSON loads places and recommended routes', () {
    final catalog = CityCatalog.fromJson({
      'id': 'inle',
      'mmName': 'အင်းလေး',
      'engName': 'Inle Lake',
      'latitude': 20.55,
      'longitude': 96.91,
      'places': [
        {
          'id': 'inle-phaungdawoo',
          'mmName': 'ဖောင်တော်ဦး',
          'engName': 'Phaung Daw Oo',
          'latitude': 20.55,
          'longitude': 96.91,
        },
      ],
      'details': [
        {'id': 'inle-phaungdawoo', 'description': 'အင်းလေးကန်'},
      ],
      'routes': [
        {
          'id': 'inle-day-1',
          'name': 'အင်းလေး ခရီးစဉ် ၁',
          'description': 'ကန်ပေါ်ခရီး',
          'placeIds': ['inle-phaungdawoo'],
        },
      ],
    });
    expect(catalog.city.id, 'inle');
    expect(catalog.places.single.mmName, 'ဖောင်တော်ဦး');
    expect(catalog.places.single.cityId, 'inle');
    expect(catalog.places.single.description, 'အင်းလေးကန်');
    expect(catalog.routes.single.name, 'အင်းလေး ခရီးစဉ် ၁');
    expect(catalog.routes.single.placeIds, ['inle-phaungdawoo']);
  });

  test('server catalogs overlay Bagan base data and filter by city', () {
    const baganPlace = Pagoda(
      id: 'ananda',
      mmName: 'အာနန္ဒာ',
      engName: 'Ananda',
      latitude: 21.17,
      longitude: 94.86,
    );
    const baganRoute = TravelRoute(
      id: 'bagan-1',
      name: 'ခရီးစဉ် - ၁',
      description: '',
      placeIds: ['ananda'],
    );
    final bundled = BaganData(places: const [baganPlace], routes: const [baganRoute]);
    final catalog = CityCatalog.fromJson({
      'id': 'yangon',
      'mmName': 'ရန်ကုန်',
      'engName': 'Yangon',
      'latitude': 16.84,
      'longitude': 96.17,
      'places': [
        {
          'id': 'shwedagon',
          'mmName': 'ရွှေတိဂုံ',
          'engName': 'Shwedagon',
          'latitude': 16.798,
          'longitude': 96.149,
        },
      ],
      'routes': [
        {
          'id': 'yangon-day-1',
          'name': 'ရန်ကုန် ခရီးစဉ် ၁',
          'description': 'မြို့လည်ခရီး',
          'placeIds': ['shwedagon'],
        },
      ],
    });
    CatalogRegistry.apply([catalog.city]);
    final merged = BaganRepository.merge(bundled, [catalog]);
    expect(cityById('yangon')!.hasCatalog, isTrue);
    expect(merged.forCity('bagan').routes.single.id, 'bagan-1');
    expect(merged.forCity('yangon').places.single.mmName, 'ရွှေတိဂုံ');
    expect(merged.forCity('yangon').routes.single.name, 'ရန်ကုန် ခရီးစဉ် ၁');
    expect(merged.forCity('mandalay').routes, isEmpty);
  });

  test('Bagan base comes from Recommended Bagan only', () {
    final base = BaganRepository.baganBaseFromRecommended(const [
      RecommendedPlace(
        id: 'place-009',
        cityId: 'city-bagan',
        catalogCityId: 'bagan',
        mmName: 'အာနန္ဒာဘုရား',
        engName: 'Ananda Temple',
        latitude: 21.1709,
        longitude: 94.8675,
        kind: 'pagoda',
      ),
      RecommendedPlace(
        id: '9ec6c42d-67b7-4bf4-9df3-0552963365aa',
        cityId: 'city-bagan',
        catalogCityId: 'bagan',
        mmName: 'စူဠာမဏိစေတီ',
        engName: 'Sulamani Temple',
        latitude: 21.1653,
        longitude: 94.8815,
        kind: 'pagoda',
      ),
      RecommendedPlace(
        id: 'place-001',
        cityId: 'city-yangon',
        catalogCityId: 'yangon',
        mmName: 'ရွှေတိဂုံစေတီတော်',
        engName: 'Shwedagon Pagoda',
        latitude: 16.7983,
        longitude: 96.1495,
      ),
    ]);
    expect(base.places.map((place) => place.id), [
      'place-009',
      '9ec6c42d-67b7-4bf4-9df3-0552963365aa',
    ]);
    expect(base.places.every((place) => place.cityId == 'bagan'), isTrue);
    expect(base.routes, isEmpty);
  });
}
