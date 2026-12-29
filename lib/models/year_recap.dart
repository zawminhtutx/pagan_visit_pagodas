import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';

/// One place the year's trips touched, shown as a labelled pin in
/// the Yearly Recap Trip animation.
class RecapPlace {
  const RecapPlace({
    required this.name,
    required this.countryId,
    required this.point,
  });

  final String name;

  /// Catalog country id (`myanmar`, `thailand`, ...), '' when the
  /// trip's city is unknown to the catalog.
  final String countryId;
  final LatLng point;

  String get countryName => YearRecap.countryName(countryId);
  String get flag => YearRecap.countryFlag(countryId);

  /// `🇲🇲 Yangon, Myanmar` style label (flag/name dropped when the
  /// country is unknown).
  String get label {
    final parts = [
      if (flag.isNotEmpty) flag,
      name,
      if (countryName.isNotEmpty) ', $countryName',
    ];
    return parts.join(' ').replaceAll(' ,', ',');
  }
}

/// One animated route leg between two recap places.
class RecapLeg {
  const RecapLeg({
    required this.from,
    required this.to,
    required this.mode,
    required this.km,
    required this.cumulativeKm,
    required this.when,
  });

  final RecapPlace from;
  final RecapPlace to;
  final TransportMode mode;

  /// Distance credited to this leg: the trip's recorded distance
  /// when it has one, else the straight-line distance.
  final double km;

  /// Running total up to and including this leg (the `+km` counter).
  final double cumulativeKm;
  final DateTime when;

  bool get isFlight => mode == TransportMode.plane;

  /// Point [t] (0..1) along the leg. Flights arc away from the
  /// straight line like the example recap; ground legs stay on it.
  LatLng pointAt(double t) {
    final clamped = t.clamp(0.0, 1.0);
    final lat =
        from.point.latitude +
        (to.point.latitude - from.point.latitude) * clamped;
    final lng =
        from.point.longitude +
        (to.point.longitude - from.point.longitude) * clamped;
    if (!isFlight) return LatLng(lat, lng);
    // Perpendicular bow, tallest mid-leg, scaled by leg length.
    final dLat = to.point.latitude - from.point.latitude;
    final dLng = to.point.longitude - from.point.longitude;
    final length = math.sqrt(dLat * dLat + dLng * dLng);
    if (length == 0) return LatLng(lat, lng);
    final bow = math.sin(clamped * math.pi) * length * 0.18;
    return LatLng(lat + (-dLng / length) * bow, lng + (dLat / length) * bow);
  }

  /// Sampled polyline of the whole leg (for the drawn route).
  List<LatLng> get path => [for (var i = 0; i <= 24; i++) pointAt(i / 24)];

  /// Polyline up to progress [t] of this leg.
  List<LatLng> pathUpTo(double t) {
    final steps = (t.clamp(0.0, 1.0) * 24).ceil();
    return [
      for (var i = 0; i <= steps; i++)
        pointAt(math.min(i / 24, t.clamp(0.0, 1.0))),
    ];
  }
}

enum RecapSceneKind { cover, leg, stats }

/// Which scene of the recap film is on screen at a moment, and how
/// far through it playback is.
class RecapScene {
  const RecapScene(this.kind, this.legIndex, this.t);

  final RecapSceneKind kind;

  /// Leg index for [RecapSceneKind.leg], else -1.
  final int legIndex;

  /// 0..1 through this scene.
  final double t;
}

/// A user's trips in one calendar year, distilled for the animated
/// "My <year> Recap Trip" film: cover card, one map leg per trip
/// (vehicle icon by transport, `+km` counter, city/country labels),
/// then a final stats card (places / trips / countries / total km).
class YearRecap {
  const YearRecap({
    required this.year,
    required this.places,
    required this.legs,
    required this.tripCount,
    required this.totalKm,
    required this.coverPhotoUrl,
  });

  final int year;
  final List<RecapPlace> places;
  final List<RecapLeg> legs;
  final int tripCount;
  final double totalKm;

