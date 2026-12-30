import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/place_kind.dart';
import 'package:bagan_pilgrimage/models/place_photo.dart';

/// Recommended places served by the backend
/// (`/recommended-places/*`, login required for every endpoint): Myanmar
/// plus Thailand and Czechia merged into one dataset.
///
/// Myanmar source data is MyanmarTravelMap-v3.json; its descriptive
/// fields ([RecommendedPlace.whyVisit],
/// [RecommendedPlace.beautyDescription], [RecommendedPlace.description])
/// are Burmese source text and may have no English counterpart, while
/// Thailand/Czechia rows also carry English text
/// ([RecommendedPlace.whyVisitEn] and friends). Use the localized
/// getters (`whyVisitText(isMy:)`, `snippetText(isMy:)`, ...) so English
/// locale shows English when present and falls back to Burmese; UI
/// labels around them are localized my/en.

double? _asDouble(Object? value) => switch (value) {
  num() => value.toDouble(),
  String() => double.tryParse(value.trim()),
  _ => null,
};

int _asInt(Object? value) => switch (value) {
  num() => value.toInt(),
  String() => int.tryParse(value.trim()) ?? 0,
  _ => 0,
};

bool _asBool(Object? value, {bool fallback = false}) => switch (value) {
  bool() => value,
  num() => value != 0,
  String() => value.toLowerCase() == 'true' || value == '1',
  _ => fallback,
};

String _asString(Object? value) => value?.toString().trim() ?? '';

/// Country id of a city/place row. Rows and caches from before the
/// Thailand/Czechia merge have no `countryId` and are Myanmar.
String _asCountryId(Object? value) {
  final id = _asString(value).toLowerCase();
  return id.isEmpty ? 'myanmar' : id;
}

/// Photos of a place row, from whichever spelling the backend
/// uses: the `photos` array of `{url, attribution, ...}` objects
/// (Wikimedia, multiple per place), the older `photoUrls` /
/// `images` string lists, or the single-photo `photoUrl` /
/// `imageUrl` compat field. See [PlacePhoto.listFromJson].
List<PlacePhoto> _photosOf(Map<String, dynamic> json) =>
    PlacePhoto.listFromJson(json);

/// Localized country name for a recommended `countryId`
/// (`myanmar` / `thailand` / `czechia`); unknown ids show as-is.
/// Canonical recommended-dataset country id. The country catalog can
/// carry ISO codes (`MM` / `TH` / `CZ`) or prefixed ids while the
/// recommended dataset uses `myanmar` / `thailand` / `czechia`;
/// comparing them raw filtered every recommended place out.
String normalizeRecommendedCountryId(String countryId) =>
    switch (countryId.trim().toLowerCase()) {
      'mm' || 'myanmar' || 'country-myanmar' || 'burma' => 'myanmar',
      'th' || 'thailand' || 'country-thailand' => 'thailand',
      'cz' || 'czechia' || 'czech republic' || 'country-czechia' =>
        'czechia',
      'in' || 'india' || 'bharat' || 'country-india' => 'india',
      'np' || 'nepal' || 'country-nepal' => 'nepal',
      final other => other,
    };

String recommendedCountryName(String countryId, {required bool isMy}) =>
    switch (normalizeRecommendedCountryId(countryId)) {
      'myanmar' || '' => isMy ? 'မြန်မာ' : 'Myanmar',
      'thailand' => isMy ? 'ထိုင်းနိုင်ငံ' : 'Thailand',
      'czechia' => isMy ? 'ချက်နိုင်ငံ' : 'Czechia',
      'india' => isMy ? 'အိန္ဒိယ' : 'India',
      'nepal' => isMy ? 'နီပေါ' : 'Nepal',
      final other => other,
    };

/// `GET /recommended-places/version` payload.
class RecommendedVersion {
  const RecommendedVersion({
    this.version = '',
    this.etag = '',
    this.cityCount = 0,
    this.placeCount = 0,
  });

  factory RecommendedVersion.fromJson(Map<String, dynamic> json) =>
      RecommendedVersion(
        version: _asString(json['version']),
        etag: _asString(json['etag']),
        cityCount: _asInt(json['cityCount']),
        placeCount: _asInt(json['placeCount']),
      );

  final String version;
  final String etag;
  final int cityCount;
  final int placeCount;

  /// True when [other] describes the same dataset revision. Either a
  /// matching non-empty version or a matching non-empty etag is enough,
  /// so the app works whichever of the two the backend bumps.
  bool matches(RecommendedVersion other) =>
      (version.isNotEmpty && version == other.version) ||
      (etag.isNotEmpty && etag == other.etag);
}

