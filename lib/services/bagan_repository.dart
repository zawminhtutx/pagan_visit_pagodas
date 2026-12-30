import 'package:bagan_pilgrimage/models/bagan_data.dart';
import 'package:bagan_pilgrimage/models/city_catalog.dart';
import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/place_kind.dart';
import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/bundled_pilgrimage.dart';
import 'package:bagan_pilgrimage/services/catalog_store.dart';
import 'package:bagan_pilgrimage/services/journey_sync.dart';
import 'package:bagan_pilgrimage/services/recommended_places.dart';

/// Place/route data for explore, map and places.
///
/// Recommended places live only in the recommended dataset now
/// (Bagan's 53 pagodas included, `city-bagan`): the old bundled
/// `BaganMap.json` asset and the `/catalog/bagan-map` catalog were
/// removed on 2026-12-29, after the 53 places were merged into
/// recommended (deduplicating the 4 that existed in both). So the
/// base here is converted from ALL recommended places — every city,
/// not just Bagan — otherwise the Map screen (which pins
/// [BaganData.places] for the selected city) shows no recommended
/// pins outside Bagan. [loadLocal] reads the
/// cached recommended dataset (empty until the first logged-in
/// download), and [refreshRemote] downloads it in the background
/// alongside the city catalogs, which still overlay other cities'
/// catalog places/routes. Any failure (offline, guest, old backend)
/// keeps the local data and returns null or the unchanged merge —
/// never an error for the UI to show.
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

  /// Background refresh; concurrent calls share one run. Returns the
  /// merged data to live-swap into the UI, or null when nothing could
  /// be refreshed (offline / server unreachable) and local data should
  /// stay as shown.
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

    // Recommended dataset (the Bagan base): version-checked download
    // with offline cache inside the loader. Guests get a 401, which
    // just keeps whatever cache exists.
    try {
      final data = await RecommendedPlacesLoader().load();
      _base = baseFromRecommended(data.places);
      refreshed = true;
    } catch (_) {
      // Keep the cached base.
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

  /// Base places from the recommended dataset: every recommended
  /// place, converted to a [Pagoda] keyed by its catalog city id, so
  /// `BaganData.forCity` hands the Map screen that city's recommended
  /// pins (Mandalay, Yangon, Bangkok, …) and Explore merges the local
  /// copy into the recommended card instead of duplicating it.
  ///
  /// Bagan keeps its special identity: the recommended id is kept as
  /// the place id (the 49 merged BaganMap pagodas kept their original
  /// UUID ids in the dataset), so saved marks/routes referencing
  /// those places still resolve. Other cities go through
  /// [RecommendedPlace.toPagoda], whose `recommended-<id>` identity
  /// matches the Explore card for the same place.
  static BaganData baseFromRecommended(List<RecommendedPlace> places) {
    // Bundled India/Nepal pilgrimage places merge in here too, so Map
    // pins show them from the offline cache before any backend update.
    final merged = mergeBundledPilgrimagePlaces(places);
    return BaganData(
      places: [
        for (final place in merged)
          if (place.catalogCityId == 'bagan' || place.cityId == 'city-bagan')
            Pagoda(
              id: place.id,
              mmName: place.mmName.isNotEmpty ? place.mmName : place.engName,
              engName: place.engName,
              latitude: place.latitude,
              longitude: place.longitude,
              description: [
                if (place.whyVisit.isNotEmpty) place.whyVisit,
                if (place.beautyDescription.isNotEmpty)
                  place.beautyDescription,
                if (place.description.isNotEmpty) place.description,
              ].join('\n\n'),
              kind: PlaceKind.fromId(
                place.kind.isEmpty ? 'pagoda' : place.kind,
              ),
              cityId: 'bagan',
              clientId: place.id,
            )
          else
            place.toPagoda(),
      ],
      routes: const [],
    );
  }

  /// Back-compat alias: the base used to be Bagan-only, which is
  /// exactly why recommended pins vanished from the Map in every
  /// other city.
  static BaganData baganBaseFromRecommended(List<RecommendedPlace> places) =>
      baseFromRecommended(places);

  /// Cached recommended dataset if present, else no Bagan base yet.
  /// The result is kept in memory; a successful background refresh
  /// replaces it.
  static Future<BaganData> _loadBase() async {
    if (_base != null) return _base!;
    final cached = await RecommendedPlacesStore.load();
    // No cache yet (first run / guest / offline): still seed the
    // bundled India/Nepal pilgrimage places, so their Map pins and
    // Explore local cards exist before the first logged-in download
    // instead of an empty base hiding them.
    return _base = baseFromRecommended(cached?.places ?? const []);
  }
}
