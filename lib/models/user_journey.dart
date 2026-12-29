import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/travel_route.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/user_profile.dart';

const Object keepActiveRoute = Object();

class RouteProgress {
  const RouteProgress({required this.visited, required this.total});

  final int visited;
  final int total;

  double get fraction => total == 0 ? 0 : visited / total;
  bool get isComplete => total > 0 && visited >= total;
  String get label => '$visited / $total';
}

class UserJourney {
  const UserJourney({
    required this.visitedPlaceIds,
    required this.favoritePlaceIds,
    required this.notes,
    required this.historyOverrides,
    required this.customPlaces,
    required this.customRoutes,
    required this.savedRouteIds,
    required this.routePlaceOrders,
    this.placeStateUpdatedAt = const {},
    this.activeRouteId,
    this.tripLogs = const [],
  });

  const UserJourney.empty()
    : visitedPlaceIds = const {},
      favoritePlaceIds = const {},
      notes = const {},
      historyOverrides = const {},
      customPlaces = const [],
      customRoutes = const [],
      savedRouteIds = const {},
      routePlaceOrders = const {},
      placeStateUpdatedAt = const {},
      activeRouteId = null,
      tripLogs = const [];

  factory UserJourney.fromJson(Map<String, dynamic> json) => UserJourney(
    visitedPlaceIds: _stringSet(json['visitedPlaceIds']),
    favoritePlaceIds: _stringSet(json['favoritePlaceIds']),
    notes: _stringMap(json['notes']),
    historyOverrides: _stringMap(json['historyOverrides']),
    customPlaces: _mapList(json['customPlaces']),
    customRoutes: _mapList(json['customRoutes']),
    savedRouteIds: _stringSet(json['savedRouteIds']),
    routePlaceOrders: _stringListMap(json['routePlaceOrders']),
    placeStateUpdatedAt: _stringMap(json['placeStateUpdatedAt']),
    activeRouteId: json['activeRouteId'] as String?,
    tripLogs: [
      for (final item in _mapList(json['tripLogs'])) TripLog.fromJson(item),
    ],
  );

  final Set<String> visitedPlaceIds;
  final Set<String> favoritePlaceIds;
  final Map<String, String> notes;
  final Map<String, String> historyOverrides;
  final List<Map<String, dynamic>> customPlaces;
  final List<Map<String, dynamic>> customRoutes;
  final Set<String> savedRouteIds;
  final Map<String, List<String>> routePlaceOrders;

  /// Last-edit time (ISO) per want-to-go/visited flag, keyed
  /// `'<placeId>|WANT_TO_GO'` / `'<placeId>|VISITED'`. This is the
  /// last-write-wins clock for syncing marks with the server; marks made
  /// before this existed have no entry and lose to any real edit.
  final Map<String, String> placeStateUpdatedAt;
  final String? activeRouteId;
  final List<TripLog> tripLogs;

  /// Embedded trip points from every saved trip unit, for resolving a
  /// route's stops. These are not standalone places and must never be
  /// shown as place cards / map pins / recommended places.
  List<Pagoda> get routeWaypointPlaces => [
    for (final raw in customRoutes)
      ...TravelRoute.fromLocalJson(raw).waypoints,
  ];

  /// Places usable to resolve route stop ids: genuine custom places
  /// plus embedded trip waypoints.
  List<Pagoda> get placeExtras => [
    ...customPlaces.map(Pagoda.fromLocalJson),
    ...routeWaypointPlaces,
  ];

  bool isVisited(String placeId) => visitedPlaceIds.contains(placeId);
  bool isFavorite(String placeId) => favoritePlaceIds.contains(placeId);
  bool isRouteSaved(String routeId) => savedRouteIds.contains(routeId);
  bool isActiveRoute(String routeId) => activeRouteId == routeId;

  TripLog? get openTrip {
    for (final log in tripLogs.reversed) {
      if (log.isOpen) return log;
    }
    return null;
  }

