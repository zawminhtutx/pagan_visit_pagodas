import 'package:latlong2/latlong.dart';

/// Public-transport lines for cities beyond Yangon (Bangkok, Prague, …)
/// served by the backend (`/cities/:cityId/transit/*`, login required,
/// any logged-in user — guests get 401).
///
/// Response shapes mirror the Yangon YBS endpoints, plus `mode`
/// (skytrain / metro / rail / ferry / tram / train / bus), line `color`,
/// Burmese/English names, `from` / `to` terminals and an `approximate`
/// flag: seeded lines cover the main stations only, so coordinates and
/// stop lists are indicative, not an official timetable.
///
/// Parsing is deliberately tolerant (alternate key spellings, string or
/// numeric ids, LineString or MultiLineString geometry) so a slightly
/// different backend shape degrades to empty states instead of crashing.

/// Canonical transit city id for a selected catalog city, or null when
/// the city has no seeded transit lines. Accepts the aliases the backend
/// and recommended-places dataset use (`bangkok` / `city-bangkok`,
/// `prague` / `city-prague` / `praha`) and falls back to the English
/// city name, so the Routes tab can gate its transit card on this alone.
String? transitCityIdFor(String cityId, {String engName = ''}) {
  final id = cityId.trim().toLowerCase();
  final name = engName.trim().toLowerCase();
  bool matches(List<String> aliases) =>
      aliases.contains(id) || aliases.contains(name);
  if (matches(const ['bangkok', 'city-bangkok', 'bkk'])) return 'bangkok';
  if (matches(const ['prague', 'city-prague', 'praha'])) return 'prague';
  return null;
}

/// Canonical transit entry id for any city with seeded lines,
/// including Yangon (`yangon`, served by the dedicated YBS pages).
/// Null when the city has no transit lines. Explore uses this for
/// the selected browsing city; Trips uses
/// [tripsTransitEntryCityIdFor] instead (current location only).
String? transitEntryCityIdFor(String cityId, {String engName = ''}) {
  final id = cityId.trim().toLowerCase();
  final name = engName.trim().toLowerCase();
  if (id == 'yangon' || id == 'city-yangon' || name == 'yangon') {
    return 'yangon';
  }
  return transitCityIdFor(cityId, engName: engName);
}

/// Transit entry for the Trips screen: current location only.
/// The manually selected browsing city never surfaces transit here —
/// no GPS fix, no known city nearby, or a current city without
/// seeded lines all hide the card.
String? tripsTransitEntryCityIdFor({
  required bool hasCurrentLocation,
  required String currentCityId,
  String currentCityEngName = '',
}) {
  if (!hasCurrentLocation) return null;
  return transitEntryCityIdFor(
    currentCityId,
    engName: currentCityEngName,
  );
}

String _str(Object? value) => value?.toString().trim() ?? '';

String _firstStr(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = _str(json[key]);
    if (value.isNotEmpty) return value;
  }
  return '';
}

double _double(Object? value) =>
    value is num ? value.toDouble() : double.tryParse(_str(value)) ?? 0;

int _int(Object? value) =>
    value is num ? value.toInt() : int.tryParse(_str(value)) ?? 0;

/// Parses a line colour (`#RRGGBB`, `RRGGBB`, `#AARRGGBB` or an ARGB int)
/// into an ARGB int for `Color(...)`, or null when absent/unparseable so
/// the UI can fall back to the brand terracotta.
int? transitColorValue(Object? raw) {
  if (raw is num) return raw.toInt();
  var hex = _str(raw).replaceFirst('#', '');
  if (hex.length == 3) {
    hex = hex.split('').map((c) => '$c$c').join();
  }
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return null;
  return int.tryParse(hex, radix: 16);
}

