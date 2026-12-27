import 'package:bagan_pilgrimage/models/country_catalog.dart';
import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/travel_route.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';

class CityCatalog {
  const CityCatalog({
    required this.city,
    required this.places,
    required this.routes,
  });

  final TripCity city;
  final List<Pagoda> places;
  final List<TravelRoute> routes;

  factory CityCatalog.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? json['cityId'] ?? '').toString();
    final payload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;
    final details = <String, String>{};
    for (final raw in payload['Tbl_BaganMapInfoDetailData'] as List? ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, dynamic>.from(raw);
      final placeId = row['Id']?.toString();
      if (placeId == null || placeId.isEmpty) continue;
      details[placeId] = row['Description']?.toString() ?? '';
    }
    for (final raw in payload['details'] as List? ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, dynamic>.from(raw);
      final placeId = (row['id'] ?? row['Id'])?.toString();
      if (placeId == null || placeId.isEmpty) continue;
      details[placeId] = (row['description'] ?? row['Description'])?.toString() ?? '';
    }
    final placeRows =
        payload['places'] as List? ??
        payload['Tbl_BaganMapInfoData'] as List? ??
        const [];
    final routeRows =
        payload['routes'] as List? ??
        payload['Tbl_TravelRouteListData'] as List? ??
        const [];
    return CityCatalog(
      city: TripCity(
        id: id,
        mmName: json['mmName']?.toString() ?? '',
        engName: json['engName']?.toString() ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
        countryId: _countryIdOf(json),
        available: true,
      ),
      places: [
        for (final raw in placeRows)
          if (raw is Map)
            Pagoda.fromCatalog(
              Map<String, dynamic>.from(raw),
              cityId: id,
              description: details[(raw['id'] ?? raw['Id'])?.toString()],
            ),
      ],
      routes: [
        for (final raw in routeRows)
          if (raw is Map)
            TravelRoute.fromCatalog(
              Map<String, dynamic>.from(raw),
              cityId: id,
            ),
      ],
    );
  }

  static String _countryIdOf(Map<String, dynamic> json) {
    final direct = json['countryId']?.toString() ?? '';
    if (direct.isNotEmpty) return direct;
    final nested = json['country'];
    if (nested is Map) {
      final id = nested['id']?.toString() ?? '';
      if (id.isNotEmpty) return id;
    }
    // Old backend / old cache: no country field means Myanmar.
    return TravelCountry.defaultCountryId;
  }

  Map<String, dynamic> toJson() => {
    'id': city.id,
    'countryId': city.countryId,
    'mmName': city.mmName,
    'engName': city.engName,
    'latitude': city.latitude,
    'longitude': city.longitude,
    'places': [for (final place in places) place.toCatalogJson()],
    'routes': [for (final route in routes) route.toCatalogJson()],
  };
}
