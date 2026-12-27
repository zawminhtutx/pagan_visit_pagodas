import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/country_catalog.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';

enum LocationAutoDetectOutcome {
  /// A country (and, when the country has cities, its nearest city) was
  /// selected and persisted.
  selected,

  /// GPS put the user in a country the catalog does not have yet. The
  /// current selection was left untouched.
  countryUnavailable,

  /// Auto-detect is off, or the user chose a country/city manually.
  skipped,

  /// Location/geocoding was unavailable. Always silent in the UI.
  failed,
}

class LocationAutoDetectResult {
  const LocationAutoDetectResult._(
    this.outcome, {
    this.city,
    this.country,
    this.countryName = '',
  });

  const LocationAutoDetectResult.selected({
    TripCity? city,
    TravelCountry? country,
  }) : this._(
          LocationAutoDetectOutcome.selected,
          city: city,
          country: country,
        );

  const LocationAutoDetectResult.countryUnavailable(String countryName)
      : this._(
          LocationAutoDetectOutcome.countryUnavailable,
          countryName: countryName,
        );

  const LocationAutoDetectResult.skipped()
      : this._(LocationAutoDetectOutcome.skipped);

  const LocationAutoDetectResult.failed()
      : this._(LocationAutoDetectOutcome.failed);

  final LocationAutoDetectOutcome outcome;

  /// Nearest city in the detected country; null when that country has no
  /// cities yet (the country selection is still persisted).
  final TripCity? city;
  final TravelCountry? country;

  /// Reverse-geocoded country name for [countryUnavailable]; may be ''.
  final String countryName;
}

/// Matches a reverse-geocoded country against the catalog: ISO code first
/// (case-insensitive), then the English (or Myanmar) country name.
TravelCountry? matchTravelCountry(
  List<TravelCountry> countries, {
  String? isoCountryCode,
  String? countryName,
}) {
  final code = (isoCountryCode ?? '').trim().toLowerCase();
  if (code.isNotEmpty) {
    for (final country in countries) {
      if (country.code.trim().toLowerCase() == code) return country;
    }
  }
  final name = (countryName ?? '').trim().toLowerCase();
  if (name.isNotEmpty) {
    for (final country in countries) {
      if (country.engName.trim().toLowerCase() == name ||
          country.mmName.trim().toLowerCase() == name) {
        return country;
      }
    }
  }
  return null;
}

/// Nearest city to [origin], optionally within [maxDistanceMeters].
/// Cities without coordinates (0, 0) are ignored.
TripCity? nearestCity(
  List<TripCity> cities,
  LatLng origin, {
  double? maxDistanceMeters,
}) {
  TripCity? best;
  var bestMeters = double.infinity;
  for (final city in cities) {
    if (city.latitude == 0 && city.longitude == 0) continue;
    final meters = LocationService.metersBetween(origin, city.point);
    if (meters < bestMeters) {
      best = city;
      bestMeters = meters;
    }
  }
  if (best == null) return null;
  if (maxDistanceMeters != null && bestMeters > maxDistanceMeters) {
    return null;
  }
  return best;
}

/// Merges city lists de-duplicated by id. The first entry for an id wins,
/// except that a later entry with real coordinates replaces a (0, 0) one.
List<TripCity> mergeCitiesById(
  Iterable<TripCity> first,
  Iterable<TripCity> second,
) {
  final byId = <String, TripCity>{};
  for (final city in [...first, ...second]) {
    if (city.id.isEmpty) continue;
    final existing = byId[city.id];
    if (existing == null ||
        (existing.latitude == 0 &&
            existing.longitude == 0 &&
            (city.latitude != 0 || city.longitude != 0))) {
      byId[city.id] = city;
    }
  }
  return byId.values.toList();
}

/// Pre-auto-detect users never recorded a manual flag, so an existing
/// stored country/city selection from before this feature counts as a
/// manual choice that must not be overridden.
bool isPreFeatureManualSelection({
  required bool? manualFlag,
  required bool hasStoredCountrySelection,
  required bool hasSelectedCity,
}) =>
    manualFlag == null && (hasStoredCountrySelection || hasSelectedCity);

/// GPS auto-detect of the travel country + nearest city, run once per app
/// session from the home page.
///
/// Rules:
/// - Off in Settings, or a manual country/city choice exists: skip.
/// - Pre-feature installs with an existing selection: treat it as manual
///   (recorded as such) and skip.
/// - Permission denied / location off / timeout / geocode failure with no
///   local city within 150 km: fail silently, selection untouched.
/// - Detected country not in the catalog: report it, selection untouched.
/// - Otherwise persist the country and its nearest city. The manual flag
///   is recorded as false (not true) so the next launch does not mistake
///   this auto selection for a pre-feature manual one, and so travelling
///   to another country re-detects.
class LocationAutoDetect {
  LocationAutoDetect._();

  static bool _hasRun = false;
  static bool _running = false;

  /// Test/settings hook: allow [run] to attempt detection again.
  static void resetSessionGuard() {
    _hasRun = false;
    _running = false;
  }

