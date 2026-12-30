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

/// Cities whose transit card is built into the app. These always show
/// (guest, offline, or a failed city-index fetch) so an index outage
/// can never make Yangon YBS / Bangkok / Prague disappear; admin-added
/// cities beyond these are discovered from the backend index
/// (`GET /transit/cities`, see [TransitCityIndexEntry]).
const seededTransitCityIds = {'yangon', 'bangkok', 'prague'};

/// Canonical transit city id: lower-case slug with any `city-` prefix
/// stripped and known aliases folded (`bkk` -> `bangkok`,
/// `praha` -> `prague`). Applied to catalog ids, index ids and English
/// names alike so `city-mandalay`, `Mandalay` and `mandalay` all match.
String normalizeTransitCityId(String raw) {
  var id = raw.trim().toLowerCase().replaceAll(RegExp(r'[\s_]+'), '-');
  while (id.startsWith('city-')) {
    id = id.substring('city-'.length);
  }
  return switch (id) {
    'bkk' => 'bangkok',
    'praha' => 'prague',
    _ => id,
  };
}

/// Canonical country id for matching an index entry against the
/// selected browsing country, which may carry ISO codes (`MM`) or
/// prefixed ids (`country-myanmar`) while the index uses names.
/// Mirrors `normalizeRecommendedCountryId`; a missing country means
/// Myanmar, as in every pre-country dataset in the app.
String normalizeTransitCountryId(String raw) =>
    switch (raw.trim().toLowerCase()) {
      '' || 'mm' || 'myanmar' || 'country-myanmar' || 'burma' => 'myanmar',
      'th' || 'thailand' || 'country-thailand' => 'thailand',
      'cz' || 'czechia' || 'czech republic' || 'country-czechia' =>
        'czechia',
      final other =>
        other.startsWith('country-')
            ? other.substring('country-'.length)
            : other,
    };

/// One city with admin transit lines, from `GET /transit/cities`
/// (`{cities: [{cityId, countryId, mmName, engName, routeCount,
/// stopCount, version, etag}]}`). This is how a newly added city
/// (e.g. Mandalay) surfaces in the app without an app update: the
/// card opens `TransitRoutesPage(cityId: entry.cityId)`, whose
/// existing version/etag cache refresh then loads its lines.
class TransitCityIndexEntry {
  const TransitCityIndexEntry({
    required this.cityId,
    this.countryId = 'myanmar',
    this.mmName = '',
    this.engName = '',
    this.routeCount,
    this.stopCount,
    this.version = '',
    this.etag = '',
  });

  factory TransitCityIndexEntry.fromJson(Map<String, dynamic> json) {
    int? count(Object? value) => switch (value) {
      num() => value.toInt(),
      String() => int.tryParse(value.trim()),
      _ => null,
    };
    return TransitCityIndexEntry(
      cityId: normalizeTransitCityId(
        _firstStr(json, const ['cityId', 'id', 'city']),
      ),
      countryId: normalizeTransitCountryId(
        _firstStr(json, const ['countryId', 'country']),
      ),
      mmName: _firstStr(json, const ['mmName', 'nameMy', 'nameMm', 'myName']),
      engName: _firstStr(json, const [
        'engName',
        'nameEn',
        'enName',
        'name',
      ]),
      routeCount: count(json['routeCount'] ?? json['routesCount']),
      stopCount: count(json['stopCount'] ?? json['stopsCount']),
      version: _str(json['version']),
      etag: _str(json['etag']),
    );
  }

  /// Canonical id (see [normalizeTransitCityId]); also the id handed
  /// to the per-city transit endpoints.
  final String cityId;
  final String countryId;
  final String mmName;
  final String engName;

  /// Null when the backend did not send a count (unknown, not zero):
  /// only an explicit zero hides the city, since it has no lines.
  final int? routeCount;
  final int? stopCount;
  final String version;
  final String etag;

  bool get hasLines => routeCount == null || routeCount! > 0;
  bool get isSeeded => seededTransitCityIds.contains(cityId);

  Map<String, dynamic> toJson() => {
    'cityId': cityId,
    'countryId': countryId,
    'mmName': mmName,
    'engName': engName,
    'routeCount': routeCount,
    'stopCount': stopCount,
    'version': version,
    'etag': etag,
  };
}

