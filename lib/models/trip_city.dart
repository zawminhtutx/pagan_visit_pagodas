import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/country_catalog.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';

class CatalogRegistry {
  static Set<String> ids = {'bagan'};
  static List<TripCity> cities = const [];

  static bool has(String id) => ids.contains(id);

  static void reset() {
    ids = {'bagan'};
    cities = const [];
  }

  static void apply(Iterable<TripCity> catalogCities) {
    final builtIn = {for (final city in myanmarTripCities) city.id};
    ids = {'bagan', for (final city in catalogCities) city.id};
    cities = [
      for (final city in catalogCities)
        if (city.id.isNotEmpty && !builtIn.contains(city.id)) city,
    ];
  }
}

class TripCity {
  const TripCity({
    required this.id,
    required this.mmName,
    required this.engName,
    required this.latitude,
    required this.longitude,
    this.countryId = TravelCountry.defaultCountryId,
    bool available = false,
  }) : listed = available;

  final String id;

  /// Country this city belongs to (နိုင်ငံ). Cities from before the country
  /// catalog — built-in, custom, and old cached catalogs — are Myanmar.
  final String countryId;
  final String mmName;
  final String engName;
  final double latitude;
  final double longitude;
  final bool listed;

  bool get available => listed || hasCatalog;

  LatLng get point => LatLng(latitude, longitude);

  /// City name in the app language, falling back to whichever name
  /// the catalog actually has (some cities only carry one).
  String displayName(String localeCode) {
    if (localeCode == 'en' && engName.trim().isNotEmpty) return engName;
    if (mmName.trim().isNotEmpty) return mmName;
    return engName;
  }

  bool get hasCatalog => CatalogRegistry.has(id);

  bool get isCustom {
    for (final city in myanmarTripCities) {
      if (city.id == id) return false;
    }
    for (final city in CatalogRegistry.cities) {
      if (city.id == id) return false;
    }
    return true;
  }

  bool matches(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return mmName.toLowerCase().contains(normalized) ||
        engName.toLowerCase().contains(normalized);
  }

  factory TripCity.fromLocalJson(Map<String, dynamic> json) => TripCity(
    id: json['id']?.toString() ?? '',
    mmName: json['mmName']?.toString() ?? '',
    engName: json['engName']?.toString() ?? '',
    latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
    longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
    countryId:
        json['countryId']?.toString().isNotEmpty == true
            ? json['countryId'].toString()
            : TravelCountry.defaultCountryId,
  );

  Map<String, dynamic> toLocalJson() => {
    'id': id,
    'mmName': mmName,
    'engName': engName,
    'latitude': latitude,
    'longitude': longitude,
    'countryId': countryId,
  };
}

class CityRegistry {
  static List<TripCity> custom = const [];

  static List<TripCity> get all => [
    ...myanmarTripCities,
    ...CatalogRegistry.cities,
    ...custom,
  ];

  static void setCustom(Iterable<TripCity> cities) {
    custom = [
      for (final city in cities)
        if (city.id.isNotEmpty && city.isCustom) city,
    ];
  }
}

class TripSession {
  static const hereId = 'here';
  static TripCity? _selected;
  static LatLng? here;

  static bool get hasCity => _selected != null;

  static TripCity get city => _selected ?? hereCity;

  static set city(TripCity value) {
    if (value.id == hereId) {
      _selected = null;
      return;
    }
    _selected = value;
  }

  static void clearCity() {
    _selected = null;
  }

  static TripCity get hereCity => TripCity(
    id: hereId,
    mmName: 'လက်ရှိနေရာ',
    engName: 'Here',
    latitude: here?.latitude ?? 19.75,
    longitude: here?.longitude ?? 96.10,
  );

  /// Nearest known city to a GPS [point], or null when the point is
  /// farther than [maxDistanceMeters] from every known city (or no
  /// city has coordinates). Pure location math: the manually selected
  /// browsing city is never consulted.
  static TripCity? nearestKnownCity(
    LatLng point, {
    double maxDistanceMeters = 150000,
  }) {
    TripCity? best;
    var bestMeters = double.infinity;
    for (final city in CityRegistry.all) {
      if (city.latitude == 0 && city.longitude == 0) continue;
      final meters = LocationService.metersBetween(point, city.point);
      if (meters < bestMeters) {
        best = city;
        bestMeters = meters;
      }
    }
    if (best == null || bestMeters > maxDistanceMeters) return null;
    return best;
  }

  /// The city a trip starting at GPS [point] belongs to. The current
  /// location is authoritative on the Trips screen: whichever city
  /// the user selected for browsing catalog/recommended places, a
  /// trip started here is filed under the nearest known city to the
  /// GPS fix — or under [hereId] when there is no fix / no known
  /// city nearby — never under the selected browsing city.
  static String authoritativeCityId(LatLng? point) =>
      point == null ? hereId : (nearestKnownCity(point)?.id ?? hereId);

  /// City the Map screen AppBar should name. [displayed] is the city
  /// the map itself last reported showing (the user panned there, or
  /// tapped my-location and landed there) and wins while it lasts;
  /// otherwise the selected browsing city, or — with no selection —
  /// the nearest known city to the current GPS fix. Null means no
  /// city can be named yet, so the title stays generic
  /// ("လက်ရှိနေရာ" / "Current place").
  static TripCity? mapTitleCity({
    TripCity? displayed,
    bool displayedKnown = false,
    TripCity? selected,
    LatLng? here,
  }) {
    if (displayedKnown) {
      // The map reported what it shows; a null / "here" report
      // means no known city there, so no fallback to the selection.
      return (displayed == null || displayed.id == hereId)
          ? null
          : displayed;
    }
    if (selected != null) return selected;
    if (here == null) return null;
    final nearest = nearestKnownCity(here);
    return nearest;
  }

