import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/bundled_pilgrimage.dart';
import 'package:bagan_pilgrimage/services/local_db.dart';

/// One loaded recommended dataset (cities + places).
class RecommendedPlacesData {
  const RecommendedPlacesData({
    required this.cities,
    required this.places,
    this.version = '',
    this.etag = '',
    this.fetchedAt,
    this.stale = false,
  });

  final List<RecommendedCity> cities;
  final List<RecommendedPlace> places;
  final String version;
  final String etag;
  final DateTime? fetchedAt;

  /// True when this came from the local cache because the server could
  /// not be reached (offline fallback), as opposed to a cache hit that
  /// the version check just confirmed is current.
  final bool stale;

  Map<String, RecommendedCity> get citiesById => {
    for (final city in cities) city.id: city,
  };

  RecommendedPlacesData asStale() => RecommendedPlacesData(
    cities: cities,
    places: places,
    version: version,
    etag: etag,
    fetchedAt: fetchedAt,
    stale: true,
  );

  /// This dataset with the bundled India/Nepal pilgrimage cities and
  /// places merged in wherever the server/cache does not carry them
  /// yet (server rows win). Applied on every loader return path, so
  /// the pilgrimage cities show even before the backend update, and
  /// Map pins / Explore / custom-trip picker all see them.
  RecommendedPlacesData withBundledPilgrimage() => RecommendedPlacesData(
    cities: mergeBundledPilgrimageCities(cities),
    places: mergeBundledPilgrimagePlaces(places),
    version: version,
    etag: etag,
    fetchedAt: fetchedAt,
    stale: stale,
  );
}

/// Local cache of the last successful recommended dataset, next to the
/// existing `city_catalogs.json` in the app documents directory
/// (see CatalogStore). Written atomically (temp file + rename) so a
/// killed write can never corrupt the offline copy.
class RecommendedPlacesStore {
  RecommendedPlacesStore._();

  static const _fileName = 'recommended_places.json';