  /// The user's own cover photo (profile cover, else avatar, else
  /// the year's first trip photo) for the opening title card.
  final String coverPhotoUrl;

  int get placeCount => places.length;

  int get countryCount => {
    for (final place in places)
      if (place.countryId.isNotEmpty) place.countryId,
  }.length;

  bool get isEmpty => legs.isEmpty;

  String get title => 'My $year Recap Trip';

  /// Film length: cover, one beat per leg, stats. Legs get shorter
  /// beats as there are more of them so a busy year stays watchable.
  Duration get duration {
    final legMs = legs.length <= 6
        ? 2400
        : legs.length <= 12
        ? 1700
        : 1200;
    return Duration(milliseconds: 2600 + legs.length * legMs + 3400);
  }

  RecapScene sceneAt(Duration elapsed) {
    final total = duration.inMilliseconds;
    final ms = elapsed.inMilliseconds.clamp(0, total);
    const coverMs = 2600;
    const statsMs = 3400;
    if (ms < coverMs) return RecapScene(RecapSceneKind.cover, -1, ms / coverMs);
    final legsMs = total - coverMs - statsMs;
    if (ms >= coverMs + legsMs || legs.isEmpty) {
      final t = legs.isEmpty ? 1.0 : (ms - coverMs - legsMs) / statsMs;
      return RecapScene(RecapSceneKind.stats, -1, t.clamp(0.0, 1.0));
    }
    final perLeg = legsMs / legs.length;
    final index = ((ms - coverMs) / perLeg).floor().clamp(0, legs.length - 1);
    final t = ((ms - coverMs) - index * perLeg) / perLeg;
    return RecapScene(RecapSceneKind.leg, index, t.clamp(0.0, 1.0));
  }

  /// Years that have at least one finished trip, newest first.
  static List<int> yearsIn(Map<String, List<TripLog>> logsByCity) {
    final years = <int>{};
    for (final logs in logsByCity.values) {
      for (final log in logs) {
        if (log.isOpen || log.isCancelled) continue;
        years.add(log.startedAt.year);
      }
    }
    return years.toList()..sort((a, b) => b.compareTo(a));
  }