  TripLog? get liveTrip {
    for (final log in tripLogs.reversed) {
      if (log.hasStarted) return log;
    }
    return null;
  }

  List<TripLog> tripsFor(String routeId) => [
    for (final log in tripLogs)
      if (log.routeId == routeId) log,
  ];

  List<String> placeOrderFor(String routeId, Iterable<String> fallback) {
    final saved = routePlaceOrders[routeId];
    if (saved != null && saved.isNotEmpty) return saved;
    return [...fallback];
  }

  RouteProgress progressFor(Iterable<String> placeIds) {
    final unique = placeIds.toSet();
    return RouteProgress(
      visited: unique.where(isVisited).length,
      total: unique.length,
    );
  }

  Map<String, dynamic> toJson() => {
    'visitedPlaceIds': visitedPlaceIds.toList(),
    'favoritePlaceIds': favoritePlaceIds.toList(),
    'notes': notes,
    'customPlaces': customPlaces,
    'historyOverrides': historyOverrides,
    'customRoutes': customRoutes,
    'savedRouteIds': savedRouteIds.toList()..sort(),
    'routePlaceOrders': routePlaceOrders,
    'placeStateUpdatedAt': placeStateUpdatedAt,
    'activeRouteId': activeRouteId,
    'tripLogs': [for (final log in tripLogs) log.toJson()],
  };

  UserJourney copyWith({
    Set<String>? visitedPlaceIds,
    Set<String>? favoritePlaceIds,
    Map<String, String>? notes,
    Map<String, String>? historyOverrides,
    List<Map<String, dynamic>>? customPlaces,
    List<Map<String, dynamic>>? customRoutes,
    Set<String>? savedRouteIds,
    Map<String, List<String>>? routePlaceOrders,
    Map<String, String>? placeStateUpdatedAt,
    Object? activeRouteId = keepActiveRoute,
    List<TripLog>? tripLogs,
  }) => UserJourney(
    visitedPlaceIds: visitedPlaceIds ?? this.visitedPlaceIds,
    favoritePlaceIds: favoritePlaceIds ?? this.favoritePlaceIds,
    notes: notes ?? this.notes,
    historyOverrides: historyOverrides ?? this.historyOverrides,
    customPlaces: customPlaces ?? this.customPlaces,
    customRoutes: customRoutes ?? this.customRoutes,
    savedRouteIds: savedRouteIds ?? this.savedRouteIds,
    routePlaceOrders: routePlaceOrders ?? this.routePlaceOrders,
    placeStateUpdatedAt: placeStateUpdatedAt ?? this.placeStateUpdatedAt,
    activeRouteId: identical(activeRouteId, keepActiveRoute)
        ? this.activeRouteId
        : activeRouteId as String?,
    tripLogs: tripLogs ?? this.tripLogs,
  );

  static Set<String> _stringSet(dynamic value) =>
      value is List ? value.whereType<String>().toSet() : <String>{};

  static Map<String, String> _stringMap(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry(key.toString(), item.toString()))
      : <String, String>{};

  static List<Map<String, dynamic>> _mapList(dynamic value) => value is List
      ? value
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
      : <Map<String, dynamic>>[];

  static Map<String, List<String>> _stringListMap(dynamic value) {
    if (value is! Map) return {};
    return value.map(
      (key, item) => MapEntry(
        key.toString(),
        item is List ? [for (final id in item) id.toString()] : <String>[],
      ),
    );
  }
}

class LiveTripRef {
  const LiveTripRef({required this.cityId, required this.log});

  final String cityId;
  final TripLog log;
}

class AppUserData {
  const AppUserData({
    required this.activeCityId,
    required this.cities,
    this.customCities = const [],
    this.profile = const UserProfileData.empty(),
    this.posts = const [],
    this.cachedFeed = const [],
    this.hasSelectedCity = false,
  });

  const AppUserData.empty()
    : activeCityId = 'bagan',
      cities = const {},
      customCities = const [],
      profile = const UserProfileData.empty(),
      posts = const [],
      cachedFeed = const [],
      hasSelectedCity = false;