  static Future<File> _file([Directory? directory]) async {
    final dir = directory ?? await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  /// Cached dataset, or null when there is none / it is unreadable.
  /// [directory] is injectable for tests.
  static Future<RecommendedPlacesData?> load([Directory? directory]) async {
    // Per-account local DB copy first (offline plan); the legacy file
    // below remains as fallback for installs from before the local DB.
    if (directory == null) {
      final cached = await LocalDb.instance.cacheGet('recommended-places');
      final payload = cached?.payload;
      if (payload is Map) {
        final envelope = Map<String, dynamic>.from(payload);
        final cities = RecommendedCity.listFrom(envelope['cities']);
        final places = dedupeRecommendedPlaces(
          RecommendedPlace.listFrom(envelope['places']),
        );
        if (cities.isNotEmpty || places.isNotEmpty) {
          return RecommendedPlacesData(
            cities: cities,
            places: places,
            version: cached!.version,
            etag: cached.etag,
            fetchedAt: DateTime.tryParse(
              envelope['fetchedAt']?.toString() ?? '',
            ),
          );
        }
      }
    }
    try {
      final file = await _file(directory);
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final envelope = Map<String, dynamic>.from(decoded);
      final cities = RecommendedCity.listFrom(envelope['cities']);
      final places = dedupeRecommendedPlaces(
        RecommendedPlace.listFrom(envelope['places']),
      );
      if (cities.isEmpty && places.isEmpty) return null;
      return RecommendedPlacesData(
        cities: cities,
        places: places,
        version: envelope['version']?.toString() ?? '',
        etag: envelope['etag']?.toString() ?? '',
        fetchedAt: DateTime.tryParse(envelope['fetchedAt']?.toString() ?? ''),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(
    RecommendedPlacesData data, [
    Directory? directory,
  ]) async {
    final file = await _file(directory);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      jsonEncode({
        'version': data.version,
        'etag': data.etag,
        'fetchedAt': (data.fetchedAt ?? DateTime.now()).toIso8601String(),
        'cities': [for (final city in data.cities) city.toJson()],
        'places': [for (final place in data.places) place.toJson()],
      }),
      flush: true,
    );
    await temp.rename(file.path);
    if (directory == null) {
      await LocalDb.instance.cachePut(
        'recommended-places',
        {
          'fetchedAt': (data.fetchedAt ?? DateTime.now()).toIso8601String(),
          'cities': [for (final city in data.cities) city.toJson()],
          'places': [for (final place in data.places) place.toJson()],
        },
        version: data.version,
        etag: data.etag,
      );
    }
  }
}

/// Loads recommended cities + places for a logged-in user.
///
/// The full dataset is small (53 places), so it is fetched once and
/// filtered locally by city chip / search text; that also makes the
/// offline cache complete instead of only the last query. Flow:
/// 1. Version check — if the cached version/etag still matches, serve
///    the cache without re-downloading.
/// 2. Otherwise download cities + places, replace the cache atomically.
/// 3. Any failure (offline, old backend) falls back to the cache marked
///    [RecommendedPlacesData.stale]; with no cache the error propagates.
/// A 401 always propagates so the UI can show the login prompt instead
/// of serving cached data to an expired session. Callers must not call
/// this for guests at all (login required, guests see the prompt).
class RecommendedPlacesLoader {
  RecommendedPlacesLoader({
    Future<RecommendedVersion> Function()? fetchVersion,
    Future<List<RecommendedCity>> Function()? fetchCities,
    Future<List<RecommendedPlace>> Function()? fetchPlaces,
    Future<RecommendedPlacesData?> Function()? loadCache,
    Future<void> Function(RecommendedPlacesData data)? saveCache,
  }) : _fetchVersion =
           fetchVersion ?? ApiClient.instance.recommendedPlacesVersion,
       _fetchCities = fetchCities ?? ApiClient.instance.recommendedCities,
       _fetchPlaces =
           fetchPlaces ?? (() => ApiClient.instance.recommendedPlaces()),
       _loadCache = loadCache ?? (() => RecommendedPlacesStore.load()),
       _saveCache = saveCache ?? ((data) => RecommendedPlacesStore.save(data));

  final Future<RecommendedVersion> Function() _fetchVersion;
  final Future<List<RecommendedCity>> Function() _fetchCities;
  final Future<List<RecommendedPlace>> Function() _fetchPlaces;
  final Future<RecommendedPlacesData?> Function() _loadCache;
  final Future<void> Function(RecommendedPlacesData data) _saveCache;

  Future<RecommendedPlacesData> load({bool forceRefresh = false}) async {
    final cached = await _loadCache();
    RecommendedVersion? remoteVersion;
    if (!forceRefresh && cached != null) {
      try {
        remoteVersion = await _fetchVersion();
        if (cached.places.isNotEmpty &&
            remoteVersion.matches(
              RecommendedVersion(version: cached.version, etag: cached.etag),
            )) {
          return cached.withBundledPilgrimage();
        }
      } on ApiException catch (error) {
        if (error.statusCode == 401) rethrow;
        // Version endpoint missing/unreachable: still try the download
        // below; the cache is the fallback if that fails too.
      } catch (_) {}
    }
    try {
      final results = await Future.wait<Object>([
        _fetchCities(),
        _fetchPlaces(),
      ]);
      final cities = results[0] as List<RecommendedCity>;
      final places = dedupeRecommendedPlaces(
        results[1] as List<RecommendedPlace>,
      );
      // An empty download (transient backend/seed hiccup) must never
      // wipe a good cache or make every city's recommended places
      // vanish from Explore — keep serving the cached dataset.
      if (places.isEmpty && cached != null && cached.places.isNotEmpty) {
        return cached.asStale().withBundledPilgrimage();
      }
      if (remoteVersion == null) {
        // Best effort: record the revision we just downloaded so the
        // next open can skip the download. Failure is not fatal.
        try {
          remoteVersion = await _fetchVersion();
        } catch (_) {}
      }
      final data = RecommendedPlacesData(
        cities: cities,
        places: places,
        version: remoteVersion?.version ?? cached?.version ?? '',
        etag: remoteVersion?.etag ?? cached?.etag ?? '',
        fetchedAt: DateTime.now(),
      );
      try {
        await _saveCache(data);
      } catch (_) {
        // A cache write failure must not hide fresh data.
      }
      return data.withBundledPilgrimage();
    } on ApiException catch (error) {
      if (error.statusCode == 401) rethrow;
      if (cached != null) return cached.asStale().withBundledPilgrimage();
      // No cache and the server is unreachable/old: the bundled
      // pilgrimage dataset alone still gives Explore/Map/picker the
      // India/Nepal cities instead of an error-only screen.
      return _bundledOnly();
    } catch (_) {
      if (cached != null) return cached.asStale().withBundledPilgrimage();
      return _bundledOnly();
    }
  }

  RecommendedPlacesData _bundledOnly() => const RecommendedPlacesData(
    cities: [],
    places: [],
    stale: true,
  ).withBundledPilgrimage();
}
