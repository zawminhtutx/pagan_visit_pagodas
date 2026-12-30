/// A paid/sponsored business listing (shop, resort, KTV, restaurant,
/// hotel, cafe…) served by `GET /business-places?city=`.
///
/// The backend only returns active, unexpired listings; parsing is
/// still defensive (string coordinates, missing optional fields,
/// inactive/expired rows dropped in [parseList]) so a malformed row
/// can never crash the map or Explore.
class BusinessPlace {
  const BusinessPlace({
    required this.id,
    required this.name,
    required this.category,
    this.latitude,
    this.longitude,
    this.city = '',
    this.country = '',
    this.phone = '',
    this.photoUrl = '',
    this.description = '',
    this.paidUntil,
    this.active = true,
  });

  final String id;
  final String name;

  /// One of SHOP / RESORT / KTV / RESTAURANT / HOTEL / CAFE / OTHER
  /// (upper-case, as sent by the backend; unknown values are kept
  /// as-is and displayed with the generic label/icon).
  final String category;
  final double? latitude;
  final double? longitude;
  final String city;
  final String country;
  final String phone;
  final String photoUrl;
  final String description;
  final DateTime? paidUntil;
  final bool active;

  bool get hasLocation =>
      latitude != null &&
      longitude != null &&
      latitude! >= -90 &&
      latitude! <= 90 &&
      longitude! >= -180 &&
      longitude! <= 180 &&
      !(latitude == 0 && longitude == 0);

  bool get hasPhone => phone.trim().isNotEmpty;
  bool get hasPhoto => photoUrl.trim().isNotEmpty;

  bool isVisibleAt(DateTime now) =>
      active && (paidUntil == null || paidUntil!.isAfter(now));

  factory BusinessPlace.fromJson(Map<String, dynamic> json) {
    double? coord(Object? value) =>
        value is num ? value.toDouble() : double.tryParse('${value ?? ''}');
    final paidRaw = json['paidUntil']?.toString() ?? '';
    return BusinessPlace(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString().trim() ?? '',
      category: (json['category']?.toString().trim().toUpperCase() ?? ''),
      latitude: coord(json['latitude']),
      longitude: coord(json['longitude']),
      city: json['city']?.toString().trim() ?? '',
      country: json['country']?.toString().trim() ?? '',
      phone: json['phone']?.toString().trim() ?? '',
      photoUrl: json['photoUrl']?.toString().trim() ?? '',
      description: json['description']?.toString().trim() ?? '',
      paidUntil: paidRaw.isEmpty ? null : DateTime.tryParse(paidRaw),
      active: json['active'] != false,
    );
  }

  /// Parses the `{items: [...]}` contract (a bare list is accepted
  /// too), dropping nameless, inactive and expired rows.
  static List<BusinessPlace> parseList(Object? decoded, {DateTime? now}) {
    final rawItems = switch (decoded) {
      {'items': final List items} => items,
      final List items => items,
      _ => const [],
    };
    final at = now ?? DateTime.now();
    return [
      for (final item in rawItems)
        if (item is Map)
          BusinessPlace.fromJson(Map<String, dynamic>.from(item)),
    ].where((place) => place.name.isNotEmpty && place.isVisibleAt(at)).toList();
  }

  /// Normalized comparison key for city/country matching: the
  /// backend `city` is free text (admin-entered), while the app
  /// knows a city by id (`yangon`), English name (`Yangon`) and
  /// Burmese name — all three must be able to match.
  static String normalizePlaceKey(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');

  bool matchesCityKeys(Iterable<String> keys) {
    if (city.isEmpty) return true;
    final mine = normalizePlaceKey(city);
    return keys.any((key) => normalizePlaceKey(key) == mine);
  }

  bool matchesCountryKey(String key) {
    if (country.isEmpty || key.isEmpty) return true;
    return normalizePlaceKey(country) == normalizePlaceKey(key);
  }
}
