import 'package:bagan_pilgrimage/models/transit.dart';
import 'package:bagan_pilgrimage/models/ybs.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/local_db.dart';

/// Offline cache for admin transit lines (Yangon YBS + other cities).
///
/// Flow: version-check the server; if the cached version/etag still
/// matches, serve the local DB copy without re-downloading. Otherwise
/// download summaries + details and replace the cache. Any failure
/// (offline) falls back to the cache; a 401 always propagates so an
/// expired session is not served cached login-only data. Personal
/// lines are separate (LocalDb.personalTransitLines) and never mix
/// into this admin dataset.
class TransitCache {
  TransitCache._();

  static String _key(String cityId) => 'transit:$cityId';

  static String _versionOf(Map<String, dynamic> version) =>
      version['version']?.toString() ?? '';

  static String _etagOf(Map<String, dynamic> version) =>
      version['etag']?.toString() ?? '';

  static bool _matches(
    Map<String, dynamic> remote,
    ({Object? payload, String version, String etag}) cached,
  ) {
    final version = _versionOf(remote);
    final etag = _etagOf(remote);
    if (version.isNotEmpty && version == cached.version) return true;
    if (etag.isNotEmpty && etag == cached.etag) return true;
    return false;
  }

  // --- City index (which cities have admin transit lines) ---

  static const _cityIndexKey = 'transit:cities-index';

  /// Last successfully fetched city index from the local DB, for an
  /// instant (and offline) first paint. Empty when never fetched.
  /// Per-account like every LocalDb cache, so a guest never sees a
  /// previous account's index.
  static Future<List<TransitCityIndexEntry>> cachedCityIndex() async {
    final cached = await LocalDb.instance.cacheGet(_cityIndexKey);
    return parseTransitCityIndex(cached?.payload);
  }

  /// Refreshes the city index from `GET /transit/cities` and caches
  /// it for offline use. Returns the fresh index on success (possibly
  /// empty), an empty index for a guest or a 401 (login-only data is
  /// not served from cache; the seeded cards still show), and null
  /// on any other failure (offline / old backend) so the caller
  /// keeps whatever cached index it already has.
  static Future<List<TransitCityIndexEntry>?> refreshCityIndex() async {
    if (!ApiClient.instance.isLoggedIn) return const [];
    try {
      final cities = await ApiClient.instance.transitCities();
      await LocalDb.instance.cachePut(_cityIndexKey, {
        'cities': [for (final city in cities) city.toJson()],
      });
      return cities;
    } on ApiException catch (error) {
      return error.statusCode == 401 ? const [] : null;
    } catch (_) {
      return null;
    }
  }

  // --- Yangon YBS ---

  static Future<({List<YbsRouteSummary> summaries, List<YbsRouteDetail> details})>
  loadYbs() async {
    final cached = await LocalDb.instance.cacheGet(_key('yangon'));
    Map<String, dynamic>? remoteVersion;
    if (cached != null) {
      try {
        remoteVersion = await ApiClient.instance.ybsVersion();
        if (_matches(remoteVersion, cached)) return _decodeYbs(cached.payload);
      } on ApiException catch (error) {
        if (error.statusCode == 401) rethrow;
      } catch (_) {}
    }
    try {
      final summaries = await ApiClient.instance.ybsRoutes();
      final details = <YbsRouteDetail>[];
      const batch = 8;
      for (var i = 0; i < summaries.length; i += batch) {
        final slice = summaries.skip(i).take(batch);
        final loaded = await Future.wait([
          for (final summary in slice)
            ApiClient.instance
                .ybsRoute(summary.id)
                .then<YbsRouteDetail?>((value) => value)
                .catchError((_) => null),
        ]);
        details.addAll(loaded.whereType<YbsRouteDetail>());
      }
      remoteVersion ??= await _tryVersion(ApiClient.instance.ybsVersion);
      await LocalDb.instance.cachePut(
        _key('yangon'),
        {
          'summaries': [for (final s in summaries) s.toJson()],
          'details': [for (final d in details) d.toJson()],
        },
        version: remoteVersion == null ? '' : _versionOf(remoteVersion),
        etag: remoteVersion == null ? '' : _etagOf(remoteVersion),
      );
      return (summaries: summaries, details: details);
    } on ApiException catch (error) {
      if (error.statusCode == 401) rethrow;
      if (cached != null) return _decodeYbs(cached.payload);
      rethrow;
    } catch (_) {
      if (cached != null) return _decodeYbs(cached.payload);
      rethrow;
    }
  }

  static ({List<YbsRouteSummary> summaries, List<YbsRouteDetail> details})
  _decodeYbs(Object? payload) {
    final map = payload is Map
        ? Map<String, dynamic>.from(payload)
        : const <String, dynamic>{};
    return (
      summaries: [
        for (final raw in map['summaries'] as List? ?? const [])
          if (raw is Map)
            YbsRouteSummary.fromJson(Map<String, dynamic>.from(raw)),
      ],
      details: [
        for (final raw in map['details'] as List? ?? const [])
          if (raw is Map)
            YbsRouteDetail.fromJson(Map<String, dynamic>.from(raw)),
      ],
    );
  }

