

class TravelRoute {
  const TravelRoute({
    required this.id,
    required this.name,
    required this.description,
    required this.placeIds,
    this.cityId = 'bagan',
  });
  factory TravelRoute.fromJson(
    Map<String, dynamic> json, {
    String cityId = 'bagan',
  }) => TravelRoute(
    id: json['TravelRouteId'] as String,
    name: json['TravelRouteName'] as String,
    description: json['TravelRouteDescription'] as String,
    placeIds: (json['PagodaList'] as List<dynamic>).cast<String>(),
    cityId: cityId,
  );
  factory TravelRoute.fromLocalJson(Map<String, dynamic> json) => TravelRoute(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    placeIds: [
      for (final id in json['placeIds'] as List<dynamic>? ?? const [])
        id.toString(),
    ],
    cityId: json['cityId']?.toString() ?? 'bagan',
  );
  factory TravelRoute.fromCatalog(
    Map<String, dynamic> json, {
    required String cityId,
  }) {
    if (json['TravelRouteId'] != null || json['PagodaList'] != null) {
      return TravelRoute.fromJson(json, cityId: cityId);
    }
    return TravelRoute.fromLocalJson({...json, 'cityId': json['cityId'] ?? cityId});
  }
  final String id;
  final String name;
  final String description;
  final List<String> placeIds;
  final String cityId;
  bool get isCustom => id.startsWith('local-route-');
  Map<String, dynamic> toLocalJson() => {
    'id': id,
    'name': name,
    'description': description,
    'placeIds': placeIds,
    'cityId': cityId,
  };
  Map<String, dynamic> toCatalogJson() => toLocalJson();
}
