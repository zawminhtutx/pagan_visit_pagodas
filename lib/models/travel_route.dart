

import 'package:bagan_pilgrimage/models/pagoda.dart';

class TravelRoute {
  const TravelRoute({
    required this.id,
    required this.name,
    required this.description,
    required this.placeIds,
    this.cityId = 'bagan',
    this.waypoints = const [],
    this.sourcePostId = '',
  });
  factory TravelRoute.fromJson(
    Map<String, dynamic> json, {
    String cityId = 'bagan',
  }) => TravelRoute(
    id: json['TravelRouteId'] as String,
    name: json['TravelRouteName'] as String,
    description: json['TravelRouteDescription'] as String,
    placeIds: (json['PagodaList'] as List<dynamic>).cast<String>(),
    cityId: cityId,
  );
  factory TravelRoute.fromLocalJson(Map<String, dynamic> json) => TravelRoute(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    placeIds: [
      for (final id in json['placeIds'] as List<dynamic>? ?? const [])
        id.toString(),
    ],
    cityId: json['cityId']?.toString() ?? 'bagan',
    // Trip locations travel with the trip: a saved/shared trip stores
    // its start/middle/end points embedded here as one unit, never as
    // individual custom/shared places (which leaked into the
    // recommended-places list). Legacy routes may carry the snapshots
    // under `places`.
    waypoints: [
      for (final raw in (json['waypoints'] as List? ?? json['places'] as List? ?? const []))
        if (raw is Map) Pagoda.fromLocalJson(Map<String, dynamic>.from(raw)),
    ],
    sourcePostId: json['sourcePostId']?.toString() ?? '',
  );
  factory TravelRoute.fromCatalog(
    Map<String, dynamic> json, {
    required String cityId,
  }) {
    if (json['TravelRouteId'] != null || json['PagodaList'] != null) {
      return TravelRoute.fromJson(json, cityId: cityId);
    }
    return TravelRoute.fromLocalJson({...json, 'cityId': json['cityId'] ?? cityId});
  }
  final String id;
  final String name;
  final String description;
  final List<String> placeIds;
  final String cityId;

  /// Embedded trip points (start/middle/end) owned by this trip unit.
  /// They resolve [placeIds] offline without existing as standalone
  /// places in customPlaces / shared places / recommended places.
  final List<Pagoda> waypoints;
  final String sourcePostId;
  bool get isCustom => id.startsWith('local-route-');
  Map<String, dynamic> toLocalJson() => {
    'id': id,
    'name': name,
    'description': description,
    'placeIds': placeIds,
    'cityId': cityId,
    if (waypoints.isNotEmpty)
      'waypoints': [for (final place in waypoints) place.toLocalJson()],
    if (sourcePostId.isNotEmpty) 'sourcePostId': sourcePostId,
  };
  Map<String, dynamic> toCatalogJson() => toLocalJson();
}
