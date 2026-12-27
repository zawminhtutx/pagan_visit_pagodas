import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/travel_route.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/services/route_order.dart';

class BaganData {
  BaganData({required this.places, required this.routes})
    : _placesById = {for (final place in places) place.id: place};
  final List<Pagoda> places;
  final List<TravelRoute> routes;
  final Map<String, Pagoda> _placesById;
  Pagoda? placeById(String id) => _placesById[id];

  List<Pagoda> arranged(Iterable<Pagoda> places, {LatLng? start}) =>
      RouteOrder.arrange(places, pointOf: (place) => place.point, start: start);

  List<Pagoda> nearby(Iterable<Pagoda> places, LatLng origin) {
    final ranked = [
      for (final place in places)
        if (place.point case final point?)
          (place: place, meters: LocationService.metersBetween(origin, point)),
    ]..sort((a, b) => a.meters.compareTo(b.meters));
    return [for (final item in ranked) item.place];
  }

  List<Pagoda> uniquePlaces(
    Iterable<String> ids, {
    Iterable<Pagoda> extra = const [],
  }) {
    final extras = {for (final place in extra) place.id: place};
    final seen = <String>{};
    return [
      for (final id in ids)
        if (seen.add(id)) ?(placeById(id) ?? extras[id]),
    ];
  }

  BaganData forCity(String cityId) => BaganData(
    places: [for (final place in places) if (place.cityId == cityId) place],
    routes: [for (final route in routes) if (route.cityId == cityId) route],
  );

  BaganData overlay(BaganData other) {
    final nextPlaces = {for (final place in places) place.id: place};
    for (final place in other.places) {
      nextPlaces[place.id] = place;
    }
    final nextRoutes = {for (final route in routes) route.id: route};
    for (final route in other.routes) {
      nextRoutes[route.id] = route;
    }
    return BaganData(
      places: nextPlaces.values.toList(),
      routes: nextRoutes.values.toList(),
    );
  }

  List<Pagoda> search(String query) {
    final normalized = query.trim().toLowerCase();
    return normalized.isEmpty
        ? places
        : places
              .where(
                (place) =>
                    place.mmName.toLowerCase().contains(normalized) ||
                    place.engName.toLowerCase().contains(normalized) ||
                    place.kind.label.toLowerCase().contains(normalized),
              )
              .toList();
  }
}
