import 'package:bagan_pilgrimage/models/trip_log.dart';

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
  });

  final double totalKm;
  final int citiesVisited;
  final int countriesVisited;
  final int tripCount;

  /// True when at least one value came from the server response.
  final bool fromServer;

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
    if (km == null && cities == null && countries == null && trips == null) {
      return null;
    }
    return TravelStats(
      totalKm: (km ?? 0) < 0 ? 0 : (km ?? 0),
      citiesVisited: cities ?? 0,
      countriesVisited: countries ?? 0,
      tripCount: trips ?? 0,
      fromServer: true,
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
    for (final entry in logsByCity.entries) {
      for (final log in entry.value) {
        if (log.isOpen || log.isCancelled) continue;
        trips++;
        if (log.distanceMeters.isFinite && log.distanceMeters > 0) {
          meters += log.distanceMeters;
        }
        if (entry.key.isNotEmpty) cities.add(entry.key);
      }
    }
    final countries = <String>{
      for (final cityId in cities)
        if (countryOf(cityId).isNotEmpty) countryOf(cityId),
    };
    return TravelStats(
      totalKm: meters / 1000,
      citiesVisited: cities.length,
      countriesVisited: countries.length,
      tripCount: trips,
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
  );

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