class RecommendedCity {
  const RecommendedCity({
    required this.id,
    required this.mmName,
    required this.engName,
    this.regionMmName = '',
    this.regionEngName = '',
    this.latitude,
    this.longitude,
    this.placeCount = 0,
    this.recommended = true,
    this.source = '',
    this.catalogCityId = '',
    this.countryId = 'myanmar',
  });

  factory RecommendedCity.fromJson(Map<String, dynamic> json) =>
      RecommendedCity(
        id: _asString(json['id']),
        mmName: _asString(json['mmName']),
        engName: _asString(json['engName']),
        regionMmName: _asString(json['regionMmName']),
        regionEngName: _asString(json['regionEngName']),
        latitude: _asDouble(json['latitude']),
        longitude: _asDouble(json['longitude']),
        placeCount: _asInt(json['placeCount']),
        recommended: _asBool(json['recommended'], fallback: true),
        source: _asString(json['source']),
        catalogCityId: _asString(json['catalogCityId']),
        countryId: _asCountryId(json['countryId']),
      );

  /// Parse a bare list or a `{source, cities: [...]}` envelope, skipping junk rows
  /// and rows without an id or any name.
  static List<RecommendedCity> listFrom(Object? raw) {
    final rows = raw is Map ? raw['cities'] : raw;
    return [
      for (final item in rows as List? ?? const [])
        if (item is Map)
          RecommendedCity.fromJson(Map<String, dynamic>.from(item)),
    ].where(
      (city) =>
          city.id.isNotEmpty && city.displayName(isMy: true).isNotEmpty,
    ).toList();
  }

  final String id;
  final String mmName;
  final String engName;
  final String regionMmName;
  final String regionEngName;
  final double? latitude;
  final double? longitude;
  final int placeCount;
  final bool recommended;
  final String source;

  /// Matching catalog city id (e.g. `yangon`, `bangkok`, `prague`) when
  /// the backend provides one, alongside this dataset's own id
  /// (e.g. `city-yangon`, `city-bangkok`).
  final String catalogCityId;

  /// `myanmar` / `thailand` / `czechia`; old caches default to Myanmar.
  final String countryId;

  bool get isMyanmar => countryId == 'myanmar';

  String countryName({required bool isMy}) =>
      recommendedCountryName(countryId, isMy: isMy);

  String displayName({required bool isMy}) => isMy
      ? (mmName.isNotEmpty ? mmName : engName)
      : (engName.isNotEmpty ? engName : mmName);

  String regionName({required bool isMy}) => isMy
      ? (regionMmName.isNotEmpty ? regionMmName : regionEngName)
      : (regionEngName.isNotEmpty ? regionEngName : regionMmName);

  Map<String, dynamic> toJson() => {
    'id': id,
    'mmName': mmName,
    'engName': engName,
    'regionMmName': regionMmName,
    'regionEngName': regionEngName,
    'latitude': latitude,
    'longitude': longitude,
    'placeCount': placeCount,
    'recommended': recommended,
    'source': source,
    'catalogCityId': catalogCityId,
    'countryId': countryId,
  };
}

class RecommendedPlace {
  const RecommendedPlace({
    required this.id,
    required this.cityId,
    required this.mmName,
    required this.engName,
    this.latitude,
    this.longitude,
    this.whyVisit = '',
    this.beautyDescription = '',
    this.description = '',
    this.whyVisitEn = '',
    this.beautyDescriptionEn = '',
    this.descriptionEn = '',
    this.kind = '',
    this.recommended = true,
    this.source = '',
    this.catalogCityId = '',
    this.countryId = 'myanmar',
    this.photoUrl = '',
    this.photoUrls = const [],
    this.photos = const [],
  });

  factory RecommendedPlace.fromJson(Map<String, dynamic> json) {
    final photos = _photosOf(json);
    return RecommendedPlace(
      id: _asString(json['id']),
      cityId: _asString(json['cityId']),
      mmName: _asString(json['mmName']),
      engName: _asString(json['engName']),
      latitude: _asDouble(json['latitude']),
      longitude: _asDouble(json['longitude']),
      whyVisit: _asString(json['whyVisit']),
      beautyDescription: _asString(json['beautyDescription']),
      description: _asString(json['description']),
      whyVisitEn: _asString(json['whyVisitEn']),
      beautyDescriptionEn: _asString(json['beautyDescriptionEn']),
      descriptionEn: _asString(json['descriptionEn']),
      kind: _asString(json['kind']),
      recommended: _asBool(json['recommended'], fallback: true),
      source: _asString(json['source']),
      catalogCityId: _asString(json['catalogCityId']),
      countryId: _asCountryId(json['countryId']),
      photoUrl: photos.isEmpty ? '' : photos.first.url,
      photoUrls: [for (final photo in photos) photo.url],
      photos: photos,
    );
  }