  /// Cached YBS summaries filtered locally (offline route list/search).
  static Future<List<YbsRouteSummary>?> cachedYbsSummaries(
    String query,
  ) async {
    final cached = await LocalDb.instance.cacheGet(_key('yangon'));
    if (cached == null) return null;
    final all = _decodeYbs(cached.payload).summaries;
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return [
      for (final route in all)
        if ('${route.id}'.contains(q) ||
            route.from.toLowerCase().contains(q) ||
            route.to.toLowerCase().contains(q))
          route,
    ];
  }

  static Future<YbsRouteDetail?> cachedYbsDetail(int id) async {
    final cached = await LocalDb.instance.cacheGet(_key('yangon'));
    if (cached == null) return null;
    for (final detail in _decodeYbs(cached.payload).details) {
      if (detail.id == id) return detail;
    }
    return null;
  }

  // --- Other cities (Bangkok, Prague, …) ---

  static Future<
    ({List<TransitRouteSummary> summaries, List<TransitRouteDetail> details})
  >
  loadTransit(String cityId) async {
    final cached = await LocalDb.instance.cacheGet(_key(cityId));
    Map<String, dynamic>? remoteVersion;
    if (cached != null) {
      try {
        remoteVersion = await ApiClient.instance.transitVersion(cityId);
        if (_matches(remoteVersion, cached)) {
          return _decodeTransit(cached.payload);
        }
      } on ApiException catch (error) {
        if (error.statusCode == 401) rethrow;
      } catch (_) {}
    }
    try {
      final summaries = await ApiClient.instance.transitRoutes(cityId);
      final details = <TransitRouteDetail>[];
      const batch = 5;
      for (var i = 0; i < summaries.length; i += batch) {
        final slice = summaries.skip(i).take(batch);
        final loaded = await Future.wait([
          for (final summary in slice)
            ApiClient.instance
                .transitRoute(cityId, summary.id)
                .then<TransitRouteDetail?>((value) => value)
                .catchError((_) => null),
        ]);
        details.addAll(loaded.whereType<TransitRouteDetail>());
      }
      remoteVersion ??= await _tryVersion(
        () => ApiClient.instance.transitVersion(cityId),
      );
      await LocalDb.instance.cachePut(
        _key(cityId),
        {
          'summaries': [for (final s in summaries) s.toJson()],
          'details': [for (final d in details) d.toJson()],
        },
        version: remoteVersion == null ? '' : _versionOf(remoteVersion),
        etag: remoteVersion == null ? '' : _etagOf(remoteVersion),
      );
      return (summaries: summaries, details: details);
    } on ApiException catch (error) {
      if (error.statusCode == 401) rethrow;
      if (cached != null) return _decodeTransit(cached.payload);
      rethrow;
    } catch (_) {
      if (cached != null) return _decodeTransit(cached.payload);
      rethrow;
    }
  }

  static ({List<TransitRouteSummary> summaries, List<TransitRouteDetail> details})
  _decodeTransit(Object? payload) {
    final map = payload is Map
        ? Map<String, dynamic>.from(payload)
        : const <String, dynamic>{};
    return (
      summaries: [
        for (final raw in map['summaries'] as List? ?? const [])
          if (raw is Map)
            TransitRouteSummary.fromJson(Map<String, dynamic>.from(raw)),
      ],
      details: [
        for (final raw in map['details'] as List? ?? const [])
          if (raw is Map)
            TransitRouteDetail.fromJson(Map<String, dynamic>.from(raw)),
      ],
    );
  }

  static Future<List<TransitRouteSummary>?> cachedTransitSummaries(
    String cityId,
    String query,
  ) async {
    final cached = await LocalDb.instance.cacheGet(_key(cityId));
    if (cached == null) return null;
    final all = _decodeTransit(cached.payload).summaries;
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return [
      for (final route in all)
        if (route.shortName.toLowerCase().contains(q) ||
            route.nameMy.toLowerCase().contains(q) ||
            route.nameEn.toLowerCase().contains(q) ||
            route.from.toLowerCase().contains(q) ||
            route.to.toLowerCase().contains(q))
          route,
    ];
  }

  static Future<TransitRouteDetail?> cachedTransitDetail(
    String cityId,
    String id,
  ) async {
    final cached = await LocalDb.instance.cacheGet(_key(cityId));
    if (cached == null) return null;
    for (final detail in _decodeTransit(cached.payload).details) {
      if (detail.id == id) return detail;
    }
    return null;
  }

  static Future<Map<String, dynamic>?> _tryVersion(
    Future<Map<String, dynamic>> Function() fetch,
  ) async {
    try {
      return await fetch();
    } catch (_) {
      return null;
    }
  }
}
