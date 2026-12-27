import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';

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

  static const _fileName = 'bagan_user_data.json';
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
    return app;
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

  Future<UserJourney> toggleVisited(UserJourney current, String placeId) =>
      _toggle(current, placeId, visited: true);

  Future<UserJourney> toggleFavorite(UserJourney current, String placeId) =>
      _toggle(current, placeId, visited: false);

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
      ),
    );
    _pushPlace(stamped);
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

  Future<UserJourney> addCustomRoute(
    UserJourney _,
    Map<String, dynamic> route,
  ) async {
    final latest = await load();
    final stamped = {
      ...Map<String, dynamic>.from(route),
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
    final exists = latest.customRoutes.any((item) => item['id'] == routeId);
    if (!exists) return latest;
    final stamped = {
      ...Map<String, dynamic>.from(route),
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
    var latest = journey;
    final placeIds = <String>[];
    for (var i = 0; i < waypoints.length; i++) {
      final point = waypoints[i];
      final placeId = 'local-from-$postId-$i';
      placeIds.add(placeId);
      if (latest.customPlaces.any((item) => item['id'] == placeId)) continue;
      latest = await store.addCustomPlace(
        latest,
        {
          'id': placeId,
          'kind': 'other',
          'mmName': point.name,
          'engName': point.subtitle,
          'latitude': point.latitude,
          'longitude': point.longitude,
          'description': post.authorName.isEmpty
              ? 'မျှဝေထားသော ခရီးမှတ်တိုင်'
              : '${post.authorName} မျှဝေသော ခရီးမှ',
          'cityId': city.id,
          'images': const <String>[],
        },
        markVisited: false,
      );
    }
    await store.addCustomRoute(latest, {
      'id': routeId,
      'name': routeName,
      'description': post.authorName.isEmpty
          ? 'မျှဝေထားသော ခရီးလမ်းကြောင်း'
          : '${post.authorName} မျှဝေသော ခရီးလမ်းကြောင်း',
      'placeIds': placeIds,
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

  Future<UserJourney> upsertTripLog(TripLog log) async {
    final latest = await load();
    final exists = latest.tripLogs.any((item) => item.id == log.id);
    return _save(
      latest.copyWith(
        tripLogs: exists
            ? [
                for (final item in latest.tripLogs)
                  if (item.id == log.id) log else item,
              ]
            : [...latest.tripLogs, log],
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

  Future<String> exportRaw() async {
    final file = await _dataFile();
    if (!await file.exists()) {
      return const JsonEncoder.withIndent('  ').convert(
        const AppUserData.empty().toJson(),
      );
    }
    return file.readAsString();
  }

  Future<UserJourney> importRaw(String raw) async {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Backup JSON ပုံစံမမှန်ပါ။');
    }
    final imported = AppUserData.fromJson(Map<String, dynamic>.from(decoded));
    await _writeApp(await _dataFile(), imported);
    _hydrate(imported);
    return imported.journeyFor(cityId);
  }

  Future<UserJourney> _toggle(
    UserJourney current,
    String placeId, {
    required bool visited,
  }) async {
    final ids = {
      ...(visited ? current.visitedPlaceIds : current.favoritePlaceIds),
    };
    ids.contains(placeId) ? ids.remove(placeId) : ids.add(placeId);
    final updated = visited
        ? current.copyWith(visitedPlaceIds: ids)
        : current.copyWith(favoritePlaceIds: ids);
    return _save(updated);
  }

  Future<UserJourney> _save(UserJourney journey) async {
    final latest = await loadApp();
    final updated = latest.copyWith(
      activeCityId: cityId,
      cities: {...latest.cities, cityId: journey},
    );
    await _writeApp(await _dataFile(), updated);
    return journey;
  }

  static Future<File> _dataFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}${Platform.pathSeparator}$_fileName');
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
    if (!AppSettings.instance.isLoggedIn) return;
    unawaited(() async {
      try {
        await ApiClient.instance.upsertUserPlace(place);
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
    if (!_suppressSync) afterWrite?.call(data);
  }
}