  /// Parse a bare list or a `{source, places: [...]}` envelope, skipping junk rows
  /// and rows without an id or any name.
  static List<RecommendedPlace> listFrom(Object? raw) {
    final rows = raw is Map ? raw['places'] : raw;
    return [
      for (final item in rows as List? ?? const [])
        if (item is Map)
          RecommendedPlace.fromJson(Map<String, dynamic>.from(item)),
    ].where(
      (place) =>
          place.id.isNotEmpty && place.displayName(isMy: true).isNotEmpty,
    ).toList();
  }

  /// Parse a bare place object or a `{place: {...}}` wrapper.
  static RecommendedPlace? fromResponse(Object? raw) {
    final map = raw is Map && raw['place'] is Map ? raw['place'] : raw;
    if (map is! Map) return null;
    final place = RecommendedPlace.fromJson(Map<String, dynamic>.from(map));
    return place.id.isEmpty ? null : place;
  }

  final String id;
  final String cityId;
  final String mmName;
  final String engName;
  final double? latitude;
  final double? longitude;

  /// Burmese source text: why this place is worth visiting.
  final String whyVisit;

  /// Burmese source text: the beauty of the place.
  final String beautyDescription;

  /// Burmese source text: general description.
  final String description;

  /// English counterparts of the three descriptive fields. Present on
  /// Thailand/Czechia rows; Myanmar rows may leave them empty.
  final String whyVisitEn;
  final String beautyDescriptionEn;
  final String descriptionEn;

  /// Place kind id (e.g. `pagoda`, `museum`, `viewpoint`) as served;
  /// '' on old Myanmar rows/caches. Mapped through [PlaceKind.fromId]
  /// in [toPagoda] so card icon/label and the kind filter keep working.
  final String kind;
  final bool recommended;
  final String source;

  /// Matching catalog city id (e.g. `yangon`, `bangkok`), when provided.
  final String catalogCityId;

  /// `myanmar` / `thailand` / `czechia` / `india` / `nepal`; old
  /// caches default to Myanmar.
  final String countryId;

  /// Cover photo (Wikimedia for India/Nepal rows), '' when the row
  /// carries none. Parsed from `photoUrl` / `imageUrl` / the first
  /// `photoUrls` / `images` entry, whichever the backend sends.
  final String photoUrl;

  /// All photo URLs for the place, cover first. Kept for existing
  /// callers; [galleryPhotos] is the credited list the UI shows.
  final List<String> photoUrls;

  /// Credited photos (`photos` array), cover first. Empty on rows
  /// built in code with only [photoUrl] (bundled pilgrimage data) —
  /// use [galleryPhotos], which derives those too.
  final List<PlacePhoto> photos;

  /// Photos for the drawer gallery / full-screen viewer: [photos]
  /// when present, otherwise derived from [photoUrls] / [photoUrl]
  /// so bundled and old-cache rows still show their cover photo
  /// (Wikimedia Commons credit is derived from the URL).
  List<PlacePhoto> get galleryPhotos {
    if (photos.isNotEmpty) return photos;
    final urls = photoUrls.isNotEmpty
        ? photoUrls
        : (photoUrl.isEmpty ? const <String>[] : [photoUrl]);
    return [for (final url in urls) PlacePhoto(url: url)];
  }

  bool get isMyanmar => countryId == 'myanmar';

  String countryName({required bool isMy}) =>
      recommendedCountryName(countryId, isMy: isMy);

  String displayName({required bool isMy}) => isMy
      ? (mmName.isNotEmpty ? mmName : engName)
      : (engName.isNotEmpty ? engName : mmName);

  /// The other-language name, for the secondary line ('' when same/empty).
  String secondaryName({required bool isMy}) {
    final other = isMy ? engName : mmName;
    return other == displayName(isMy: isMy) ? '' : other;
  }

  bool get hasLocation =>
      latitude != null && longitude != null && latitude != 0 && longitude != 0;

  LatLng? get point => hasLocation ? LatLng(latitude!, longitude!) : null;

