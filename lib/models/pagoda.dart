import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/place_kind.dart';
import 'package:bagan_pilgrimage/models/place_photo.dart';

class Pagoda {
  const Pagoda({
    required this.id,
    required this.mmName,
    required this.engName,
    required this.latitude,
    required this.longitude,
    this.description,
    this.kind = PlaceKind.pagoda,
    this.cityId = 'bagan',
    this.images = const [],
    this.photos = const [],
    this.videos = const [],
    this.address = '',
    this.phone = '',
    this.openingHours = '',
    this.authorId = '',
    this.authorName = '',
    this.visibility = 'PUBLIC',
    this.clientId = '',
  });
  factory Pagoda.fromLocalJson(Map<String, dynamic> json) => Pagoda(
    id: json['id'] as String,
    mmName: json['mmName'] as String,
    engName: json['engName'] as String? ?? '',
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    description: json['description'] as String?,
    kind: PlaceKind.fromId(json['kind'] as String?),
    cityId: json['cityId'] as String? ?? 'bagan',
    images: [
      for (final photo in PlacePhoto.listFromJson(json)) photo.url,
    ],
    photos: PlacePhoto.listFromJson(json),
    videos: [
      for (final item in json['videos'] as List? ?? json['videoUrls'] as List? ?? const [])
        item.toString(),
    ],
    address: json['address'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    openingHours: json['openingHours'] as String? ?? '',
    authorId: json['authorId'] as String? ?? '',
    authorName: json['authorName'] as String? ?? '',
    visibility: json['visibility'] as String? ?? 'PUBLIC',
    clientId: json['clientId'] as String? ?? json['id'] as String? ?? '',
  );
  factory Pagoda.fromCatalog(
    Map<String, dynamic> json, {
    required String cityId,
    String? description,
  }) {
    return Pagoda(
      id: json['id']?.toString() ?? '',
      mmName: json['mmName']?.toString() ?? '',
      engName: json['engName']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      description: json['description'] as String? ?? description,
      kind: PlaceKind.fromId(json['kind'] as String?),
      cityId: json['cityId']?.toString() ?? cityId,
      images: [
        for (final photo in PlacePhoto.listFromJson(json)) photo.url,
      ],
      photos: PlacePhoto.listFromJson(json),
      videos: [
        for (final item in json['videos'] as List? ?? json['videoUrls'] as List? ?? const [])
          item.toString(),
      ],
      address: json['address']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      openingHours: json['openingHours']?.toString() ?? '',
      authorId: json['authorId']?.toString() ?? '',
      authorName: json['authorName']?.toString() ?? '',
      visibility: json['visibility']?.toString() ?? 'PUBLIC',
      clientId: json['clientId']?.toString() ?? json['id']?.toString() ?? '',
    );
  }

  factory Pagoda.fromSharedJson(Map<String, dynamic> json) => Pagoda(
    id: json['id']?.toString() ?? '',
    mmName: json['mmName']?.toString() ?? '',
    engName: json['engName']?.toString() ?? '',
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    description: json['description'] as String?,
    kind: PlaceKind.fromId(json['kind'] as String?),
    cityId: json['cityId']?.toString() ?? 'bagan',
    images: [
      for (final photo in PlacePhoto.listFromJson(json)) photo.url,
    ],
    photos: PlacePhoto.listFromJson(json),
    videos: [
      for (final item in json['videos'] as List? ?? json['videoUrls'] as List? ?? const [])
        item.toString(),
    ],
    address: json['address'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    openingHours: json['openingHours'] as String? ?? '',
    authorId: json['authorId']?.toString() ?? '',
    authorName: json['authorName']?.toString() ?? '',
    visibility: json['visibility']?.toString() ?? 'PUBLIC',
    clientId: json['clientId']?.toString() ?? json['id']?.toString() ?? '',
  );

  static List<Pagoda> mergeUnique(Iterable<Pagoda> places) {
    final seen = <String>{};
    return [
      for (final place in places)
        if (seen.add(place.id) &&
            (place.mergeKey.isEmpty || seen.add(place.mergeKey)))
          place,
    ];
  }
  final String id;
  final String mmName;
  final String engName;
  final double? latitude;
  final double? longitude;
  final String? description;
  final PlaceKind kind;
  final String cityId;
  final List<String> images;

  /// Credited photos (recommended places carry Wikimedia
  /// attribution here); empty for plain catalog/custom rows.
  final List<PlacePhoto> photos;

  /// Gallery photos with credits, deriving bare entries from
  /// [images] when no credited list was stored.
  List<PlacePhoto> get galleryPhotos => photos.isNotEmpty
      ? photos
      : [for (final url in images) PlacePhoto(url: url)];
  final List<String> videos;
  final String address;
  final String phone;
  final String openingHours;
  final String authorId;
  final String authorName;
  final String visibility;
  final String clientId;
  String get mergeKey {
    final key = clientId.isEmpty ? id : clientId;
    return key.isEmpty ? '' : 'c:$key';
  }
  bool get isCustom => id.startsWith('local-');

  /// Approved Add Location submission (id `submission-<id>`): shown
  /// as a pin/card, but not editable via the shared-place endpoints.
  bool get isSubmission => id.startsWith('submission-');

  /// Auto-generated route waypoint: sampled GPS/track points stored as
  /// custom places when a shared trip route is saved
  /// (`JourneyStore.saveSharedPostRoute`, ids `local-from-<post>-<i>`).
  /// They exist only so the saved route can resolve its stops on the
  /// route/replay map; the user never added them as places, so they
  /// must not appear in saved-places lists or counts. The server copy
  /// keeps the same id as its clientId, so check both.
  bool get isAutoRouteWaypoint =>
      id.startsWith('local-from-') || clientId.startsWith('local-from-');

  /// Snapshot of a backend recommended place, stored in customPlaces
  /// only so a personal trip that picked it can resolve its stops
  /// offline / after restart. The user never added it as their own
  /// place, so saved-places lists and counts must skip it (same
  /// treatment as [isAutoRouteWaypoint]).
  bool get isRecommendedSnapshot =>
      id.startsWith('recommended-') || clientId.startsWith('recommended-');

  /// A trip point, not a standalone place: sampled GPS/track points of
  /// a shared trip and recommended-place snapshots picked into a trip.
  /// Trip points belong to their trip unit (embedded route waypoints);
  /// they must never be stored/published as individual custom or
  /// shared places, or they mix into recommended/community lists.
  bool get isTripPoint => isAutoRouteWaypoint || isRecommendedSnapshot;
  bool get isShared => authorId.isNotEmpty && !isCustom;
  bool ownedBy(String userId) =>
      isCustom || (userId.isNotEmpty && authorId == userId);
  Map<String, dynamic> toLocalJson() => {
    'id': id,
    'kind': kind.id,
    'mmName': mmName,
    'engName': engName,
    'latitude': latitude,
    'longitude': longitude,
    'description': description,
    'cityId': cityId,
    'images': images,
    'photos': [for (final photo in galleryPhotos) photo.toJson()],
    'videos': videos,
    'address': address,
    'phone': phone,
    'openingHours': openingHours,
    'authorId': authorId,
    'authorName': authorName,
    'visibility': visibility,
    'clientId': clientId.isEmpty ? id : clientId,
  };
  Map<String, dynamic> toCatalogJson() => {
    'id': id,
    'mmName': mmName,
    'engName': engName,
    'latitude': latitude,
    'longitude': longitude,
    'description': description ?? '',
    'kind': kind.id,
    'cityId': cityId,
    'images': images,
  };
  bool get hasLocation =>
      latitude != null && longitude != null && latitude != 0 && longitude != 0;
  LatLng? get point =>
      hasLocation ? LatLng(latitude!, longitude!) : null;
}
