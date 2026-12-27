import 'dart:convert';

import 'package:latlong2/latlong.dart';

class OsrmRoute {
  const OsrmRoute({required this.points, required this.distanceKm});

  final List<LatLng> points;
  final double distanceKm;

  static OsrmRoute parse(String body) {
    final json = jsonDecode(body);
    if (json is! Map<String, dynamic> ||
        json['code'] != 'Ok' ||
        json['routes'] is! List ||
        (json['routes'] as List).isEmpty) {
      throw Exception('Route service မရရှိသေးပါ။');
    }
    final route = (json['routes'] as List).first as Map<String, dynamic>;
    final coordinates =
        (route['geometry'] as Map<String, dynamic>)['coordinates']
            as List<dynamic>;
    final points = [
      for (final item in coordinates)
        LatLng(
          ((item as List<dynamic>)[1] as num).toDouble(),
          (item[0] as num).toDouble(),
        ),
    ];
    if (points.isEmpty) {
      throw Exception('Route service မရရှိသေးပါ။');
    }
    return OsrmRoute(
      points: points,
      distanceKm: (route['distance'] as num).toDouble() / 1000,
    );
  }
}