  /// Descriptive text in the current locale: Burmese locale reads the
  /// Burmese fields; English locale reads the `*En` fields and falls
  /// back to Burmese when a row has none (Myanmar rows).
  String whyVisitText({required bool isMy}) =>
      isMy || whyVisitEn.isEmpty ? whyVisit : whyVisitEn;

  String beautyText({required bool isMy}) =>
      isMy || beautyDescriptionEn.isEmpty
      ? beautyDescription
      : beautyDescriptionEn;

  String descriptionText({required bool isMy}) =>
      isMy || descriptionEn.isEmpty ? description : descriptionEn;

  /// Short card snippet: why-visit first, then beauty, then description,
  /// in the current locale.
  String snippetText({required bool isMy}) {
    final why = whyVisitText(isMy: isMy);
    if (why.isNotEmpty) return why;
    final beauty = beautyText(isMy: isMy);
    return beauty.isNotEmpty ? beauty : descriptionText(isMy: isMy);
  }

  /// Burmese-first snippet, kept for existing callers/tests.
  String get snippet => snippetText(isMy: true);

  Map<String, dynamic> toJson() => {
    'id': id,
    'cityId': cityId,
    'mmName': mmName,
    'engName': engName,
    'latitude': latitude,
    'longitude': longitude,
    'whyVisit': whyVisit,
    'beautyDescription': beautyDescription,
    'description': description,
    'whyVisitEn': whyVisitEn,
    'beautyDescriptionEn': beautyDescriptionEn,
    'descriptionEn': descriptionEn,
    'kind': kind,
    'recommended': recommended,
    'source': source,
    'catalogCityId': catalogCityId,
    'countryId': countryId,
    'photoUrl': photoUrl,
    'photoUrls': photoUrls,
    // Credited photos ride along so the offline cache (which stores
    // this JSON) never strips the gallery or its attribution.
    'photos': [for (final photo in galleryPhotos) photo.toJson()],
  };

  /// This place, keeping [other]'s photo when this copy has none —
  /// a detail refresh from a backend without photoUrls yet must not
  /// blank the bundled/cached photo already on screen.
  RecommendedPlace withPhotoFallback(RecommendedPlace other) =>
      galleryPhotos.isNotEmpty || other.galleryPhotos.isEmpty
      ? this
      : RecommendedPlace(
          id: id,
          cityId: cityId,
          mmName: mmName,
          engName: engName,
          latitude: latitude,
          longitude: longitude,
          whyVisit: whyVisit,
          beautyDescription: beautyDescription,
          description: description,
          whyVisitEn: whyVisitEn,
          beautyDescriptionEn: beautyDescriptionEn,
          descriptionEn: descriptionEn,
          kind: kind,
          recommended: recommended,
          source: source,
          catalogCityId: catalogCityId,
          countryId: countryId,
          photoUrl: other.photoUrl,
          photoUrls: other.photoUrls,
          photos: other.photos,
        );

  /// Bridge to the existing place UI (navigation destination, location
  /// card). The id is prefixed so it can never collide with a catalog or
  /// community place id in journey state.
  Pagoda toPagoda({bool isMy = true}) => Pagoda(
    id: 'recommended-$id',
    mmName: mmName.isNotEmpty ? mmName : engName,
    engName: engName,
    latitude: latitude,
    longitude: longitude,
    description: [
      if (whyVisitText(isMy: isMy).isNotEmpty) whyVisitText(isMy: isMy),
      if (beautyText(isMy: isMy).isNotEmpty) beautyText(isMy: isMy),
      if (descriptionText(isMy: isMy).isNotEmpty)
        descriptionText(isMy: isMy),
    ].join('\n\n'),
    kind: PlaceKind.fromId(kind),
    images: [for (final photo in galleryPhotos) photo.url],
    photos: galleryPhotos,
    // Journey marks are keyed by catalog city id (`yangon`), while this
    // dataset may only carry `city-yangon`; normalize so want-to-go /
    // visited marks land in the same journey the Explore tabs read.
    cityId: catalogCityId.isNotEmpty
        ? catalogCityId
        : (cityId.startsWith('city-') ? cityId.substring(5) : cityId),
    clientId: 'recommended-$id',
  );
}

/// Name key for duplicate matching: lower-cased, spaces and punctuation
/// removed, so "Shwe Dagon" / "Shwedagon" / "ရွှေတိဂုံ " compare equal-ish.
String normalizePlaceName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[\s\-_.,/()]+'), '');