/// Shared fields of a transit line, in list and detail responses alike.
mixin _TransitLineFields {
  String get id;
  String get mode;
  String get shortName;
  String get nameMy;
  String get nameEn;
  String get from;
  String get to;
  String get fromMy;
  String get toMy;
  int? get colorValue;
  bool get approximate;

  /// Descriptive name in the UI language, falling back to the other
  /// language and finally to the line's short name.
  String displayName({required bool isMy}) {
    final primary = isMy ? nameMy : nameEn;
    if (primary.isNotEmpty) return primary;
    final secondary = isMy ? nameEn : nameMy;
    return secondary.isNotEmpty ? secondary : shortName;
  }

  String fromLabel({required bool isMy}) =>
      isMy && fromMy.isNotEmpty ? fromMy : from;

  String toLabel({required bool isMy}) => isMy && toMy.isNotEmpty ? toMy : to;
}

typedef _LineFields = ({
  String id,
  String mode,
  String shortName,
  String nameMy,
  String nameEn,
  String from,
  String to,
  String fromMy,
  String toMy,
  int? colorValue,
  bool approximate,
});

_LineFields _parseLine(Map<String, dynamic> json) {
  final id = _str(json['id'] ?? json['routeId'] ?? json['code']);
  final shortName = _firstStr(json, const [
    'shortName',
    'line',
    'code',
    'number',
    'nameEn',
    'name',
  ]);
  return (
    id: id,
    mode: _firstStr(json, const ['mode', 'type', 'kind']).toLowerCase(),
    shortName: shortName.isNotEmpty ? shortName : id,
    nameMy: _firstStr(json, const ['nameMy', 'mmName', 'nameMm', 'myName']),
    nameEn: _firstStr(json, const ['nameEn', 'engName', 'enName', 'name']),
    from: _firstStr(json, const ['from', 'fromEn', 'origin', 'start']),
    to: _firstStr(json, const ['to', 'toEn', 'destination', 'end']),
    fromMy: _firstStr(json, const ['fromMy', 'fromMm']),
    toMy: _firstStr(json, const ['toMy', 'toMm']),
    colorValue: transitColorValue(json['color'] ?? json['colour']),
    approximate: json['approximate'] == true || json['approx'] == true,
  );
}

class TransitRouteSummary with _TransitLineFields {
  const TransitRouteSummary({
    required this.id,
    required this.mode,
    required this.shortName,
    required this.nameMy,
    required this.nameEn,
    required this.from,
    required this.to,
    required this.fromMy,
    required this.toMy,
    required this.colorValue,
    required this.approximate,
    required this.stopCount,
  });

  factory TransitRouteSummary.fromJson(Map<String, dynamic> json) {
    final line = _parseLine(json);
    return TransitRouteSummary(
      id: line.id,
      mode: line.mode,
      shortName: line.shortName,
      nameMy: line.nameMy,
      nameEn: line.nameEn,
      from: line.from,
      to: line.to,
      fromMy: line.fromMy,
      toMy: line.toMy,
      colorValue: line.colorValue,
      approximate: line.approximate,
      stopCount: _int(json['stopCount'] ?? json['stopsCount']),
    );
  }

  @override
  final String id;
  @override
  final String mode;
  @override
  final String shortName;
  @override
  final String nameMy;
  @override
  final String nameEn;
  @override
  final String from;
  @override
  final String to;
  @override
  final String fromMy;
  @override
  final String toMy;
  @override
  final int? colorValue;
  @override
  final bool approximate;
  final int stopCount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'mode': mode,
    'shortName': shortName,
    'nameMy': nameMy,
    'nameEn': nameEn,
    'from': from,
    'to': to,
    'fromMy': fromMy,
    'toMy': toMy,
    'color': colorValue,
    'approximate': approximate,
    'stopCount': stopCount,
  };
}

class TransitStop {
  const TransitStop({
    required this.id,
    required this.nameMy,
    required this.nameEn,
    required this.latitude,
    required this.longitude,
    this.routeIds = const [],
  });

  factory TransitStop.fromJson(Map<String, dynamic> json) => TransitStop(
    id: _str(json['id'] ?? json['stopId']),
    nameMy: _firstStr(json, const ['nameMy', 'mmName', 'nameMm', 'myName']),
    nameEn: _firstStr(json, const ['nameEn', 'engName', 'enName', 'name']),
    latitude: _double(json['latitude'] ?? json['lat']),
    longitude: _double(json['longitude'] ?? json['lng'] ?? json['lon']),
    routeIds: [
      for (final id in json['routeIds'] as List? ?? const [])
        if (_str(id).isNotEmpty) _str(id),
    ],
  );

