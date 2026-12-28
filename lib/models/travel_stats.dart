import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';

/// Totals for one transport type: distance, finished trips and
/// distinct places reached (see [TravelStats.byTransport]).
class TransportStats {
  const TransportStats({
    required this.mode,
    this.totalKm = 0,
    this.tripCount = 0,
    this.placesReached = 0,
  });

  final TransportMode mode;
  final double totalKm;
  final int tripCount;
  final int placesReached;
}

/// Lifetime travel totals shown on the profile / trips screens.
///
/// Server contract (backend, in flight): `GET /me/stats` returning
/// `{totalKm, citiesVisited, countriesVisited, tripCount, ...}`.
/// Parsing is deliberately flexible — field aliases, metre/kilometre
/// variants and one level of wrapping (`stats`/`data`/`me`) are all
/// accepted — and every field may be absent, in which case the local
/// fallback computed from on-device trip logs fills the gap. An old
/// backend without the endpoint therefore still shows real numbers.
class TravelStats {
  const TravelStats({
    this.totalKm = 0,
    this.citiesVisited = 0,
    this.countriesVisited = 0,
    this.tripCount = 0,
    this.fromServer = false,
    this.byTransport = const [],
  });

  final double totalKm;
  final int citiesVisited;
  final int countriesVisited;
  final int tripCount;

  /// True when at least one value came from the server response.
  final bool fromServer;

  /// Per-transport breakdown (completed trips only), most distance
  /// first. Locally, places reached are the distinct end place names
  /// (start place when a trip has no end name); from the server they
  /// are the distinct catalog cities a trip of that mode touched.
  final List<TransportStats> byTransport;

  bool get isEmpty =>
      totalKm <= 0 && citiesVisited <= 0 && countriesVisited <= 0 && tripCount <= 0;

  /// Parses a `/me/stats` body. Returns null when nothing usable is in
  /// it (endpoint absent shape, empty object), so callers can fall
  /// back to [TravelStats.fromLocal] wholesale.
  static TravelStats? fromServerJson(Map<String, dynamic> json) {
    var map = json;
    for (final key in const ['stats', 'data', 'me']) {
      final nested = map[key];
      if (nested is Map) {
        map = Map<String, dynamic>.from(nested);
        break;
      }
    }
    double? km;
    for (final key in const [
      'totalKm',
      'totalDistanceKm',
      'distanceKm',
      'km',
      'totalKilometers',
      'totalKilometres',
    ]) {
      final value = _num(map[key]);
      if (value != null) {
        km = value;
        break;
      }
    }
    if (km == null) {
      for (final key in const [
        'totalDistanceM',
        'distanceM',
        'totalMeters',
        'totalMetres',
        'distanceMeters',
      ]) {
        final value = _num(map[key]);
        if (value != null) {
          km = value / 1000;
          break;
        }
      }
    }
    final cities = _count(map, const [
      'citiesVisited',
      'cityCount',
      'cities',
      'visitedCities',
    ]);
    final countries = _count(map, const [
      'countriesVisited',
      'countryCount',
      'countries',
      'visitedCountries',
    ]);
    final trips = _count(map, const [
      'tripCount',
      'trips',
      'totalTrips',
      'completedTrips',
    ]);
    final byTransport = _byTransportFromJson(map);
    if (km == null &&
        cities == null &&
        countries == null &&
        trips == null &&
        byTransport.isEmpty) {
      return null;
    }
    return TravelStats(
      totalKm: (km ?? 0) < 0 ? 0 : (km ?? 0),
      citiesVisited: cities ?? 0,
      countriesVisited: countries ?? 0,
      tripCount: trips ?? 0,
      fromServer: true,
      byTransport: byTransport,
    );
  }