/// Great-circle distance in metres, or null when either point is missing.
double? placeDistanceMeters(
  double? lat1,
  double? lng1,
  double? lat2,
  double? lng2,
) {
  if (lat1 == null || lng1 == null || lat2 == null || lng2 == null) {
    return null;
  }
  if ((lat1 == 0 && lng1 == 0) || (lat2 == 0 && lng2 == 0)) return null;
  const earthRadiusM = 6371000.0;
  final dLat = (lat2 - lat1) * math.pi / 180;
  final dLng = (lng2 - lng1) * math.pi / 180;
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180) *
          math.cos(lat2 * math.pi / 180) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return earthRadiusM * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

/// Whether a recommended place and an existing catalog/community place
/// are the same spot, so Explore shows it once (as the recommended card).
///
/// Matches when the pins are within ~120 m, or when a Burmese/English
/// name matches and the pins are not clearly apart (>2 km, which would
/// be a same-named place in another city). A name match with a missing
/// pin on either side still counts.
bool recommendedMatchesPagoda(RecommendedPlace place, Pagoda other) {
  final distance = placeDistanceMeters(
    place.latitude,
    place.longitude,
    other.latitude,
    other.longitude,
  );
  if (distance != null && distance <= 120) return true;
  final names = {
    normalizePlaceName(place.mmName),
    normalizePlaceName(place.engName),
  }..remove('');
  final otherNames = {
    normalizePlaceName(other.mmName),
    normalizePlaceName(other.engName),
  }..remove('');
  if (names.intersection(otherNames).isEmpty) return false;
  return distance == null || distance <= 2000;
}

/// Drop duplicate recommended rows (same id, or same normalized name in
/// the same city with pins within ~120 m / a missing pin), keeping the
/// first occurrence and the server order.
List<RecommendedPlace> dedupeRecommendedPlaces(
  Iterable<RecommendedPlace> places,
) {
  final kept = <RecommendedPlace>[];
  for (final place in places) {
    final duplicate = kept.any((existing) {
      if (existing.id == place.id) return true;
      if (existing.cityId != place.cityId) return false;
      final names = {
        normalizePlaceName(existing.mmName),
        normalizePlaceName(existing.engName),
      }..remove('');
      final otherNames = {
        normalizePlaceName(place.mmName),
        normalizePlaceName(place.engName),
      }..remove('');
      if (names.intersection(otherNames).isEmpty) return false;
      final distance = placeDistanceMeters(
        existing.latitude,
        existing.longitude,
        place.latitude,
        place.longitude,
      );
      return distance == null || distance <= 120;
    });
    if (!duplicate) kept.add(place);
  }
  return kept;
}

/// Resolve the app's selected catalog city id (e.g. `yangon`) to this
/// dataset's city id (e.g. `city-yangon`), so the recommended section
/// can default to the selected city. Returns [selectedCityId] itself
/// when no dataset city matches (places may still match by
/// `catalogCityId`), and '' when no city is selected (show all).
String resolveRecommendedCityId(
  List<RecommendedCity> cities,
  String selectedCityId, {
  String countryId = '',
  String cityMmName = '',
  String cityEngName = '',
}) {
  final selected = selectedCityId.trim();
  if (selected.isEmpty) return '';
  // The selected city can come from the country catalog with an id
  // this dataset does not know (only its name matches, e.g. a remote
  // Yangon row) — match by name too, like the transit entry does.
  final mmName = normalizePlaceName(cityMmName);
  final engName = normalizePlaceName(cityEngName);
  bool matches(RecommendedCity city) =>
      city.id == selected ||
      city.catalogCityId == selected ||
      city.id == 'city-$selected' ||
      selected == 'city-${city.id}' ||
      (mmName.isNotEmpty && normalizePlaceName(city.mmName) == mmName) ||
      (engName.isNotEmpty && normalizePlaceName(city.engName) == engName);
  // Prefer a city in the selected country (e.g. Bangkok/Thailand,
  // Prague/Czechia) so a catalog id shared across countries still
  // resolves to the right dataset city; then fall back to any match.
  final country = countryId.trim().toLowerCase();
  if (country.isNotEmpty) {
    for (final city in cities) {
      if (normalizeRecommendedCountryId(city.countryId) ==
              normalizeRecommendedCountryId(country) &&
          matches(city)) {
        return city.id;
      }
    }
  }
  for (final city in cities) {
    if (matches(city)) return city.id;
  }
  return selected;
}