/// Parses the `GET /transit/cities` payload (or the cached copy of
/// it): `{cities: [...]}` or a bare list. Rows without a city id or
/// with an explicit zero route count are dropped, duplicates by
/// canonical id keep the first row, and a malformed payload yields
/// an empty index — the seeded cards still show either way.
List<TransitCityIndexEntry> parseTransitCityIndex(Object? payload) {
  final rows = switch (payload) {
    Map() => payload['cities'],
    List() => payload,
    _ => null,
  };
  if (rows is! List) return const [];
  final seen = <String>{};
  final entries = <TransitCityIndexEntry>[];
  for (final raw in rows) {
    if (raw is! Map) continue;
    final entry = TransitCityIndexEntry.fromJson(
      Map<String, dynamic>.from(raw),
    );
    if (entry.cityId.isEmpty || !entry.hasLines) continue;
    if (seen.add(entry.cityId)) entries.add(entry);
  }
  return entries;
}

/// Stable fingerprint of an index, so screens only rebuild when a
/// refresh actually changed something (no rebuild loops).
String transitCityIndexSignature(List<TransitCityIndexEntry> index) => [
  for (final entry in index)
    '${entry.cityId}|${entry.countryId}|${entry.mmName}|${entry.engName}'
        '|${entry.routeCount}|${entry.stopCount}|${entry.version}'
        '|${entry.etag}',
].join(';');

/// The index entry for a catalog city, matched by canonical id or
/// English name on either side (`city-mandalay` / `Mandalay` /
/// a custom city named Mandalay all find the `mandalay` entry).
TransitCityIndexEntry? transitIndexEntryFor(
  String cityId, {
  String engName = '',
  Iterable<TransitCityIndexEntry> index = const [],
}) {
  final id = normalizeTransitCityId(cityId);
  final name = normalizeTransitCityId(engName);
  for (final entry in index) {
    final entryName = normalizeTransitCityId(entry.engName);
    if (entry.cityId == id ||
        (name.isNotEmpty && (entry.cityId == name || entryName == name)) ||
        (entryName.isNotEmpty && entryName == id)) {
      return entry;
    }
  }
  return null;
}

/// Canonical transit city id for a selected catalog city, or null when
/// the city has no transit lines. Seeded Bangkok/Prague match by
/// alias or English name even with an empty [index] (guest/offline);
/// any other city matches only when the backend index lists it.
/// Yangon is excluded here — it keeps its dedicated YBS pages; see
/// [transitEntryCityIdFor].
String? transitCityIdFor(
  String cityId, {
  String engName = '',
  Iterable<TransitCityIndexEntry> index = const [],
}) {
  final id = normalizeTransitCityId(cityId);
  final name = normalizeTransitCityId(engName);
  if (id == 'bangkok' || name == 'bangkok') return 'bangkok';
  if (id == 'prague' || name == 'prague') return 'prague';
  final entry = transitIndexEntryFor(cityId, engName: engName, index: index);
  return entry == null || entry.cityId == 'yangon' ? null : entry.cityId;
}

/// Canonical transit entry id for any city with transit lines,
/// including Yangon (`yangon`, served by the dedicated YBS pages).
/// Null when the city has no lines. Explore uses this for the
/// selected browsing city; Trips uses [tripsTransitEntryCityIdFor]
/// instead (current location only).
String? transitEntryCityIdFor(
  String cityId, {
  String engName = '',
  Iterable<TransitCityIndexEntry> index = const [],
}) {
  final id = normalizeTransitCityId(cityId);
  final name = normalizeTransitCityId(engName);
  if (id == 'yangon' || name == 'yangon') return 'yangon';
  return transitCityIdFor(cityId, engName: engName, index: index);
}

/// Transit entry for the Trips screen: current location only.
/// The manually selected browsing city never surfaces transit here —
/// no GPS fix, no known city nearby, or a current city without
/// transit lines (seeded or in the backend [index]) all hide the card.
String? tripsTransitEntryCityIdFor({
  required bool hasCurrentLocation,
  required String currentCityId,
  String currentCityEngName = '',
  Iterable<TransitCityIndexEntry> index = const [],
}) {
  if (!hasCurrentLocation) return null;
  return transitEntryCityIdFor(
    currentCityId,
    engName: currentCityEngName,
    index: index,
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