  /// Display city for a GPS [point]: nearest known city, else a
  /// "here" city centred on the point itself.
  static TripCity authoritativeCity(LatLng? point) {
    if (point == null) return hereCity;
    return nearestKnownCity(point) ??
        TripCity(
          id: hereId,
          mmName: 'လက်ရှိနေရာ',
          engName: 'Here',
          latitude: point.latitude,
          longitude: point.longitude,
        );
  }
}

TripCity? cityById(String id) {
  for (final city in CityRegistry.all) {
    if (city.id == id) return city;
  }
  return null;
}

TripCity? cityByName(String name) {
  final normalized = name.trim().toLowerCase();
  if (normalized.isEmpty) return null;
  for (final city in CityRegistry.all) {
    if (city.id.toLowerCase() == normalized ||
        city.mmName.toLowerCase() == normalized ||
        city.engName.toLowerCase() == normalized) {
      return city;
    }
  }
  return null;
}

const myanmarTripCities = <TripCity>[
  TripCity(
    id: 'yangon',
    mmName: 'ရန်ကုန်',
    engName: 'Yangon',
    latitude: 16.8409,
    longitude: 96.1735,
  ),
  TripCity(
    id: 'mandalay',
    mmName: 'မန္တလေး',
    engName: 'Mandalay',
    latitude: 21.9588,
    longitude: 96.0891,
  ),
  TripCity(
    id: 'bagan',
    mmName: 'ပုဂံ',
    engName: 'Bagan',
    latitude: 21.1717,
    longitude: 94.8585,
    available: true,
  ),
  TripCity(
    id: 'inle',
    mmName: 'အင်းလေး',
    engName: 'Inle Lake',
    latitude: 20.55,
    longitude: 96.91,
  ),
  TripCity(
    id: 'taunggyi',
    mmName: 'တောင်ကြီး',
    engName: 'Taunggyi',
    latitude: 20.7892,
    longitude: 97.0378,
  ),
  TripCity(
    id: 'kalaw',
    mmName: 'ကလော',
    engName: 'Kalaw',
    latitude: 20.633,
    longitude: 96.57,
  ),
  TripCity(
    id: 'pyinoolwin',
    mmName: 'ပြင်ဦးလွင်',
    engName: 'Pyin Oo Lwin',
    latitude: 22.035,
    longitude: 96.457,
  ),
  TripCity(
    id: 'ngapali',
    mmName: 'ငပလီ',
    engName: 'Ngapali',
    latitude: 18.4135,
    longitude: 94.3376,
  ),
  TripCity(
    id: 'ngwesaung',
    mmName: 'ငွေဆောင်',
    engName: 'Ngwe Saung',
    latitude: 16.862,
    longitude: 94.389,
  ),
  TripCity(
    id: 'chaungtha',
    mmName: 'ချောင်းသာ',
    engName: 'Chaung Tha',
    latitude: 16.953,
    longitude: 94.442,
  ),
  TripCity(
    id: 'hpaan',
    mmName: 'ဘားအံ',
    engName: 'Hpa-An',
    latitude: 16.8906,
    longitude: 97.6378,
  ),
  TripCity(
    id: 'mawlamyine',
    mmName: 'မော်လမြိုင်',
    engName: 'Mawlamyine',
    latitude: 16.4905,
    longitude: 97.628,
  ),
  TripCity(
    id: 'bago',
    mmName: 'ပဲခူး',
    engName: 'Bago',
    latitude: 17.335,
    longitude: 96.4797,
  ),
  TripCity(
    id: 'kyaiktiyo',
    mmName: 'ကျိုက်ထီးရိုး',
    engName: 'Kyaiktiyo',
    latitude: 17.481,
    longitude: 97.098,
  ),
  TripCity(
    id: 'mrauku',
    mmName: 'မြောက်ဦး',
    engName: 'Mrauk U',
    latitude: 20.599,
    longitude: 93.194,
  ),
  TripCity(
    id: 'naypyitaw',
    mmName: 'နေပြည်တော်',
    engName: 'Naypyidaw',
    latitude: 19.7633,
    longitude: 96.0785,
  ),
  TripCity(
    id: 'pathein',
    mmName: 'ပုသိမ်',
    engName: 'Pathein',
    latitude: 16.779,
    longitude: 94.732,
  ),
  TripCity(
    id: 'monywa',
    mmName: 'မုံရွာ',
    engName: 'Monywa',
    latitude: 22.1086,
    longitude: 95.1358,
  ),
  TripCity(
    id: 'dawei',
    mmName: 'ထားဝယ်',
    engName: 'Dawei',
    latitude: 14.073,
    longitude: 98.194,
  ),
  TripCity(
    id: 'myeik',
    mmName: 'မြိတ်',
    engName: 'Myeik',
    latitude: 12.439,
    longitude: 98.6,
  ),
];

List<TripCity> citiesMatching(
  String query, {
  LatLng? origin,
  String? countryId,
}) {
  final matches = [
    for (final city in CityRegistry.all)
      if ((countryId == null ||
              countryId.isEmpty ||
              city.countryId == countryId) &&
          city.matches(query))
        city,
  ];
  if (origin == null) return matches;
  return [...matches]..sort(
    (a, b) => LocationService.metersBetween(
      origin,
      a.point,
    ).compareTo(LocationService.metersBetween(origin, b.point)),
  );
}