  final String activeCityId;
  final bool hasSelectedCity;
  final Map<String, UserJourney> cities;
  final List<Map<String, dynamic>> customCities;
  final UserProfileData profile;
  final List<TravelPost> posts;
  final List<TravelPost> cachedFeed;

  UserJourney journeyFor(String cityId) =>
      cities[cityId] ?? const UserJourney.empty();

  LiveTripRef? get liveTrip {
    for (final entry in cities.entries) {
      final trip = entry.value.liveTrip;
      if (trip != null) return LiveTripRef(cityId: entry.key, log: trip);
    }
    return null;
  }

  /// The one ongoing trip across all cities, if any. A started
  /// (tracking/paused) trip wins over a merely prepared (ready) one, so
  /// "only one ongoing trip at a time" can be enforced globally even
  /// though logs are stored per city.
  LiveTripRef? get openTripRef {
    LiveTripRef? ready;
    for (final entry in cities.entries) {
      final trip = entry.value.openTrip;
      if (trip == null) continue;
      if (trip.hasStarted) return LiveTripRef(cityId: entry.key, log: trip);
      ready ??= LiveTripRef(cityId: entry.key, log: trip);
    }
    return ready;
  }

  factory AppUserData.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] is Map
        ? UserProfileData.fromJson(Map<String, dynamic>.from(json['profile'] as Map))
        : const UserProfileData.empty();
    final posts = [
      for (final item in json['posts'] as List? ?? const [])
        if (item is Map) TravelPost.fromJson(Map<String, dynamic>.from(item)),
    ];
    final cachedFeed = [
      for (final item in json['cachedFeed'] as List? ?? const [])
        if (item is Map) TravelPost.fromJson(Map<String, dynamic>.from(item)),
    ];
    if (json['cities'] is Map) {
      final raw = json['cities'] as Map;
      return AppUserData(
        activeCityId: json['activeCityId'] as String? ?? 'bagan',
        hasSelectedCity: json['hasSelectedCity'] == true,
        customCities: UserJourney._mapList(json['customCities']),
        profile: profile,
        posts: posts,
        cachedFeed: cachedFeed,
        cities: {
          for (final entry in raw.entries)
            if (entry.value is Map)
              entry.key.toString(): UserJourney.fromJson(
                Map<String, dynamic>.from(entry.value as Map),
              ),
        },
      );
    }
    return AppUserData(
      activeCityId: 'bagan',
      hasSelectedCity: json['hasSelectedCity'] == true,
      customCities: UserJourney._mapList(json['customCities']),
      profile: profile,
      posts: posts,
      cachedFeed: cachedFeed,
      cities: {'bagan': UserJourney.fromJson(json)},
    );
  }

  Map<String, dynamic> toJson() => {
    'version': 8,
    'activeCityId': activeCityId,
    'hasSelectedCity': hasSelectedCity,
    'pendingSync': true,
    'customCities': customCities,
    'profile': profile.toJson(),
    'posts': [for (final post in posts) post.toJson()],
    'cachedFeed': [for (final post in cachedFeed) post.toJson()],
    'cities': {
      for (final entry in cities.entries) entry.key: entry.value.toJson(),
    },
  };

  AppUserData copyWith({
    String? activeCityId,
    Map<String, UserJourney>? cities,
    List<Map<String, dynamic>>? customCities,
    UserProfileData? profile,
    List<TravelPost>? posts,
    List<TravelPost>? cachedFeed,
    bool? hasSelectedCity,
  }) => AppUserData(
    activeCityId: activeCityId ?? this.activeCityId,
    cities: cities ?? this.cities,
    customCities: customCities ?? this.customCities,
    profile: profile ?? this.profile,
    posts: posts ?? this.posts,
    cachedFeed: cachedFeed ?? this.cachedFeed,
    hasSelectedCity: hasSelectedCity ?? this.hasSelectedCity,
  );
}