  /// Build the recap for [year] from on-device trip logs grouped by
  /// city bucket (the same shape [TravelStats.fromLocal] takes).
  /// Only finished trips in that year count; places come from each
  /// trip's start/end (falling back to its track ends, then the
  /// bucket city's centre), in chronological order.
  factory YearRecap.fromLogs({
    required int year,
    required Map<String, List<TripLog>> logsByCity,
    String coverPhotoUrl = '',
    String avatarUrl = '',
    TripCity? Function(String cityId)? cityOf,
  }) {
    final resolve = cityOf ?? cityById;
    final trips = <({String cityId, TripLog log})>[
      for (final entry in logsByCity.entries)
        for (final log in entry.value)
          if (!log.isOpen &&
              !log.isCancelled &&
              log.startedAt.year == year)
            (cityId: entry.key, log: log),
    ]..sort((a, b) => a.log.startedAt.compareTo(b.log.startedAt));

    final places = <RecapPlace>[];
    final legs = <RecapLeg>[];
    var totalKm = 0.0;
    var tripPhoto = '';

    RecapPlace placeFor(
      String cityId,
      String name,
      LatLng? point,
      TripCity? bucket,
    ) {
      final known = name.trim().isEmpty ? null : cityByName(name);
      final city = known ?? bucket;
      final resolvedName = name.trim().isNotEmpty
          ? name.trim()
          : (city?.engName.isNotEmpty == true
                ? city!.engName
                : city?.mmName ?? 'Trip');
      final resolvedPoint =
          point ??
          (city != null && (city.latitude != 0 || city.longitude != 0)
              ? city.point
              : const LatLng(19.75, 96.10));
      final place = RecapPlace(
        name: resolvedName,
        countryId: city?.countryId ?? '',
        point: resolvedPoint,
      );
      final existing = places.indexWhere(
        (p) =>
            p.name.toLowerCase() == place.name.toLowerCase() &&
            (p.point.latitude - place.point.latitude).abs() < 0.05 &&
            (p.point.longitude - place.point.longitude).abs() < 0.05,
      );
      if (existing >= 0) return places[existing];
      places.add(place);
      return place;
    }

    for (final trip in trips) {
      final log = trip.log;
      final bucket = resolve(trip.cityId);
      final trackStart = log.track.isEmpty
          ? null
          : LatLng(log.track.first.latitude, log.track.first.longitude);
      final trackEnd = log.track.isEmpty
          ? null
          : LatLng(log.track.last.latitude, log.track.last.longitude);
      final from = placeFor(
        trip.cityId,
        log.startPlaceName,
        log.startPoint ?? trackStart,
        bucket,
      );
      final to = placeFor(
        trip.cityId,
        log.endPlaceName,
        log.endPoint ?? trackEnd ?? log.lastPoint,
        bucket,
      );
      if (tripPhoto.isEmpty) {
        for (final media in log.timeline) {
          if (!media.isVideo && media.remoteUrl.isNotEmpty) {
            tripPhoto = media.remoteUrl;
            break;
          }
        }
      }
      final straightKm = haversineKm(from.point, to.point);
      final km = log.distanceKm > 0 ? log.distanceKm : straightKm;
      totalKm += km;
      // A trip that starts and ends in the same place still counts
      // in the totals, but draws no leg.
      if (straightKm < 0.5 && from.name == to.name) continue;
      legs.add(
        RecapLeg(
          from: from,
          to: to,
          mode: log.mode,
          km: km,
          cumulativeKm: totalKm,
          when: log.startedAt,
        ),
      );
    }

    return YearRecap(
      year: year,
      places: places,
      legs: legs,
      tripCount: trips.length,
      totalKm: totalKm,
      coverPhotoUrl: coverPhotoUrl.trim().isNotEmpty
          ? coverPhotoUrl.trim()
          : avatarUrl.trim().isNotEmpty
          ? avatarUrl.trim()
          : tripPhoto,
    );
  }

  static double haversineKm(LatLng a, LatLng b) {
    const earthKm = 6371.0;
    final dLat = _rad(b.latitude - a.latitude);
    final dLng = _rad(b.longitude - a.longitude);
    final h =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(a.latitude)) *
            math.cos(_rad(b.latitude)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * earthKm * math.asin(math.min(1, math.sqrt(h)));
  }

  static double _rad(double degrees) => degrees * math.pi / 180;

  static const _countries = <String, (String, String)>{
    'myanmar': ('Myanmar', '🇲🇲'),
    'mm': ('Myanmar', '🇲🇲'),
    'thailand': ('Thailand', '🇹🇭'),
    'th': ('Thailand', '🇹🇭'),
    'czechia': ('Czechia', '🇨🇿'),
    'czech-republic': ('Czechia', '🇨🇿'),
    'cz': ('Czechia', '🇨🇿'),
    'singapore': ('Singapore', '🇸🇬'),
    'malaysia': ('Malaysia', '🇲🇾'),
    'vietnam': ('Vietnam', '🇻🇳'),
    'laos': ('Laos', '🇱🇦'),
    'cambodia': ('Cambodia', '🇰🇭'),
    'india': ('India', '🇮🇳'),
    'china': ('China', '🇨🇳'),
    'japan': ('Japan', '🇯🇵'),
    'south-korea': ('South Korea', '🇰🇷'),
    'indonesia': ('Indonesia', '🇮🇩'),
    'philippines': ('Philippines', '🇵🇭'),
  };

  static String countryName(String countryId) {
    final known = _countries[countryId.trim().toLowerCase()];
    if (known != null) return known.$1;
    final id = countryId.trim();
    if (id.isEmpty) return '';
    return id
        .split(RegExp(r'[-_]'))
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  static String countryFlag(String countryId) =>
      _countries[countryId.trim().toLowerCase()]?.$2 ?? '';
}
