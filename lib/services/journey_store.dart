import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';

import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';

import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/place_state.dart';
import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/user_journey.dart';
import 'package:bagan_pilgrimage/models/user_profile.dart';
import 'package:bagan_pilgrimage/services/trip_media_store.dart';

class SavedPostRoute {
  const SavedPostRoute({
    required this.alreadySaved,
    required this.cityName,
    required this.routeName,
  });

  final bool alreadySaved;
  final String cityName;
  final String routeName;
}

class JourneyStore {
  JourneyStore([String? cityId]) : cityId = cityId ?? TripSession.city.id;

  /// Pre-per-account installs kept every account's profile, posts and
  /// trips in this one file, so signing up with a different email showed
  /// the previous account's profile (and sync pushed it to the new
  /// account). Local data is now one file per account; this legacy file
  /// is migrated once, to the account signed in at upgrade time (or to
  /// guest when nobody has ever signed in on the device).
  static const _legacyFileName = 'bagan_user_data.json';

  static String dataFileNameFor(String userId) {
    final safe = userId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return safe.isEmpty
        ? 'bagan_user_data_guest.json'
        : 'bagan_user_data_$safe.json';
  }

  /// Guest data may be claimed by a signing-in account only when guest
  /// use was the last thing that wrote it. If another account wrote the
  /// local data last, claiming it would hand that account's profile and
  /// trips to the new account.
  static bool shouldClaimGuestData({
    required String? lastWriterOwnerId,
    required bool guestFileExists,
    required bool userFileExists,
  }) => !userFileExists && guestFileExists && lastWriterOwnerId == '';

  static void Function(AppUserData data)? afterWrite;
  static bool _suppressSync = false;

  final String cityId;

