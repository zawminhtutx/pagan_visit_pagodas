class PagePlace {
  const PagePlace({
    required this.id,
    required this.cityId,
    required this.mmName,
    this.engName = '',
    this.description = '',
    this.kind = 'other',
    this.images = const [],
    this.latitude = 0,
    this.longitude = 0,
    this.published = true,
  });

  final String id;
  final String cityId;
  final String mmName;
  final String engName;
  final String description;
  final String kind;
  final List<String> images;
  final double latitude;
  final double longitude;
  final bool published;

  factory PagePlace.fromJson(Map<String, dynamic> json) => PagePlace(
    id: json['id']?.toString() ?? '',
    cityId: json['cityId']?.toString() ?? '',
    mmName: json['mmName']?.toString() ?? '',
    engName: json['engName']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    kind: json['kind']?.toString() ?? 'other',
    images: [
      for (final item in json['images'] as List? ?? const []) item.toString(),
    ],
    latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
    longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
    published: json['published'] != false,
  );
}

class PageRouteItem {
  const PageRouteItem({
    required this.id,
    required this.cityId,
    required this.name,
    this.description = '',
    this.placeIds = const [],
    this.published = true,
  });

  final String id;
  final String cityId;
  final String name;
  final String description;
  final List<String> placeIds;
  final bool published;

  factory PageRouteItem.fromJson(Map<String, dynamic> json) => PageRouteItem(
    id: json['id']?.toString() ?? '',
    cityId: json['cityId']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    placeIds: [
      for (final id in json['placeIds'] as List? ?? const []) id.toString(),
    ],
    published: json['published'] != false,
  );
}

class BusinessPage {
  const BusinessPage({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.cityId,
    this.about = '',
    this.avatarUrl = '',
    this.coverUrl = '',
    this.category = 'other',
    this.cityMmName = '',
    this.cityEngName = '',
    this.cityLatitude = 0,
    this.cityLongitude = 0,
    this.published = true,
    this.places = const [],
    this.routes = const [],
  });

  final String id;
  final String ownerId;
  final String name;
  final String about;
  final String avatarUrl;
  final String coverUrl;
  final String category;
  final String cityId;
  final String cityMmName;
  final String cityEngName;
  final double cityLatitude;
  final double cityLongitude;
  final bool published;
  final List<PagePlace> places;
  final List<PageRouteItem> routes;

  factory BusinessPage.fromJson(Map<String, dynamic> json) => BusinessPage(
    id: json['id']?.toString() ?? '',
    ownerId: json['ownerId']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    about: json['about']?.toString() ?? '',
    avatarUrl: json['avatarUrl']?.toString() ?? '',
    coverUrl: json['coverUrl']?.toString() ?? '',
    category: json['category']?.toString() ?? 'other',
    cityId: json['cityId']?.toString() ?? '',
    cityMmName: json['cityMmName']?.toString() ?? '',
    cityEngName: json['cityEngName']?.toString() ?? '',
    cityLatitude: (json['cityLatitude'] as num?)?.toDouble() ?? 0,
    cityLongitude: (json['cityLongitude'] as num?)?.toDouble() ?? 0,
    published: json['published'] != false,
    places: [
      for (final item in json['places'] as List? ?? const [])
        if (item is Map) PagePlace.fromJson(Map<String, dynamic>.from(item)),
    ],
    routes: [
      for (final item in json['routes'] as List? ?? const [])
        if (item is Map) PageRouteItem.fromJson(Map<String, dynamic>.from(item)),
    ],
  );
}