  static Future<LocationAutoDetectResult> run() async {
    if (_hasRun || _running) return const LocationAutoDetectResult.skipped();
    _running = true;
    try {
      return await _run();
    } catch (_) {
      // Never throw to the UI.
      return const LocationAutoDetectResult.failed();
    } finally {
      _running = false;
    }
  }

  static Future<LocationAutoDetectResult> _run() async {
    final settings = AppSettings.instance;
    // Make sure SharedPreferences is loaded before reading the flags,
    // even if the home page was created before settings finished loading.
    await settings.load();
    if (!settings.autoDetectLocation) {
      return const LocationAutoDetectResult.skipped();
    }
    final manual = settings.manualCountryCitySelection;
    if (manual == true) return const LocationAutoDetectResult.skipped();
    if (manual == null) {
      final app = await JourneyStore.loadApp();
      if (isPreFeatureManualSelection(
        manualFlag: manual,
        hasStoredCountrySelection: settings.hasStoredCountrySelection,
        hasSelectedCity: app.hasSelectedCity,
      )) {
        await settings.setManualCountryCitySelection(true);
        return const LocationAutoDetectResult.skipped();
      }
    }

    // Past the cheap checks: this counts as the session's one attempt,
    // whatever the outcome, so snackbars/permission prompts do not repeat
    // if the home page is recreated.
    _hasRun = true;

    final origin = await _currentPosition();
    if (origin == null) return const LocationAutoDetectResult.failed();
    TripSession.here = origin;

    Placemark? placemark;
    try {
      final placemarks = await placemarkFromCoordinates(
        origin.latitude,
        origin.longitude,
      ).timeout(const Duration(seconds: 10));
      if (placemarks.isNotEmpty) placemark = placemarks.first;
    } catch (_) {
      placemark = null;
    }
    final isoCode = (placemark?.isoCountryCode ?? '').trim();
    final countryName = (placemark?.country ?? '').trim();
    if (isoCode.isEmpty && countryName.isEmpty) {
      return _selectNearestLocalCity(origin);
    }

    var countries = const [TravelCountry.myanmar];
    try {
      final fetched = await ApiClient.instance.countries().timeout(
        const Duration(seconds: 15),
      );
      if (fetched.isNotEmpty) countries = fetched;
    } catch (_) {
      // Offline / old backend: fall back to built-in Myanmar only.
    }
    final country = matchTravelCountry(
      countries,
      isoCountryCode: isoCode,
      countryName: countryName,
    );
    if (country == null) {
      // The user may have picked manually / disabled auto-detect while
      // the requests above were in flight; then stay silent entirely.
      if (!_stillAllowed(settings)) {
        return const LocationAutoDetectResult.skipped();
      }
      return LocationAutoDetectResult.countryUnavailable(countryName);
    }

    var remoteCities = const <TripCity>[];
    try {
      remoteCities = await ApiClient.instance
          .citiesByCountry(country.id)
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      remoteCities = const [];
    }
    final cities = mergeCitiesById(
      remoteCities,
      citiesMatching('', countryId: country.id),
    );
    final nearest = nearestCity(cities, origin);
    return _commitSelection(
      settings,
      countryId: country.id,
      city: nearest,
      country: country,
    );
  }

  /// Whether auto-detect may still apply a result right now. Rechecked
  /// before committing because the user can pick a country/city by hand,
  /// or turn auto-detect off, while GPS/geocoding/catalog requests are
  /// still in flight — that choice must win.
  static bool _stillAllowed(AppSettings settings) =>
      settings.autoDetectLocation &&
      settings.manualCountryCitySelection != true;

  static Future<LocationAutoDetectResult> _commitSelection(
    AppSettings settings, {
    required String countryId,
    TripCity? city,
    TravelCountry? country,
  }) async {
    if (!_stillAllowed(settings)) {
      return const LocationAutoDetectResult.skipped();
    }
    await settings.setSelectedCountryId(countryId);
    if (!_stillAllowed(settings)) {
      return const LocationAutoDetectResult.skipped();
    }
    // Record "not manual" so this auto selection is not later mistaken
    // for a pre-feature manual choice, and travel re-detects.
    await settings.setManualCountryCitySelection(false);
    if (city == null) {
      return LocationAutoDetectResult.selected(country: country);
    }
    if (!_stillAllowed(settings)) {
      return const LocationAutoDetectResult.skipped();
    }
    TripSession.city = city;
    await JourneyStore.setActiveCity(city.id);
    return LocationAutoDetectResult.selected(city: city, country: country);
  }

  /// Reverse geocoding gave no country: fall back to the nearest known
  /// city within 150 km, otherwise fail silently.
  static Future<LocationAutoDetectResult> _selectNearestLocalCity(
    LatLng origin,
  ) async {
    final nearest = nearestCity(
      CityRegistry.all,
      origin,
      maxDistanceMeters: 150000,
    );
    if (nearest == null) return const LocationAutoDetectResult.failed();
    return _commitSelection(
      AppSettings.instance,
      countryId: nearest.countryId,
      city: nearest,
      country: nearest.countryId == TravelCountry.defaultCountryId
          ? TravelCountry.myanmar
          : null,
    );
  }

  static Future<LatLng?> _currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return LatLng(position.latitude, position.longitude);
    } catch (_) {
      return null;
    }
  }
}