  final String id;
  final String nameMy;
  final String nameEn;
  final double latitude;
  final double longitude;
  final List<String> routeIds;

  LatLng get point => LatLng(latitude, longitude);

  String displayName({required bool isMy}) {
    final primary = isMy ? nameMy : nameEn;
    if (primary.isNotEmpty) return primary;
    return isMy ? nameEn : nameMy;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nameMy': nameMy,
    'nameEn': nameEn,
    'latitude': latitude,
    'longitude': longitude,
    'routeIds': routeIds,
  };
}

class TransitRouteDetail with _TransitLineFields {
  const TransitRouteDetail({
    required this.id,
    required this.mode,
    required this.shortName,
    required this.nameMy,
    required this.nameEn,
    required this.from,
    required this.to,
    required this.fromMy,
    required this.toMy,
    required this.colorValue,
    required this.approximate,
    required this.stops,
    required this.lines,
  });

  factory TransitRouteDetail.fromJson(Map<String, dynamic> json) {
    final line = _parseLine(json);
    final stops = [
      for (final raw in json['stops'] as List? ?? const [])
        if (raw is Map) TransitStop.fromJson(Map<String, dynamic>.from(raw)),
    ];
    final lines = _geometryLines(json['geometry']);
    return TransitRouteDetail(
      id: line.id,
      mode: line.mode,
      shortName: line.shortName,
      nameMy: line.nameMy,
      nameEn: line.nameEn,
      from: line.from,
      to: line.to,
      fromMy: line.fromMy,
      toMy: line.toMy,
      colorValue: line.colorValue,
      approximate: line.approximate,
      stops: stops,
      // No usable geometry (e.g. intercity train before the backend
      // seeds a track): join the stops so the map still shows the line.
      lines: lines.isNotEmpty
          ? lines
          : [
              if (stops.length > 1) [for (final stop in stops) stop.point],
            ],
    );
  }

  @override
  final String id;
  @override
  final String mode;
  @override
  final String shortName;
  @override
  final String nameMy;
  @override
  final String nameEn;
  @override
  final String from;
  @override
  final String to;
  @override
  final String fromMy;
  @override
  final String toMy;
  @override
  final int? colorValue;
  @override
  final bool approximate;
  final List<TransitStop> stops;

  /// Route polylines (GeoJSON [longitude, latitude] already flipped).
  final List<List<LatLng>> lines;
}

/// GeoJSON LineString / MultiLineString coordinates are [lng, lat].
List<List<LatLng>> _geometryLines(Object? geometry) {
  if (geometry is! Map) return const [];
  final coordinates = geometry['coordinates'];
  if (coordinates is! List || coordinates.isEmpty) return const [];

  List<LatLng> parseLine(List<dynamic> line) => [
    for (final coord in line)
      if (coord is List && coord.length >= 2)
        LatLng(_double(coord[1]), _double(coord[0])),
  ];

  // LineString: coordinates[0] is a [lng, lat] pair of numbers.
  // MultiLineString: coordinates[0] is a list of such pairs.
  final first = coordinates.first;
  if (first is List && first.isNotEmpty && first.first is num) {
    final line = parseLine(coordinates);
    return line.length > 1 ? [line] : const [];
  }
  return [
    for (final line in coordinates)
      if (line is List && parseLine(line).length > 1) parseLine(line),
  ];
}

extension TransitRouteDetailJson on TransitRouteDetail {
  /// Shape [TransitRouteDetail.fromJson] reads back, for offline cache.
  Map<String, dynamic> toJson() => {
    'id': id,
    'mode': mode,
    'shortName': shortName,
    'nameMy': nameMy,
    'nameEn': nameEn,
    'from': from,
    'to': to,
    'fromMy': fromMy,
    'toMy': toMy,
    'color': colorValue,
    'approximate': approximate,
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
