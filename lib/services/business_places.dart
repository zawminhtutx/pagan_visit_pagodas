import 'package:bagan_pilgrimage/models/business_place.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';

/// Sponsored business listings (`GET /business-places?city=`).
///
/// Phase 1 is read-only in the app: the admin creates listings and
/// sets `paidUntil` on the backend; businesses arrange advertising
/// by phone (see [adminPhone], the same KPay/WavePay contact used
/// for Premium purchase requests).
///
/// Every fetch is graceful: guests, offline devices and an old
/// backend without the endpoint all get an empty list — never an
/// error surface on the map or in Explore.
abstract final class BusinessPlacesService {
  /// Admin contact for advertising (also the Premium KPay/WavePay
  /// placeholder number).
  static const adminPhone = '092053454';

  /// Listings for one city. [cityKeys] are the names the app knows
  /// the city by (English name, id, Burmese name); the backend
  /// `city` filter is free text, so each key is tried in order
  /// until one returns rows, and rows are re-checked client-side
  /// so a backend that ignores the filter cannot leak another
  /// city's listings onto this screen.
  static Future<List<BusinessPlace>> forCity(List<String> cityKeys) async {
    if (!ApiClient.instance.isLoggedIn) return const [];
    final keys = [
      for (final key in cityKeys)
        if (key.trim().isNotEmpty) key.trim(),
    ];
    if (keys.isEmpty) return forCountry('');
    for (final key in keys) {
      final rows = await _fetch(key);
      final matched = [
        for (final place in rows)
          if (place.matchesCityKeys(keys)) place,
      ];
      if (matched.isNotEmpty) return matched;
    }
    return const [];
  }

  /// Listings across all cities of [countryKey] (Explore's
  /// all-cities view). An empty [countryKey] returns everything
  /// the backend sends.
  static Future<List<BusinessPlace>> forCountry(String countryKey) async {
    if (!ApiClient.instance.isLoggedIn) return const [];
    final rows = await _fetch('');
    return [
      for (final place in rows)
        if (place.matchesCountryKey(countryKey)) place,
    ];
  }

  static Future<List<BusinessPlace>> _fetch(String city) async {
    try {
      return await ApiClient.instance
          .businessPlaces(city: city)
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      // Offline / guest session expired / endpoint not deployed
      // yet: sponsored listings simply do not appear.
      return const [];
    }
  }
}
