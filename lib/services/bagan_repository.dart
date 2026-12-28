import 'package:flutter/services.dart';

import 'package:bagan_pilgrimage/models/bagan_data.dart';
import 'package:bagan_pilgrimage/models/city_catalog.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/bagan_map_catalog.dart';
import 'package:bagan_pilgrimage/services/catalog_store.dart';
import 'package:bagan_pilgrimage/services/journey_sync.dart';

/// Place/route data for explore, map and places.
///
/// Loading order for the Bagan base catalog is server-first with an offline
/// cache: [loadLocal] returns the cached server copy immediately when one
/// exists and only falls back to the bundled `BaganMap.json` asset on first
/// install (or if the cache is unreadable). [refreshRemote] then runs in
/// the background: it version-checks the server catalog, downloads it only
/// when it changed, and refreshes the city catalogs as before. Any failure
/// (offline, old backend, invalid payload) keeps the local data and returns
/// null or the unchanged merge — never an error for the UI to show.
class BaganRepository {
  static BaganData? _base;
  static Future<BaganData?>? _refreshInFlight;

  static Future<BaganData> load() async {
    final local = await loadLocal();
    return await refreshRemote() ?? local;
  }

  static Future<BaganData> loadLocal() async {
    final base = await _loadBase();
    final cached = await CatalogStore.load();
    CatalogRegistry.apply([for (final catalog in cached) catalog.city]);
    return merge(base, cached);
  }

  /// Background refresh; concurrent calls share one run. Returns the merged
  /// data to live-swap into the UI, or null when nothing could be refreshed
  /// (offline / server unreachable) and local data should stay as shown.
  static Future<BaganData?> refreshRemote() {
    return _refreshInFlight ??= _refreshRemote().whenComplete(
      () => _refreshInFlight = null,
    );
  }

  static Future<BaganData?> _refreshRemote() async {
    try {
      if (!await JourneySync.refreshOnline()) return null;
    } catch (_) {
      return null;
    }

    var refreshed = false;

    // Bagan base catalog: version-check, download only when changed,
    // validate, then atomically replace the cache. Independent of the city
    // catalogs below so one failing leg never blocks the other.
    try {
      final cached = await BaganMapCatalogStore.instance.load();
      final result = await BaganMapCatalogSync.instance.sync(cached: cached);
      if (result.outcome != BaganMapSyncOutcome.failed) {
        refreshed = true;
        if (result.data != null) _base = result.data;
      }
    } catch (_) {
      // Keep the cached/bundled base catalog.
    }

    List<CityCatalog> catalogs;
    try {
      catalogs = await ApiClient.instance.catalogs();
      await CatalogStore.save(catalogs);
      refreshed = true;
    } catch (_) {
      catalogs = await CatalogStore.load();
    }
    CatalogRegistry.apply([for (final catalog in catalogs) catalog.city]);

    if (!refreshed) return null;
    return merge(await _loadBase(), catalogs);
  }

  static BaganData merge(BaganData base, List<CityCatalog> catalogs) {
    var data = base;
    for (final catalog in catalogs) {
      data = data.overlay(
        BaganData(places: catalog.places, routes: catalog.routes),
      );
    }
    return data;
  }

  /// Cached server catalog if present, else the bundled asset. The result
  /// is kept in memory; a successful background sync replaces it.
  static Future<BaganData> _loadBase() async {
    if (_base != null) return _base!;
    final cached = await BaganMapCatalogStore.instance.load();
    if (cached != null) return _base = cached.data;
    return _base = await _loadBundled();
  }

  static Future<BaganData> _loadBundled() async {
    final source = await rootBundle.loadString('BaganMap.json');
    return parseBaganMapCatalog(source);
  }
}
