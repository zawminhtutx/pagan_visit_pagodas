import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

const Object _keepActiveRoute = Object();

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
    this.activeRouteId,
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
      activeRouteId = null;

  factory UserJourney.fromJson(Map<String, dynamic> json) => UserJourney(
    visitedPlaceIds: _stringSet(json['visitedPlaceIds']),
    favoritePlaceIds: _stringSet(json['favoritePlaceIds']),
    notes: _stringMap(json['notes']),
    historyOverrides: _stringMap(json['historyOverrides']),
    customPlaces: _mapList(json['customPlaces']),
    customRoutes: _mapList(json['customRoutes']),
    savedRouteIds: _stringSet(json['savedRouteIds']),
    routePlaceOrders: _stringListMap(json['routePlaceOrders']),
    activeRouteId: json['activeRouteId'] as String?,
  );

  final Set<String> visitedPlaceIds;
  final Set<String> favoritePlaceIds;
  final Map<String, String> notes;
  final Map<String, String> historyOverrides;
  final List<Map<String, dynamic>> customPlaces;
  final List<Map<String, dynamic>> customRoutes;
  final Set<String> savedRouteIds;
  final Map<String, List<String>> routePlaceOrders;
  final String? activeRouteId;

  bool isVisited(String placeId) => visitedPlaceIds.contains(placeId);
  bool isFavorite(String placeId) => favoritePlaceIds.contains(placeId);
  bool isRouteSaved(String routeId) => savedRouteIds.contains(routeId);
  bool isActiveRoute(String routeId) => activeRouteId == routeId;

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
    'version': 4,
    'visitedPlaceIds': visitedPlaceIds.toList(),
    'favoritePlaceIds': favoritePlaceIds.toList(),
    'notes': notes,
    'customPlaces': customPlaces,
    'historyOverrides': historyOverrides,
    'customRoutes': customRoutes,
    'savedRouteIds': savedRouteIds.toList()..sort(),
    'routePlaceOrders': routePlaceOrders,
    'activeRouteId': activeRouteId,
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
    Object? activeRouteId = _keepActiveRoute,
  }) => UserJourney(
    visitedPlaceIds: visitedPlaceIds ?? this.visitedPlaceIds,
    favoritePlaceIds: favoritePlaceIds ?? this.favoritePlaceIds,
    notes: notes ?? this.notes,
    historyOverrides: historyOverrides ?? this.historyOverrides,
    customPlaces: customPlaces ?? this.customPlaces,
    customRoutes: customRoutes ?? this.customRoutes,
    savedRouteIds: savedRouteIds ?? this.savedRouteIds,
    routePlaceOrders: routePlaceOrders ?? this.routePlaceOrders,
    activeRouteId: identical(activeRouteId, _keepActiveRoute)
        ? this.activeRouteId
        : activeRouteId as String?,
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

class JourneyStore {
  static const _fileName = 'bagan_user_data.json';

  Future<UserJourney> load() async {
    final file = await _file();
    if (!await file.exists()) {
      final journey = const UserJourney.empty();
      await _write(file, journey);
      return journey;
    }

    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return const UserJourney.empty();
      return UserJourney.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return const UserJourney.empty();
    }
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
    return _save(
      latest.copyWith(
        customPlaces: [...latest.customPlaces, place],
        visitedPlaceIds: visited,
      ),
    );
  }

  Future<UserJourney> addCustomRoute(
    UserJourney _,
    Map<String, dynamic> route,
  ) async {
    final latest = await load();
    final routeId = route['id'] as String?;
    return _save(
      latest.copyWith(
        customRoutes: [...latest.customRoutes, Map<String, dynamic>.from(route)],
        routePlaceOrders: {
          ...latest.routePlaceOrders,
          if (routeId != null && route['placeIds'] is List)
            routeId: [
              for (final id in route['placeIds'] as List) id.toString(),
            ],
        },
        activeRouteId: routeId ?? latest.activeRouteId,
      ),
    );
  }

  Future<UserJourney> savePlaceOrder(
    UserJourney _,
    String routeId,
    List<String> placeIds,
  ) async {
    final latest = await load();
    return _save(
      latest.copyWith(
        routePlaceOrders: {...latest.routePlaceOrders, routeId: placeIds},
        customRoutes: [
          for (final route in latest.customRoutes)
            if (route['id'] == routeId)
              {...route, 'placeIds': placeIds}
            else
              route,
        ],
      ),
    );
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

  Future<UserJourney> removeCustomPlace(
    UserJourney current,
    String placeId,
  ) => _save(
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

  Future<UserJourney> removeCustomRoute(
    UserJourney current,
    String routeId,
  ) => _save(
    current.copyWith(
      customRoutes: current.customRoutes
          .where((route) => route['id'] != routeId)
          .toList(),
      activeRouteId: current.activeRouteId == routeId
          ? null
          : current.activeRouteId,
    ),
  );

  Future<String> exportRaw() async {
    final file = await _file();
    if (!await file.exists()) {
      return const JsonEncoder.withIndent('  ').convert(
        const UserJourney.empty().toJson(),
      );
    }
    return file.readAsString();
  }

  Future<UserJourney> importRaw(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Backup JSON ပုံစံမမှန်ပါ။');
    }
    return _save(UserJourney.fromJson(Map<String, dynamic>.from(decoded)));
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
    await _write(await _file(), journey);
    return journey;
  }

  Future<File> _file() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}${Platform.pathSeparator}$_fileName');
  }

  Future<void> _write(File file, UserJourney journey) => file.writeAsString(
    const JsonEncoder.withIndent('  ').convert(journey.toJson()),
  );
}