/// Local city + text filter over the full recommended dataset, so city
/// chips and the Explore search box respond instantly and keep working
/// offline from cache. A non-empty [countryId] scopes everything to
/// that country: changing country in Explore shows only that
/// country's places, and All (empty [cityId]) means all cities of
/// that country — never unrelated countries. A city id (dataset
/// `city-bangkok` or catalog `bangkok`) keeps only that city's
/// places. Text matches
/// names, city/region/country names, kind and the descriptive fields
/// in both languages.
List<RecommendedPlace> filterRecommendedPlaces(
  List<RecommendedPlace> places, {
  String cityId = '',
  String countryId = '',
  String query = '',
  Map<String, RecommendedCity> citiesById = const {},
}) {
  final normalized = query.trim().toLowerCase();
  // A selected city is authoritative (Explore browsing): its
  // recommended places all show, whatever country id the catalog
  // stored for that city and wherever the user physically is. The
  // country scope only applies to the all-cities view.
  final country = cityId.trim().isEmpty
      ? normalizeRecommendedCountryId(countryId)
      : '';
  return [
    for (final place in places)
      if ((country.isEmpty ||
              normalizeRecommendedCountryId(place.countryId) == country) &&
          (cityId.isEmpty ||
              place.cityId == cityId ||
              place.cityId == 'city-$cityId' ||
              place.catalogCityId == cityId ||
              'city-${place.catalogCityId}' == cityId) &&
          (normalized.isEmpty ||
              place.mmName.toLowerCase().contains(normalized) ||
              place.engName.toLowerCase().contains(normalized) ||
              place.whyVisit.toLowerCase().contains(normalized) ||
              place.beautyDescription.toLowerCase().contains(normalized) ||
              place.description.toLowerCase().contains(normalized) ||
              place.whyVisitEn.toLowerCase().contains(normalized) ||
              place.beautyDescriptionEn.toLowerCase().contains(normalized) ||
              place.descriptionEn.toLowerCase().contains(normalized) ||
              place.kind.toLowerCase().contains(normalized) ||
              place.countryName(isMy: true).contains(normalized) ||
              place
                  .countryName(isMy: false)
                  .toLowerCase()
                  .contains(normalized) ||
              (citiesById[place.cityId]?.mmName.toLowerCase().contains(
                    normalized,
                  ) ??
                  false) ||
              (citiesById[place.cityId]?.engName.toLowerCase().contains(
                    normalized,
                  ) ??
                  false) ||
              (citiesById[place.cityId]?.regionMmName.toLowerCase().contains(
                    normalized,
                  ) ??
                  false) ||
              (citiesById[place.cityId]?.regionEngName.toLowerCase().contains(
                    normalized,
                  ) ??
                  false)))
        place,
  ];
}

/// Places offered when the user builds a personal trip
/// (ကိုယ်ပိုင် ခရီးစဉ်) in the Trips screen.
///
/// The catalog payload only carries places for Bagan, so a picker fed
/// from the catalog alone showed nothing for every other city. Merge
/// in the backend recommended dataset, scoped to the selected
/// city/country, ahead of catalog and custom places. A recommended
/// row that duplicates a catalog/custom place (the Bagan overlaps)
/// is dropped so it is offered once, as the catalog place.
List<Pagoda> tripPickerPlaces({
  required List<Pagoda> catalog,
  required List<Pagoda> extra,
  required List<RecommendedPlace> recommended,
  String cityId = '',
  String countryId = '',
  bool isMy = true,
  Map<String, RecommendedCity> citiesById = const {},
}) {
  // Auto route waypoints (trip GPS locations stored as custom
  // places) are route stops, not places to pick for a new trip.
  final cleanExtra = [
    for (final place in extra)
      if (!place.isAutoRouteWaypoint) place,
  ];
  final recommendedPagodas = <Pagoda>[];
  for (final place in filterRecommendedPlaces(
    recommended,
    cityId: cityId,
    countryId: countryId,
    citiesById: citiesById,
  )) {
    final pagoda = place.toPagoda(isMy: isMy);
    final duplicate = [
      ...catalog,
      ...cleanExtra,
      ...recommendedPagodas,
    ].any(
      (other) =>
          other.id == pagoda.id || recommendedMatchesPagoda(place, other),
    );
    if (!duplicate) recommendedPagodas.add(pagoda);
  }
  final seen = <String>{};
  return [
    for (final place in [...recommendedPagodas, ...catalog, ...cleanExtra])
      if (seen.add(place.id)) place,
  ];
}
