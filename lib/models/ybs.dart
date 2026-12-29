import 'package:latlong2/latlong.dart';

/// Yangon YBS bus data served by the backend
/// (`/cities/yangon/ybs/*`, login required, any logged-in user).
/// Source: vincent-paing/Yangon-Bus-Data (Apache-2.0), 2017 community data.
class YbsRouteSummary {
  const YbsRouteSummary({
    required this.id,
    required this.busType,
    required this.from,
    required this.to,
    required this.stopCount,
  });

  factory YbsRouteSummary.fromJson(Map<String, dynamic> json) =>
      YbsRouteSummary(
        id: (json['id'] as num?)?.toInt() ?? 0,
        busType: (json['busType'] as num?)?.toInt(),
        from: json['from']?.toString() ?? '',
        to: json['to']?.toString() ?? '',
        stopCount: (json['stopCount'] as num?)?.toInt() ?? 0,
      );

  final int id;
  final int? busType;
  final String from;
  final String to;
  final int stopCount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'busType': busType,
    'from': from,
    'to': to,
    'stopCount': stopCount,
  };
}

class YbsStop {
  const YbsStop({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.routeIds = const [],
  });

  factory YbsStop.fromJson(Map<String, dynamic> json) => YbsStop(
    name: json['name']?.toString() ?? '',
    latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
    longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
    routeIds: [
      for (final id in json['routeIds'] as List? ?? const [])
        if (id is num) id.toInt(),
    ],
  );

  final String name;
  final double latitude;
  final double longitude;
  final List<int> routeIds;

  LatLng get point => LatLng(latitude, longitude);

  Map<String, dynamic> toJson() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
    'routeIds': routeIds,
  };
}

class YbsRouteDetail {
  const YbsRouteDetail({
    required this.id,
    required this.busType,
    required this.from,
    required this.to,
    required this.stops,
    required this.lines,
  });

  factory YbsRouteDetail.fromJson(Map<String, dynamic> json) {
    final geometry = json['geometry'] is Map
        ? Map<String, dynamic>.from(json['geometry'] as Map)
        : const <String, dynamic>{};
    return YbsRouteDetail(
      id: (json['id'] as num?)?.toInt() ?? 0,
      busType: (json['busType'] as num?)?.toInt(),
      from: json['from']?.toString() ?? '',
      to: json['to']?.toString() ?? '',
      stops: [
        for (final raw in json['stops'] as List? ?? const [])
          if (raw is Map) YbsStop.fromJson(Map<String, dynamic>.from(raw)),
      ],
      // GeoJSON MultiLineString coordinates are [longitude, latitude].
      lines: [
        for (final line in geometry['coordinates'] as List? ?? const [])
          if (line is List)
            [
              for (final coord in line)
                if (coord is List && coord.length >= 2)
                  LatLng(
                    (coord[1] as num).toDouble(),
                    (coord[0] as num).toDouble(),
                  ),
            ],
      ],
    );
  }

  final int id;
  final int? busType;
  final String from;
  final String to;
  final List<YbsStop> stops;
  final List<List<LatLng>> lines;
}

extension YbsRouteDetailJson on YbsRouteDetail {
  /// Shape [YbsRouteDetail.fromJson] reads back, for the offline cache.
  Map<String, dynamic> toJson() => {
    'id': id,
    'busType': busType,
    'from': from,
    'to': to,
    'stops': [for (final stop in stops) stop.toJson()],
    'geometry': {
      'type': 'MultiLineString',
      'coordinates': [
        for (final line in lines)
          [
            for (final point in line) [point.longitude, point.latitude],
          ],
      ],
    },
  };
}
