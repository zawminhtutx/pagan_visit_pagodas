import 'package:latlong2/latlong.dart';

/// A transit line the user created on this device only.
///
/// Personal lines live in the per-account local database and are never
/// uploaded: admin lines from the server are visible to every logged-in
/// user, personal lines only to their owner on this device.
class PersonalTransitStop {
  const PersonalTransitStop({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  factory PersonalTransitStop.fromJson(Map<String, dynamic> json) =>
      PersonalTransitStop(
        name: json['name']?.toString() ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      );

  final String name;
  final double latitude;
  final double longitude;

  LatLng get point => LatLng(latitude, longitude);

  Map<String, dynamic> toJson() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
  };
}

class PersonalTransitLine {
  const PersonalTransitLine({
    required this.id,
    required this.cityId,
    required this.name,
    this.mode = 'bus',
    this.colorValue,
    this.stops = const [],
    this.updatedAt,
  });

  factory PersonalTransitLine.fromJson(Map<String, dynamic> json) =>
      PersonalTransitLine(
        id: json['id']?.toString() ?? '',
        cityId: json['cityId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        mode: json['mode']?.toString().isNotEmpty == true
            ? json['mode'].toString()
            : 'bus',
        colorValue: (json['colorValue'] as num?)?.toInt(),
        stops: [
          for (final raw in json['stops'] as List? ?? const [])
            if (raw is Map)
              PersonalTransitStop.fromJson(Map<String, dynamic>.from(raw)),
        ],
        updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
      );

  final String id;
  final String cityId;
  final String name;
  final String mode;
  final int? colorValue;
  final List<PersonalTransitStop> stops;
  final DateTime? updatedAt;

  String get from => stops.isEmpty ? '' : stops.first.name;
  String get to => stops.isEmpty ? '' : stops.last.name;
  List<LatLng> get line => [for (final stop in stops) stop.point];

  PersonalTransitLine copyWith({
    String? name,
    String? mode,
    int? colorValue,
    List<PersonalTransitStop>? stops,
    DateTime? updatedAt,
  }) => PersonalTransitLine(
    id: id,
    cityId: cityId,
    name: name ?? this.name,
    mode: mode ?? this.mode,
    colorValue: colorValue ?? this.colorValue,
    stops: stops ?? this.stops,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'cityId': cityId,
    'name': name,
    'mode': mode,
    if (colorValue != null) 'colorValue': colorValue,
    'stops': [for (final stop in stops) stop.toJson()],
    if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
  };
}

/// Parses the stop editor text: one stop per line as
/// `Name, latitude, longitude`. Blank lines are skipped; a line that
/// does not parse throws [FormatException] naming the line so the UI
/// can show it instead of silently dropping a stop.
List<PersonalTransitStop> parsePersonalStopsText(String text) {
  final stops = <PersonalTransitStop>[];
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty) continue;
    final parts = line.split(',').map((part) => part.trim()).toList();
    if (parts.length < 3) {
      throw FormatException('Line ${i + 1}: use "Name, latitude, longitude"');
    }
    final lng = double.tryParse(parts.removeLast());
    final lat = double.tryParse(parts.removeLast());
    final name = parts.join(', ').trim();
    if (name.isEmpty || lat == null || lng == null) {
      throw FormatException('Line ${i + 1}: use "Name, latitude, longitude"');
    }
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      throw FormatException('Line ${i + 1}: latitude/longitude out of range');
    }
    stops.add(
      PersonalTransitStop(name: name, latitude: lat, longitude: lng),
    );
  }
  return stops;
}

String personalStopsToText(List<PersonalTransitStop> stops) => [
  for (final stop in stops) '${stop.name}, ${stop.latitude}, ${stop.longitude}',
].join('\n');

/// A location saved into the local database.
///
/// When another user shares a location and this user saves it, a *copy*
/// is stored ([copyOfShared]): it gets a new local id, keeps the origin
/// in [source]/[sourceId] for reference, and can be edited freely —
/// editing the copy never touches the original or the other user.
class SavedLocalLocation {
  const SavedLocalLocation({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.note = '',
    this.source = 'own',
    this.sourceId = '',
    this.updatedAt,
  });

  factory SavedLocalLocation.fromJson(Map<String, dynamic> json) =>
      SavedLocalLocation(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
        note: json['note']?.toString() ?? '',
        source: json['source']?.toString().isNotEmpty == true
            ? json['source'].toString()
            : 'own',
        sourceId: json['sourceId']?.toString() ?? '',
        updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
      );

  /// Copy of a shared location with a fresh local id.
  factory SavedLocalLocation.copyOfShared({
    required String name,
    required double latitude,
    required double longitude,
    String note = '',
    String sharedId = '',
    String? newId,
  }) => SavedLocalLocation(
    id: newId ?? 'local-location-${DateTime.now().microsecondsSinceEpoch}',
    name: name,
    latitude: latitude,
    longitude: longitude,
    note: note,
    source: 'shared-copy',
    sourceId: sharedId,
    updatedAt: DateTime.now(),
  );

  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final String note;

  /// 'own' for locations the user marked, 'shared-copy' for saved copies
  /// of locations other users shared.
  final String source;
  final String sourceId;
  final DateTime? updatedAt;

  LatLng get point => LatLng(latitude, longitude);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
    'note': note,
    'source': source,
    'sourceId': sourceId,
    if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
  };
}