  static Future<AppUserData> loadApp() async {
    final file = await _dataFile();
    if (!await file.exists()) {
      const empty = AppUserData.empty();
      await _writeApp(file, empty);
      return _hydrate(empty);
    }
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return _hydrate(const AppUserData.empty());
      return _hydrate(
        AppUserData.fromJson(Map<String, dynamic>.from(decoded)),
      );
    } catch (_) {
      return _hydrate(const AppUserData.empty());
    }
  }

  static AppUserData _hydrate(AppUserData app) {
    CityRegistry.setCustom([
      for (final raw in app.customCities) TripCity.fromLocalJson(raw),
    ]);
    // Group legacy trip points into their trip unit on every load:
    // older builds stored a shared trip's start/middle/end points as
    // individual custom places (and pushed each to the server as its
    // own place), which is how trip locations mixed into the
    // recommended-places list. The grouped form persists on the next
    // write and syncs as one route with embedded waypoints.
    return app.copyWith(
      cities: {
        for (final entry in app.cities.entries)
          entry.key: groupTripPoints(entry.value),
      },
    );
  }

  /// Move trip points out of [UserJourney.customPlaces] into the trip
  /// they belong to, embedded as route `waypoints` (one trip unit).
  ///
  /// A point referenced by a route's placeIds embeds into that route.
  /// Orphan shared-trip points (`local-from-<post>-<i>` with no route)
  /// group into a synthesized saved-trip route for that post, ordered
  /// by their index. Unreferenced recommended snapshots stay put:
  /// they are copies of recommended places, not trip locations.
  /// Idempotent — already-grouped data passes through unchanged.
  static UserJourney groupTripPoints(UserJourney journey) {
    bool isPoint(Map<String, dynamic> place) =>
        Pagoda.fromLocalJson(place).isTripPoint;
    if (!journey.customPlaces.any(isPoint)) return journey;
    final pointsById = <String, Map<String, dynamic>>{
      for (final place in journey.customPlaces)
        if (isPoint(place)) place['id']?.toString() ?? '': place,
    }..remove('');
    final embedded = <String>{};
    final routes = <Map<String, dynamic>>[];
    for (final raw in journey.customRoutes) {
      final route = Map<String, dynamic>.from(raw);
      final waypoints = <Map<String, dynamic>>[
        for (final item in route['waypoints'] as List? ?? const [])
          if (item is Map) Map<String, dynamic>.from(item),
      ];
      final known = {for (final w in waypoints) w['id']?.toString()};
      for (final id in route['placeIds'] as List? ?? const []) {
        final point = pointsById[id.toString()];
        if (point == null) continue;
        embedded.add(id.toString());
        if (known.add(id.toString())) waypoints.add(point);
      }
      if (waypoints.isNotEmpty) route['waypoints'] = waypoints;
      routes.add(route);
    }
    // Orphan shared-trip points: one synthesized trip per source post.
    final orphans = <String, List<(int, Map<String, dynamic>)>>{};
    final pattern = RegExp(r'^local-from-(.+)-(\d+)$');
    for (final entry in pointsById.entries) {
      if (embedded.contains(entry.key)) continue;
      final match = pattern.firstMatch(entry.key);
      if (match == null) continue;
      orphans
          .putIfAbsent(match.group(1)!, () => [])
          .add((int.parse(match.group(2)!), entry.value));
      embedded.add(entry.key);
    }
    for (final entry in orphans.entries) {
      final points = [...entry.value]..sort((a, b) => a.$1.compareTo(b.$1));
      final routeId = 'local-route-from-${entry.key}';
      if (routes.any((route) => route['id'] == routeId)) continue;
      routes.add({
        'id': routeId,
        'name': 'မျှဝေခရီးစဉ်',
        'description': 'မျှဝေထားသော ခရီးလမ်းကြောင်း',
        'placeIds': [for (final point in points) point.$2['id']],
        'waypoints': [for (final point in points) point.$2],
        'cityId': points.first.$2['cityId']?.toString() ?? 'bagan',
        'sourcePostId': entry.key,
        'syncStatus': 'local',
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      });
    }
    if (embedded.isEmpty) return journey;
    return journey.copyWith(
      customPlaces: [
        for (final place in journey.customPlaces)
          if (!embedded.contains(place['id']?.toString())) place,
      ],
      customRoutes: routes,
    );
  }

  static Future<void> setActiveCity(String cityId) async {
    final latest = await loadApp();
    await _writeApp(
      await _dataFile(),
      latest.copyWith(activeCityId: cityId, hasSelectedCity: true),
    );
  }

  static Future<void> clearActiveCity() async {
    final latest = await loadApp();
    await _writeApp(
      await _dataFile(),
      latest.copyWith(activeCityId: '', hasSelectedCity: false),
    );
  }

  static Map<String, dynamic> _stampCity(Map<String, dynamic> city) => {
    ...city,
    'syncStatus': 'local',
    'updatedAt': DateTime.now().toUtc().toIso8601String(),
  };

  static Future<TripCity> addCustomCity(Map<String, dynamic> city) async {
    final latest = await loadApp();
    final stamped = _stampCity({
      ...city,
      'id': city['id']?.toString().isNotEmpty == true
          ? city['id'].toString()
          : 'local-city-${DateTime.now().microsecondsSinceEpoch}',
    });
    final updated = latest.copyWith(
      customCities: [...latest.customCities, stamped],
    );
    await _writeApp(await _dataFile(), updated);
    _hydrate(updated);
    return TripCity.fromLocalJson(stamped);
  }

  static Future<TripCity?> updateCustomCity(Map<String, dynamic> city) async {
    final latest = await loadApp();
    final cityId = city['id']?.toString();
    if (cityId == null || cityId.isEmpty) return null;
    final exists = latest.customCities.any((item) => item['id'] == cityId);
    if (!exists) return null;
    final stamped = _stampCity(city);
    final updated = latest.copyWith(
      customCities: [
        for (final item in latest.customCities)
          if (item['id'] == cityId) stamped else item,
      ],
    );
    await _writeApp(await _dataFile(), updated);
    _hydrate(updated);
    return TripCity.fromLocalJson(stamped);
  }

  static Future<void> removeCustomCity(String cityId) async {
    final latest = await loadApp();
    final journeys = {...latest.cities}..remove(cityId);
    final updated = latest.copyWith(
      customCities: [
        for (final item in latest.customCities)
          if (item['id'] != cityId) item,
      ],
      cities: journeys,
      activeCityId: latest.activeCityId == cityId ? '' : latest.activeCityId,
      hasSelectedCity:
          latest.activeCityId == cityId ? false : latest.hasSelectedCity,
    );
    await _writeApp(await _dataFile(), updated);
    _hydrate(updated);
  }

  Future<UserJourney> load() async {
    final app = await loadApp();
    return app.journeyFor(cityId);
  }

  Future<UserJourney> toggleVisited(
    UserJourney current,
    String placeId, {
    String sharedPlaceId = '',
    Pagoda? placeSnapshot,
  }) => _toggle(
    current,
    placeId,
    visited: true,
    sharedPlaceId: sharedPlaceId,
    placeSnapshot: placeSnapshot,
  );

  Future<UserJourney> toggleFavorite(
    UserJourney current,
    String placeId, {
    String sharedPlaceId = '',
    Pagoda? placeSnapshot,
  }) => _toggle(
    current,
    placeId,
    visited: false,
    sharedPlaceId: sharedPlaceId,
    placeSnapshot: placeSnapshot,
  );

  Future<UserJourney> saveNote(
    UserJourney current,
    String placeId,
    String note,
  ) {
    final notes = {...current.notes};
    note.trim().isEmpty ? notes.remove(placeId) : notes[placeId] = note.trim();
    return _save(current.copyWith(notes: notes));
  }

  Future<UserJourney> saveHistoryOverride(
    UserJourney current,
    String placeId,
    String history,
  ) {
    final overrides = {...current.historyOverrides};
    history.trim().isEmpty
        ? overrides.remove(placeId)
        : overrides[placeId] = history.trim();
    return _save(current.copyWith(historyOverrides: overrides));
  }

  Future<UserJourney> addCustomPlace(
    UserJourney _,
    Map<String, dynamic> place, {
    bool markVisited = true,
  }) async {
    final latest = await load();
    final placeId = place['id']?.toString();
    final visited = {...latest.visitedPlaceIds};
    if (markVisited && placeId != null && placeId.isNotEmpty) {
      visited.remove(placeId);
      visited.add(placeId);
    }
    final stamped = {
      ...place,
      'cityId': cityId,
      'syncStatus': 'local',
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    final saved = await _save(
      latest.copyWith(
        customPlaces: [...latest.customPlaces, stamped],
        visitedPlaceIds: visited,
        placeStateUpdatedAt: markVisited && placeId != null && placeId.isNotEmpty
            ? {
                ...latest.placeStateUpdatedAt,
                placeStateStampKey(placeId, PlaceStateKind.visited):
                    DateTime.now().toUtc().toIso8601String(),
              }
            : latest.placeStateUpdatedAt,
      ),
    );
    _pushPlace(stamped);
    if (markVisited && placeId != null && placeId.isNotEmpty) {
      _pushPlaceState(
        cityId: cityId,
        placeId: placeId,
        kind: PlaceStateKind.visited,
        value: true,
        stampIso:
            saved.placeStateUpdatedAt[placeStateStampKey(
              placeId,
              PlaceStateKind.visited,
            )],
      );
    }
    return saved;
  }

  Future<UserJourney> updateCustomPlace(
    UserJourney _,
    Map<String, dynamic> place,
  ) async {
    final latest = await load();
    final placeId = place['id']?.toString();
    if (placeId == null || placeId.isEmpty) return latest;
    final exists = latest.customPlaces.any((item) => item['id'] == placeId);
    if (!exists) return latest;
    final stamped = {
      ...Map<String, dynamic>.from(place),
      'cityId': cityId,
      'syncStatus': 'local',
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    final saved = await _save(
      latest.copyWith(
        customPlaces: [
          for (final item in latest.customPlaces)
            if (item['id'] == placeId) stamped else item,
        ],
      ),
    );
    _pushPlace(stamped);
    return saved;
  }

  /// Embed stop snapshots carried by a trip result (`places`, or an
  /// already-embedded `waypoints` list) into the route itself, so the
  /// trip is one unit locally and on the server. Snapshots are never
  /// individual custom places: as standalone places they mixed into
  /// recommended/community lists and were pushed one by one.
  Map<String, dynamic> _routeWithEmbeddedWaypoints(
    Map<String, dynamic> route,
  ) {
    final snapshots = route.remove('places');
    final waypoints = <Map<String, dynamic>>[];
    final ids = <String>{};
    void addAll(Object? raw) {
      if (raw is! List) return;
      for (final item in raw) {
        if (item is! Map) continue;
        final place = Map<String, dynamic>.from(item);
        final id = place['id']?.toString() ?? '';
        if (id.isEmpty || !ids.add(id)) continue;
        waypoints.add({
          ...place,
          'cityId': place['cityId']?.toString().isNotEmpty == true
              ? place['cityId']
              : cityId,
        });
      }
    }

    addAll(route['waypoints']);
    addAll(snapshots);
    if (waypoints.isNotEmpty) route['waypoints'] = waypoints;
    return route;
  }

  Future<UserJourney> addCustomRoute(
    UserJourney _,
    Map<String, dynamic> route,
  ) async {
    final latest = await load();
    final routeCopy = _routeWithEmbeddedWaypoints(
      Map<String, dynamic>.from(route),
    );
    final stamped = {
      ...routeCopy,
      'cityId': cityId,
      'syncStatus': 'local',
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    final routeId = stamped['id']?.toString();
    final saved = await _save(
      latest.copyWith(
        customRoutes: [...latest.customRoutes, stamped],
        routePlaceOrders: {
          ...latest.routePlaceOrders,
          if (routeId != null && stamped['placeIds'] is List)
            routeId: [
              for (final id in stamped['placeIds'] as List) id.toString(),
            ],
        },
        activeRouteId: routeId ?? latest.activeRouteId,
      ),
    );
    _pushRoute(stamped);
    return saved;
  }

  Future<UserJourney> updateCustomRoute(
    UserJourney _,
    Map<String, dynamic> route,
  ) async {
    final latest = await load();
    final routeId = route['id']?.toString();
    if (routeId == null || routeId.isEmpty) return latest;
    Map<String, dynamic>? existing;
    for (final item in latest.customRoutes) {
      if (item['id'] == routeId) existing = item;
    }
    if (existing == null) return latest;
    final routeCopy = _routeWithEmbeddedWaypoints(
      Map<String, dynamic>.from(route),
    );
    // The route picker cannot show auto trip points, so an edit must
    // not drop the trip unit's embedded waypoints / source post.
    final existingWaypoints = existing['waypoints'];
    if (existingWaypoints is List && existingWaypoints.isNotEmpty) {
      final kept = <Map<String, dynamic>>[
        for (final item in routeCopy['waypoints'] as List? ?? const [])
          if (item is Map) Map<String, dynamic>.from(item),
      ];
      final keptIds = {for (final item in kept) item['id']?.toString()};
      for (final item in existingWaypoints) {
        if (item is! Map) continue;
        final waypoint = Map<String, dynamic>.from(item);
        if (!Pagoda.fromLocalJson(waypoint).isAutoRouteWaypoint) continue;
        if (keptIds.add(waypoint['id']?.toString())) kept.add(waypoint);
      }
      if (kept.isNotEmpty) routeCopy['waypoints'] = kept;
      final placeIds = [
        for (final id in routeCopy['placeIds'] as List? ?? const [])
          id.toString(),
      ];
      for (final waypoint in kept) {
        final id = waypoint['id']?.toString() ?? '';
        if (id.isNotEmpty &&
            Pagoda.fromLocalJson(waypoint).isAutoRouteWaypoint &&
            !placeIds.contains(id)) {
          placeIds.add(id);
        }
      }
      routeCopy['placeIds'] = placeIds;
    }
    if ((routeCopy['sourcePostId']?.toString() ?? '').isEmpty &&
        (existing['sourcePostId']?.toString() ?? '').isNotEmpty) {
      routeCopy['sourcePostId'] = existing['sourcePostId'];
    }
    final stamped = {
      ...routeCopy,
      'cityId': cityId,
      'syncStatus': 'local',
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    final saved = await _save(
      latest.copyWith(
        customRoutes: [
          for (final item in latest.customRoutes)
            if (item['id'] == routeId) stamped else item,
        ],
        routePlaceOrders: {
          ...latest.routePlaceOrders,
          if (stamped['placeIds'] is List)
            routeId: [
              for (final id in stamped['placeIds'] as List) id.toString(),
            ],
        },
      ),
    );
    _pushRoute(stamped);
    return saved;
  }

  static TripCity cityForPost(TravelPost post) {
    return cityById(post.cityId) ??
        cityByName(post.cityName) ??
        TripSession.city;
  }

  static Future<SavedPostRoute> saveSharedPostRoute(TravelPost post) async {
    final city = cityForPost(post);
    final postId =
        post.engagementId.isNotEmpty ? post.engagementId : post.id;
    if (postId.isEmpty || !post.hasRouteMap) {
      throw const FormatException('လမ်းကြောင်း မရှိပါ။');
    }
    final store = JourneyStore(city.id);
    final journey = await store.load();
    final routeId = 'local-route-from-$postId';
    final routeName = post.routeName.trim().isNotEmpty
        ? post.routeName.trim()
        : (post.title.trim().isNotEmpty ? post.title.trim() : 'မျှဝေခရီးစဉ်');
    final exists = journey.customRoutes.any(
      (item) =>
          item['id'] == routeId || item['sourcePostId']?.toString() == postId,
    );
    if (exists) {
      return SavedPostRoute(
        alreadySaved: true,
        cityName: city.mmName,
        routeName: routeName,
      );
    }
    final waypoints = _waypointsFromPost(post);
    if (waypoints.isEmpty) {
      throw const FormatException('လမ်းကြောင်း မရှိပါ။');
    }
    // One trip unit: start/middle/end points embed in the route as
    // waypoints. They are not individual custom places and are never
    // pushed to the server place-by-place, so they cannot mix into
    // recommended/community place lists.
    final placeIds = [
      for (var i = 0; i < waypoints.length; i++) 'local-from-$postId-$i',
    ];
    await store.addCustomRoute(journey, {
      'id': routeId,
      'name': routeName,
      'description': post.authorName.isEmpty
          ? 'မျှဝေထားသော ခရီးလမ်းကြောင်း'
          : '${post.authorName} မျှဝေသော ခရီးလမ်းကြောင်း',
      'placeIds': placeIds,
      'waypoints': [
        for (var i = 0; i < waypoints.length; i++)
          {
            'id': placeIds[i],
            'kind': 'other',
            'mmName': waypoints[i].name,
            'engName': waypoints[i].subtitle,
            'latitude': waypoints[i].latitude,
            'longitude': waypoints[i].longitude,
            'description': post.authorName.isEmpty
                ? 'မျှဝေထားသော ခရီးမှတ်တိုင်'
                : '${post.authorName} မျှဝေသော ခရီးမှ',
            'cityId': city.id,
            'images': const <String>[],
          },
      ],
      'cityId': city.id,
      'sourcePostId': postId,
    });
    TripSession.city = city;
    await JourneyStore.setActiveCity(city.id);
    return SavedPostRoute(
      alreadySaved: false,
      cityName: city.mmName,
      routeName: routeName,
    );
  }

  static List<({String name, String subtitle, double latitude, double longitude})>
      _waypointsFromPost(TravelPost post) {
    final stops = [
      for (final stop in post.stops)
        if (stop.hasLocation)
          (
            name: stop.name.trim().isEmpty ? 'မှတ်တိုင်' : stop.name.trim(),
            subtitle: stop.subtitle,
            latitude: stop.latitude!,
            longitude: stop.longitude!,
          ),
    ];
    if (stops.isNotEmpty) return stops;
    final path = PostPathPoint.sample(post.displayPath, max: 8);
    if (path.length == 1) {
      final name = post.routeName.trim().isNotEmpty
          ? post.routeName.trim()
          : (post.title.trim().isNotEmpty ? post.title.trim() : 'နေရာ');
      return [
        (
          name: name,
          subtitle: '',
          latitude: path.first.latitude,
          longitude: path.first.longitude,
        ),
      ];
    }
    return [
      for (var i = 0; i < path.length; i++)
        (
          name: i == 0
              ? 'စမှတ်'
              : (i == path.length - 1 ? 'ဆုံးမှတ်' : 'မှတ်တိုင် ${i + 1}'),
          subtitle: '',
          latitude: path[i].latitude,
          longitude: path[i].longitude,
        ),
    ];
  }

  Future<UserJourney> savePlaceOrder(
    UserJourney _,
    String routeId,
    List<String> placeIds,
  ) async {
    final latest = await load();
    Map<String, dynamic>? stamped;
    final saved = await _save(
      latest.copyWith(
        routePlaceOrders: {...latest.routePlaceOrders, routeId: placeIds},
        customRoutes: [
          for (final route in latest.customRoutes)
            if (route['id'] == routeId)
              stamped = {
                ...route,
                'placeIds': placeIds,
                'cityId': cityId,
                'syncStatus': 'local',
                'updatedAt': DateTime.now().toUtc().toIso8601String(),
              }
            else
              route,
        ],
      ),
    );
    if (stamped != null) _pushRoute(stamped);
    return saved;
  }

  Future<UserJourney> saveRoute(UserJourney current, String routeId) {
    final ids = {...current.savedRouteIds, routeId};
    return _save(
      current.copyWith(
        savedRouteIds: ids,
        activeRouteId: current.activeRouteId ?? routeId,
      ),
    );
  }

  Future<UserJourney> unsaveRoute(UserJourney current, String routeId) {
    final ids = {...current.savedRouteIds}..remove(routeId);
    return _save(
      current.copyWith(
        savedRouteIds: ids,
        activeRouteId: current.activeRouteId == routeId
            ? null
            : current.activeRouteId,
      ),
    );
  }

  Future<UserJourney> setActiveRoute(UserJourney current, String? routeId) =>
      _save(current.copyWith(activeRouteId: routeId));

  Future<TripLog> startTrip({
    required String routeId,
    required String routeName,
    required TransportMode mode,
  }) async {
    if ((await loadApp()).openTripRef != null) {
      throw StateError('A trip is already ongoing.');
    }
    final latest = await load();
    final now = DateTime.now();
    final log = TripLog.start(
      id: 'trip-${now.microsecondsSinceEpoch}',
      routeId: routeId,
      routeName: routeName,
      mode: mode,
      now: now,
    );
    await _save(latest.copyWith(tripLogs: [...latest.tripLogs, log]));
    return log;
  }

  /// Starts a trip from the user's current location. The log is stored
  /// under this store's city like every other trip log, but the
  /// one-ongoing-trip rule is enforced across all cities: throws a
  /// [StateError] when any open trip already exists. The returned log is
  /// still [TripStatus.ready]; the caller begins tracking through
  /// LiveTripTracker so GPS recording and the keep-alive service are
  /// reused exactly as for route trips.
  Future<TripLog> startHereTrip({
    required String title,
    required TransportMode mode,
    LatLng? startPoint,
    String startPlaceName = '',
    String visibility = 'PRIVATE',
    bool syncPending = false,
  }) async {
    final app = await loadApp();
    if (app.openTripRef != null) {
      throw StateError('A trip is already ongoing.');
    }
    final now = DateTime.now();
    final id = 'trip-${now.microsecondsSinceEpoch}';
    final log = TripLog.start(
      id: id,
      // Synthetic per-trip route id: there is no planned route, and the
      // tracking/detail pages fall back to routeName for the title.
      routeId: 'here-$id',
      routeName: title,
      mode: mode,
      now: now,
      origin: TripOrigin.here,
      startLatitude: startPoint?.latitude,
      startLongitude: startPoint?.longitude,
      startPlaceName: startPlaceName,
      visibility: visibility,
      syncState: syncPending
          ? TripSyncState.pendingStart
          : TripSyncState.local,
    );
    final latest = await load();
    await _save(latest.copyWith(tripLogs: [...latest.tripLogs, log]));
    return log;
  }

  Future<UserJourney> removeTripLog(String tripId) async {
    final latest = await load();
    await TripMediaStore.deleteTrip(tripId);
    return _save(
      latest.copyWith(
        tripLogs: [
          for (final item in latest.tripLogs)
            if (item.id != tripId) item,
        ],
      ),
    );
  }

  Future<UserJourney> upsertTripLog(
    TripLog log, {
    bool trackSyncAuthoritative = false,
  }) async {
    final latest = await load();
    TripLog? existing;
    for (final item in latest.tripLogs) {
      if (item.id == log.id) existing = item;
    }
    // A stale copy (e.g. from the keep-alive isolate) must not wipe the
    // server id / queued sync state stored by the main isolate.
    final merged = existing == null
        ? log
        : log.preserveSyncFieldsFrom(
            existing,
            trackSyncAuthoritative: trackSyncAuthoritative,
          );
    return _save(
      latest.copyWith(
        tripLogs: existing != null
            ? [
                for (final item in latest.tripLogs)
                  if (item.id == log.id) merged else item,
              ]
            : [...latest.tripLogs, merged],
      ),
    );
  }

  Future<UserJourney> removeCustomPlace(
    UserJourney current,
    String placeId,
  ) async {
    final saved = await _save(
      current.copyWith(
        customPlaces: current.customPlaces
            .where((place) => place['id'] != placeId)
            .toList(),
        customRoutes: [
          for (final route in current.customRoutes)
            {
              ...route,
              'placeIds': [
                for (final id in (route['placeIds'] as List<dynamic>? ?? const []))
                  if (id != placeId) id,
              ],
              if (route['waypoints'] is List)
                'waypoints': [
                  for (final item in route['waypoints'] as List)
                    if (item is Map && item['id'] != placeId) item,
                ],
            },
        ],
      ),
    );
    _deleteRemotePlace(placeId);
    return saved;
  }

  Future<UserJourney> removeCustomRoute(
    UserJourney current,
    String routeId,
  ) async {
    final saved = await _save(
      current.copyWith(
        customRoutes: current.customRoutes
            .where((route) => route['id'] != routeId)
            .toList(),
        activeRouteId: current.activeRouteId == routeId
            ? null
            : current.activeRouteId,
      ),
    );
    _deleteRemoteRoute(routeId);
    return saved;
  }

  Future<UserJourney> _toggle(
    UserJourney current,
    String placeId, {
    required bool visited,
    String sharedPlaceId = '',
    Pagoda? placeSnapshot,
  }) async {
    final ids = {
      ...(visited ? current.visitedPlaceIds : current.favoritePlaceIds),
    };
    ids.contains(placeId) ? ids.remove(placeId) : ids.add(placeId);
    final kind = visited ? PlaceStateKind.visited : PlaceStateKind.wantToGo;
    final stampIso = DateTime.now().toUtc().toIso8601String();
    final stamps = {
      ...current.placeStateUpdatedAt,
      placeStateStampKey(placeId, kind): stampIso,
    };
    // Marking a server recommended place (any city/country, not just
    // Bagan catalog places): keep a local snapshot alongside the mark.
    // The mark id (`recommended-…`) is in no catalog, so without this
    // the သွားချင်သည် / ရောက်ပြီး lists could not resolve it once the
    // recommended cache is gone. Snapshots stay local-only and are
    // skipped by the own-places list (isRecommendedSnapshot).
    final snapshot = placeSnapshot;
    final customPlaces =
        snapshot != null &&
            snapshot.isRecommendedSnapshot &&
            snapshot.id == placeId &&
            ids.contains(placeId) &&
            !current.customPlaces.any((item) => item['id'] == placeId)
        ? [
            ...current.customPlaces,
            {
              ...snapshot.toLocalJson(),
              'cityId': cityId,
              'syncStatus': 'local',
              'updatedAt': stampIso,
            },
          ]
        : current.customPlaces;
    final updated = visited
        ? current.copyWith(
            visitedPlaceIds: ids,
            placeStateUpdatedAt: stamps,
            customPlaces: customPlaces,
          )
        : current.copyWith(
            favoritePlaceIds: ids,
            placeStateUpdatedAt: stamps,
            customPlaces: customPlaces,
          );
    final saved = await _save(updated);
    // Local first, server second: logged-out (or offline) keeps working
    // exactly as before, and the bulk sync in JourneySync reconciles later.
    _pushPlaceState(
      cityId: cityId,
      placeId: placeId,
      kind: kind,
      value: ids.contains(placeId),
      stampIso: stampIso,
      sharedPlaceId: sharedPlaceId,
    );
    return saved;
  }

  static String placeStateStampKey(String placeId, PlaceStateKind kind) =>
      '$placeId|${kind.apiValue}';

  /// Bulk-sync entries for every local want-to-go/visited mark, including
  /// removals recorded in the stamp map. Marks from before stamps existed
  /// are sent with an epoch clock: they fill an empty server but never
  /// override a real edit (such as a removal on another phone).
  static List<Map<String, dynamic>> placeStateEntries(AppUserData app) {
    final cityPattern = RegExp(r'^[a-z0-9][a-z0-9-]{1,39}$');
    final epochIso = DateTime.fromMillisecondsSinceEpoch(
      0,
      isUtc: true,
    ).toIso8601String();
    final entries = <String, Map<String, dynamic>>{};
    void add(
      String cityId,
      String placeId,
      PlaceStateKind kind,
      bool value,
      String stampIso,
    ) {
      if (!cityPattern.hasMatch(cityId)) return;
      if (placeId.isEmpty || placeId.contains(':') || placeId.contains(' ')) {
        return;
      }
      entries['$cityId|$placeId|${kind.apiValue}'] = {
        'cityId': cityId,
        'placeId': placeId,
        'state': kind.apiValue,
        'value': value,
        'clientUpdatedAt': stampIso,
      };
    }

    for (final city in app.cities.entries) {
      final journey = city.value;
      for (final placeId in journey.favoritePlaceIds) {
        add(
          city.key,
          placeId,
          PlaceStateKind.wantToGo,
          true,
          journey.placeStateUpdatedAt[placeStateStampKey(
                placeId,
                PlaceStateKind.wantToGo,
              )] ??
              epochIso,
        );
      }
      for (final placeId in journey.visitedPlaceIds) {
        add(
          city.key,
          placeId,
          PlaceStateKind.visited,
          true,
          journey.placeStateUpdatedAt[placeStateStampKey(
                placeId,
                PlaceStateKind.visited,
              )] ??
              epochIso,
        );
      }
      // Stamps also cover removals: a stamped place no longer in the set
      // was unmarked, and that tombstone must reach the server too.
      for (final stamp in journey.placeStateUpdatedAt.entries) {
        final split = stamp.key.lastIndexOf('|');
        if (split <= 0) continue;
        final placeId = stamp.key.substring(0, split);
        final kind = switch (stamp.key.substring(split + 1)) {
          'WANT_TO_GO' => PlaceStateKind.wantToGo,
          'VISITED' => PlaceStateKind.visited,
          _ => null,
        };
        if (kind == null) continue;
        final value = kind == PlaceStateKind.wantToGo
            ? journey.favoritePlaceIds.contains(placeId)
            : journey.visitedPlaceIds.contains(placeId);
        add(city.key, placeId, kind, value, stamp.value);
      }
    }
    return entries.values.toList();
  }

  /// Merge server marks into one city's journey: union of both sides, with
  /// the newer per-flag edit winning (so a removal on another phone sticks,
  /// and a newer local mark is kept for the next push). Nothing local is
  /// dropped just because the server does not know it yet.
  static UserJourney applyServerPlaceStates(
    UserJourney journey,
    Iterable<PlaceState> states,
  ) {
    final favorites = {...journey.favoritePlaceIds};
    final visited = {...journey.visitedPlaceIds};
    final stamps = {...journey.placeStateUpdatedAt};
    for (final state in states) {
      if (state.placeId.isEmpty) continue;
      for (final kind in PlaceStateKind.values) {
        final key = placeStateStampKey(state.placeId, kind);
        final serverUpdated = state.updatedAtFor(kind);
        final localUpdated = DateTime.tryParse(stamps[key] ?? '');
        if (localUpdated != null &&
            serverUpdated != null &&
            localUpdated.isAfter(serverUpdated)) {
          continue;
        }
        final ids = kind == PlaceStateKind.wantToGo ? favorites : visited;
        state.valueFor(kind) ? ids.add(state.placeId) : ids.remove(state.placeId);
        if (serverUpdated != null) {
          stamps[key] = serverUpdated.toUtc().toIso8601String();
        }
      }
    }
    return journey.copyWith(
      favoritePlaceIds: favorites,
      visitedPlaceIds: visited,
      placeStateUpdatedAt: stamps,
    );
  }

  static Future<void> mergeServerPlaceStates(List<PlaceState> states) async {
    if (states.isEmpty) return;
    _suppressSync = true;
    try {
      final latest = await loadApp();
      final cities = {...latest.cities};
      final byCity = <String, List<PlaceState>>{};
      for (final state in states) {
        if (state.cityId.isEmpty) continue;
        byCity.putIfAbsent(state.cityId, () => []).add(state);
      }
      for (final entry in byCity.entries) {
        cities[entry.key] = applyServerPlaceStates(
          cities[entry.key] ?? const UserJourney.empty(),
          entry.value,
        );
      }
      await _writeApp(await _dataFile(), latest.copyWith(cities: cities));
    } finally {
      _suppressSync = false;
    }
  }

  Future<UserJourney> _save(UserJourney journey) async {
    final latest = await loadApp();
    final updated = latest.copyWith(
      // Saving a journey for another city (e.g. marking a place opened from
      // a post) must not silently change the user's selected city.
      activeCityId: latest.activeCityId.isNotEmpty
          ? latest.activeCityId
          : cityId,
      cities: {...latest.cities, cityId: journey},
    );
    await _writeApp(await _dataFile(), updated);
    return journey;
  }

  static Future<File> _dataFile() async {
    final directory = await getApplicationDocumentsDirectory();
    final settings = AppSettings.instance;
    final userId = settings.accountKey;
    File named(String name) =>
        File('${directory.path}${Platform.pathSeparator}$name');
    final target = named(dataFileNameFor(userId));
    if (await target.exists()) return target;

    final legacy = named(_legacyFileName);
    if (await legacy.exists()) {
      // One-time migration. When signed out but saved accounts exist the
      // legacy data belongs to one of them, so leave it for that account
      // to claim on sign-in instead of showing it to a guest/new account.
      // Only claim the legacy file when it cannot belong to another
      // account: the recorded last writer is this account/guest, or
      // there is no other saved account it could belong to. Otherwise
      // leave it — renaming it into a switched account hands that
      // account the previous account's profile and photos.
      final lastWriter = settings.localDataOwnerId;
      final otherSaved = settings.savedAccounts.any(
        (account) =>
            account.userId != settings.authUserId &&
            account.email.toLowerCase() != settings.authEmail.toLowerCase(),
      );
      final mayClaim =
          userId.isEmpty
              ? settings.savedAccounts.isEmpty
              : (lastWriter == userId ||
                  (lastWriter == null && !otherSaved));
      if (mayClaim) {
        await legacy.rename(target.path);
        return target;
      }
      return target;
    }

    if (userId.isNotEmpty) {
      final guest = named(dataFileNameFor(''));
      if (shouldClaimGuestData(
        lastWriterOwnerId: settings.localDataOwnerId,
        guestFileExists: await guest.exists(),
        userFileExists: false,
      )) {
        await guest.rename(target.path);
      }
    }
    return target;
  }

  static Future<UserProfileData> saveProfile(UserProfileData profile) async {
    final latest = await loadApp();
    final updated = latest.copyWith(profile: profile);
    await _writeApp(await _dataFile(), updated);
    return profile;
  }

  static Future<TravelPost> upsertPost(TravelPost post) async {
    final latest = await loadApp();
    final exists = latest.posts.any((item) => item.id == post.id);
    final posts = exists
        ? [
            for (final item in latest.posts)
              if (item.id == post.id) post else item,
          ]
        : [post, ...latest.posts];
    await _writeApp(await _dataFile(), latest.copyWith(posts: posts));
    return post;
  }

  static Future<void> touchPost(TravelPost post) async {
    final latest = await loadApp();
    bool same(TravelPost item) =>
        item.id == post.id ||
        (item.engagementId.isNotEmpty &&
            item.engagementId == post.engagementId);
    final posts = [
      for (final item in latest.posts)
        if (same(item)) post else item,
    ];
    final feed = [
      for (final item in latest.cachedFeed)
        if (same(item)) post else item,
    ];
    await _writeApp(
      await _dataFile(),
      latest.copyWith(posts: posts, cachedFeed: feed),
    );
  }

  static Future<void> saveCachedFeed(List<TravelPost> feed) async {
    _suppressSync = true;
    try {
      final latest = await loadApp();
      await _writeApp(await _dataFile(), latest.copyWith(cachedFeed: feed));
    } finally {
      _suppressSync = false;
    }
  }

  static Future<void> deletePost(String id) async {
    if (id.isEmpty) return;
    final latest = await loadApp();
    bool keep(TravelPost item) =>
        item.id != id &&
        item.engagementId != id &&
        item.serverTripId != id;
    await _writeApp(
      await _dataFile(),
      latest.copyWith(
        posts: [for (final item in latest.posts) if (keep(item)) item],
        cachedFeed: [
          for (final item in latest.cachedFeed)
            if (keep(item)) item,
        ],
      ),
    );
  }

  static Future<AppUserData> replaceFromServer(AppUserData app) async {
    _suppressSync = true;
    try {
      await _writeApp(await _dataFile(), app);
      return _hydrate(app);
    } finally {
      _suppressSync = false;
    }
  }

  static void _pushPlace(Map<String, dynamic> place) {
    // Trip points sync inside their trip unit (route waypoints),
    // never as individual server places.
    if (Pagoda.fromLocalJson(place).isTripPoint) return;
    if (!AppSettings.instance.isLoggedIn) return;
    unawaited(() async {
      try {
        await ApiClient.instance.upsertUserPlace(place);
      } catch (_) {}
    }());
  }

  static void _pushPlaceState({
    required String cityId,
    required String placeId,
    required PlaceStateKind kind,
    required bool value,
    String? stampIso,
    String sharedPlaceId = '',
  }) {
    if (!AppSettings.instance.isLoggedIn || placeId.isEmpty) return;
    unawaited(() async {
      try {
        await ApiClient.instance.setPlaceState(
          cityId: cityId,
          placeId: placeId,
          state: kind,
          value: value,
          sharedPlaceId: sharedPlaceId,
          clientUpdatedAt: DateTime.tryParse(stampIso ?? ''),
        );
      } catch (_) {}
    }());
  }

  static void _pushRoute(Map<String, dynamic> route) {
    if (!AppSettings.instance.isLoggedIn) return;
    unawaited(() async {
      try {
        await ApiClient.instance.upsertUserRoute(route);
      } catch (_) {}
    }());
  }

  static void _deleteRemoteRoute(String id) {
    if (!AppSettings.instance.isLoggedIn || id.isEmpty) return;
    unawaited(() async {
      try {
        await ApiClient.instance.deleteUserRoute(id);
      } catch (_) {}
    }());
  }

  static void _deleteRemotePlace(String id) {
    if (!AppSettings.instance.isLoggedIn || id.isEmpty) return;
    unawaited(() async {
      try {
        await ApiClient.instance.deleteUserPlace(id);
      } catch (_) {}
    }());
  }

  static Map<String, dynamic> _fromServerPlace(Map<String, dynamic> place) {
    final clientId = place['clientId']?.toString().isNotEmpty == true
        ? place['clientId'].toString()
        : place['id']?.toString() ?? '';
    return {
      'id': clientId,
      'serverId': place['id']?.toString() ?? '',
      'cityId': place['cityId']?.toString() ?? 'bagan',
      'mmName': place['mmName']?.toString() ?? '',
      'engName': place['engName']?.toString() ?? '',
      'kind': place['kind']?.toString() ?? 'other',
      'description': place['description']?.toString() ?? '',
      'latitude': place['latitude'],
      'longitude': place['longitude'],
      'images': [
        for (final item in place['images'] as List? ?? const []) item.toString(),
      ],
      'syncStatus': 'synced',
      'updatedAt':
          place['updatedAt']?.toString() ??
          DateTime.now().toUtc().toIso8601String(),
    };
  }

  static Map<String, dynamic> _fromServerRoute(Map<String, dynamic> route) {
    final clientId = route['clientId']?.toString().isNotEmpty == true
        ? route['clientId'].toString()
        : route['id']?.toString() ?? '';
    return {
      'id': clientId,
      'serverId': route['id']?.toString() ?? '',
      'cityId': route['cityId']?.toString() ?? 'bagan',
      'name': route['name']?.toString() ?? '',
      'description': route['description']?.toString() ?? '',
      'placeIds': [
        for (final id in route['placeIds'] as List? ?? const []) id.toString(),
      ],
      if (route['waypoints'] is List)
        'waypoints': [
          for (final item in route['waypoints'] as List)
            if (item is Map) Map<String, dynamic>.from(item),
        ],
      if ((route['sourcePostId']?.toString() ?? '').isNotEmpty)
        'sourcePostId': route['sourcePostId'].toString(),
      'syncStatus': 'synced',
      'updatedAt':
          route['updatedAt']?.toString() ??
          DateTime.now().toUtc().toIso8601String(),
    };
  }

  static Future<void> mergeServerRoutes(
    List<Map<String, dynamic>> routes,
  ) async {
    if (routes.isEmpty) return;
    _suppressSync = true;
    try {
      final latest = await loadApp();
      final cities = {...latest.cities};
      for (final raw in routes) {
        final local = _fromServerRoute(raw);
        final cityKey = local['cityId']?.toString() ?? 'bagan';
        if (cityKey.isEmpty) continue;
        final journey = cities[cityKey] ?? const UserJourney.empty();
        final id = local['id']?.toString() ?? '';
        final serverId = local['serverId']?.toString() ?? '';
        bool same(Map<String, dynamic> item) =>
            item['id'] == id ||
            (serverId.isNotEmpty && item['serverId'] == serverId);
        final exists = journey.customRoutes.any(same);
        final placeIds = [
          for (final id in local['placeIds'] as List? ?? const [])
            id.toString(),
        ];
        cities[cityKey] = journey.copyWith(
          customRoutes: exists
              ? [
                  for (final item in journey.customRoutes)
                    if (same(item)) {...item, ...local} else item,
                ]
              : [...journey.customRoutes, local],
          routePlaceOrders: {
            ...journey.routePlaceOrders,
            if (id.isNotEmpty) id: placeIds,
          },
        );
      }
      await _writeApp(
        await _dataFile(),
        latest.copyWith(cities: cities),
      );
    } finally {
      _suppressSync = false;
    }
  }

  static Future<void> mergeServerPlaces(
    List<Map<String, dynamic>> places,
  ) async {
    if (places.isEmpty) return;
    _suppressSync = true;
    try {
      final latest = await loadApp();
      final cities = {...latest.cities};
      for (final raw in places) {
        // Legacy individual trip-point rows on the server must not
        // come back as custom places; the trip unit carries them as
        // embedded waypoints. Delete the stray row so it stays gone.
        final clientId = raw['clientId']?.toString() ?? '';
        if (clientId.startsWith('local-from-') ||
            clientId.startsWith('recommended-')) {
          _deleteRemotePlace(clientId);
          continue;
        }
        final local = _fromServerPlace(raw);
        final cityKey = local['cityId']?.toString() ?? 'bagan';
        if (cityKey.isEmpty) continue;
        final journey = cities[cityKey] ?? const UserJourney.empty();
        final id = local['id']?.toString() ?? '';
        final serverId = local['serverId']?.toString() ?? '';
        bool same(Map<String, dynamic> item) =>
            item['id'] == id ||
            (serverId.isNotEmpty && item['serverId'] == serverId);
        final exists = journey.customPlaces.any(same);
        cities[cityKey] = journey.copyWith(
          customPlaces: exists
              ? [
                  for (final item in journey.customPlaces)
                    if (same(item)) {...item, ...local} else item,
                ]
              : [...journey.customPlaces, local],
        );
      }
      await _writeApp(
        await _dataFile(),
        latest.copyWith(cities: cities),
      );
    } finally {
      _suppressSync = false;
    }
  }

  static Future<void> _writeApp(File file, AppUserData data) async {
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(data.toJson()),
    );
    final settings = AppSettings.instance;
    await settings.setLocalDataOwnerId(settings.accountKey);
    if (!_suppressSync) afterWrite?.call(data);
  }
}