  /// Local fallback from on-device data: completed (not open, not
  /// cancelled) trips across every city store. A city counts as
  /// visited when it has a completed trip or a visited-place mark;
  /// countries come from [countryOf] applied to those cities.
  factory TravelStats.fromLocal({
    required Map<String, List<TripLog>> logsByCity,
    required String Function(String cityId) countryOf,
    Set<String> visitedCityIds = const {},
  }) {
    var meters = 0.0;
    var trips = 0;
    final cities = <String>{...visitedCityIds};
    final modeMeters = <TransportMode, double>{};
    final modeTrips = <TransportMode, int>{};
    final modePlaces = <TransportMode, Set<String>>{};
    for (final entry in logsByCity.entries) {
      for (final log in entry.value) {
        if (log.isOpen || log.isCancelled) continue;
        trips++;
        modeTrips[log.mode] = (modeTrips[log.mode] ?? 0) + 1;
        if (log.distanceMeters.isFinite && log.distanceMeters > 0) {
          meters += log.distanceMeters;
          modeMeters[log.mode] =
              (modeMeters[log.mode] ?? 0) + log.distanceMeters;
        }
        final place = log.endPlaceName.trim().isNotEmpty
            ? log.endPlaceName.trim()
            : log.startPlaceName.trim();
        if (place.isNotEmpty) {
          (modePlaces[log.mode] ??= <String>{}).add(place.toLowerCase());
        }
        if (entry.key.isNotEmpty) cities.add(entry.key);
      }
    }
    final byTransport = [
      for (final mode in modeTrips.keys)
        TransportStats(
          mode: mode,
          totalKm: (modeMeters[mode] ?? 0) / 1000,
          tripCount: modeTrips[mode] ?? 0,
          placesReached: modePlaces[mode]?.length ?? 0,
        ),
    ]..sort((a, b) => b.totalKm.compareTo(a.totalKm));
    final countries = <String>{
      for (final cityId in cities)
        if (countryOf(cityId).isNotEmpty) countryOf(cityId),
    };
    return TravelStats(
      totalKm: meters / 1000,
      citiesVisited: cities.length,
      countriesVisited: countries.length,
      tripCount: trips,
      byTransport: byTransport,
    );
  }

  /// Server values win; any zero/absent server field is filled from
  /// the local fallback so a partial backend response never makes
  /// the card look emptier than the device knows it is.
  TravelStats mergedWithLocal(TravelStats local) => TravelStats(
    totalKm: totalKm > 0 ? totalKm : local.totalKm,
    citiesVisited: citiesVisited > 0 ? citiesVisited : local.citiesVisited,
    countriesVisited: countriesVisited > 0
        ? countriesVisited
        : local.countriesVisited,
    tripCount: tripCount > 0 ? tripCount : local.tripCount,
    fromServer: fromServer,
    byTransport: byTransport.isNotEmpty ? byTransport : local.byTransport,
  );

  /// Parses a `byMode` / `byTransport` list of
  /// `{mode, totalKm|distanceKm|distanceM, tripCount, placesReached}`.
  /// Unknown modes and empty rows are dropped.
  static List<TransportStats> _byTransportFromJson(Map<String, dynamic> map) {
    Object? raw;
    for (final key in const ['byMode', 'byTransport', 'transportBreakdown']) {
      if (map[key] is List) {
        raw = map[key];
        break;
      }
    }
    if (raw is! List) return const [];
    final rows = <TransportStats>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final row = Map<String, dynamic>.from(item);
      final modeRaw = row['mode']?.toString() ?? row['transport']?.toString();
      if (modeRaw == null || modeRaw.isEmpty) continue;
      const known = {
        'WALK', 'HIKE', 'RUN', 'BIKE', 'MOTORCYCLE', 'CAR',
        'BUS', 'TRAIN', 'BOAT', 'PLANE',
      };
      if (!known.contains(modeRaw.toUpperCase())) continue;
      var km = _num(row['totalKm']) ?? _num(row['distanceKm']) ?? _num(row['km']);
      if (km == null) {
        final m =
            _num(row['totalDistanceM']) ??
            _num(row['distanceM']) ??
            _num(row['totalMeters']);
        if (m != null) km = m / 1000;
      }
      final trips = _count(row, const ['tripCount', 'trips', 'count']) ?? 0;
      final places =
          _count(row, const [
            'placesReached',
            'placeCount',
            'places',
            'citiesReached',
            'cityCount',
          ]) ??
          0;
      if ((km ?? 0) <= 0 && trips <= 0 && places <= 0) continue;
      rows.add(
        TransportStats(
          mode: TransportMode.fromApiValue(modeRaw),
          totalKm: (km ?? 0) < 0 ? 0 : (km ?? 0),
          tripCount: trips,
          placesReached: places,
        ),
      );
    }
    rows.sort((a, b) => b.totalKm.compareTo(a.totalKm));
    return rows;
  }

  static double? _num(Object? raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim());
    return null;
  }

  /// A count field may be a number, a numeric string, or a list of
  /// ids/names (its length is the count).
  static int? _count(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final raw = map[key];
      if (raw is List) return raw.length;
      final value = _num(raw);
      if (value != null) return value < 0 ? 0 : value.round();
    }
    return null;
  }
}
