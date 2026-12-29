import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/places/add_custom_place_page.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/routes/route_detail_page.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/widgets/map/pagoda_map_pin.dart';

class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    required this.data,
    required this.city,
    this.followUser = false,
    this.onPickCity,
  });
  final BaganData data;
  final TripCity city;
  final bool followUser;

  /// Opens the country/city selector. The button lives on the map
  /// screen (not the AppBar); the home shell owns the selected city,
  /// so picking goes through this callback. Null hides the button.
  final VoidCallback? onPickCity;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final _mapController = MapController();
  final _location = const LocationService();
  final _store = JourneyStore();
  late Future<UserJourney> _journey = _store.load();
  double _rotation = 0;
  LatLng? _current;
  bool _locating = false;
  bool _satellite = false;
  List<Pagoda> _community = const [];

  @override
  void initState() {
    super.initState();
    if (widget.followUser) {
      _current = TripSession.here;
    }
    _loadCommunity();
  }

  @override
  void didUpdateWidget(MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.city.id != widget.city.id) {
      _loadCommunity();
    }
  }

  Future<void> _loadCommunity() async {
    try {
      final rows = await ApiClient.instance.sharedPlaces(
        cityId: TripSession.hasCity ? widget.city.id : '',
      );
      if (!mounted) return;
      setState(() {
        _community = [
          for (final row in rows)
            if (!Pagoda.fromSharedJson(row).isTripPoint)
              Pagoda.fromSharedJson(row),
        ];
      });
    } catch (_) {}
  }

  Future<void> _goToMyLocation({bool silent = false}) async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final current = await _location.current();
      if (!mounted) return;
      TripSession.here = current;
      setState(() {
        _current = current;
        _locating = false;
      });
      _mapController.move(current, 15);
    } catch (error) {
      if (!mounted) return;
      setState(() => _locating = false);
      if (silent) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  void _resetNorth() {
    _mapController.rotate(0);
    setState(() => _rotation = 0);
  }

  Future<void> _addAt(LatLng point) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => AddCustomPlacePage(
          initialPoint: point,
          satellite: _satellite,
        ),
      ),
    );
    if (result == null) return;
    await _store.addCustomPlace(const UserJourney.empty(), result);
    try {
      await ApiClient.instance.publishSharedPlaceIfVisible(result);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _journey = _store.load();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.placeSaved('${result['mmName']}'))),
    );
    await _loadCommunity();
  }

  /// Add-place entry moved here from the removed records screen:
  /// opens the same form, pinned at the current location when known
  /// and otherwise at the centre of the visible map. Long-pressing
  /// the map still adds a place at that exact point.
  Future<void> _addPlace() =>
      _addAt(_current ?? _mapController.camera.center);

  @override
  Widget build(BuildContext context) => FutureBuilder<UserJourney>(
    future: _journey,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final journey = snapshot.data!;
      final extras = journey.placeExtras;
      // Map pins are standalone places; trip points show only as part
      // of their trip's route line, never as individual pins.
      final places = Pagoda.mergeUnique([
        ...widget.data.places,
        ...extras.where((place) => !place.isTripPoint),
        ..._community,
      ]).where((place) => place.hasLocation).toList();
      final activeRoute = [
        ...widget.data.routes,
        ...journey.customRoutes.map(TravelRoute.fromLocalJson),
      ].where((route) => journey.isActiveRoute(route.id)).firstOrNull;
      final activePlaces = activeRoute == null
          ? const <Pagoda>[]
          : widget.data.uniquePlaces(
              journey.placeOrderFor(activeRoute.id, activeRoute.placeIds),
              extra: extras,
            );
      return Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: widget.followUser
                  ? (TripSession.here ?? widget.city.point)
                  : widget.city.point,
              initialZoom: widget.followUser
                  ? (TripSession.here == null ? 6 : 15)
                  : 12,
              maxZoom: MapBasemap.maxZoomFor(_satellite),
              onMapReady: widget.followUser
                  ? () => unawaited(_goToMyLocation(silent: true))
                  : null,
              onMapEvent: (event) {
                final next = event.camera.rotation;
                if ((next - _rotation).abs() > 0.2) {
                  setState(() => _rotation = next);
                }
              },
              onLongPress: (_, point) => _addAt(point),
            ),
            children: [
              MapBasemap.layer(satellite: _satellite),
              MarkerLayer(
                markers: [
                  for (final place in places)
                    Marker(
                      point: place.point!,
                      width: 112,
                      height: 24,
                      alignment: Alignment.center,
                      rotate: true,
                      child: PagodaMapPin(
                        name: place.mmName,
                        icon: place.kind.icon,
                        color: place.kind.color,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PlaceDetailPage(place: place),
                          ),
                        ),
                      ),
                    ),
                  if (_current != null)
                    Marker(
                      point: _current!,
                      width: 28,
                      height: 28,
                      child: const Icon(
                        Icons.my_location,
                        color: Colors.blue,
                        size: 22,
                      ),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            left: 12,
            right: 72,
            top: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (activeRoute != null)
                  Card(
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.flag_outlined),
                      title: Text(activeRoute.name),
                      subtitle: Text(
                        context.l10n.mapProgress(
                          journey
                              .progressFor(activePlaces.map((place) => place.id))
                              .label,
                        ),
                      ),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RouteDetailPage(
                              route: activeRoute,
                              places: activePlaces,
                              catalog: widget.data.routes.any(
                                (route) => route.id == activeRoute.id,
                              ),
                            ),
                          ),
                        );
                        setState(() {
                          _journey = _store.load();
                        });
                      },
                    ),
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.touch_app_outlined,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.l10n.mapLongPressHint,
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 12,
            bottom: 40,
            child: Column(
              children: [
                if (widget.onPickCity != null) ...[
                  FloatingActionButton.small(
                    heroTag: 'map-pick-city',
                    tooltip: context.l10n.pickCity,
                    onPressed: widget.onPickCity,
                    child: const Icon(Icons.location_city_outlined),
                  ),
                  const SizedBox(height: 12),
                ],
                FloatingActionButton.small(
                  heroTag: 'map-add-place',
                  tooltip: context.l10n.addPlace,
                  onPressed: _addPlace,
                  child: const Icon(Icons.add_location_alt_outlined),
                ),
                const SizedBox(height: 12),
                SatelliteToggleButton(
                  satellite: _satellite,
                  heroTag: 'map-satellite',
                  onPressed: () {
                    final next = !_satellite;
                    setState(() => _satellite = next);
                    MapBasemap.clampZoom(_mapController, satellite: next);
                  },
                ),
                const SizedBox(height: 12),
                CompassButton(rotation: _rotation, onPressed: _resetNorth),
                const SizedBox(height: 12),
                FloatingActionButton.small(
                  heroTag: 'map-my-location',
                  tooltip: context.l10n.currentLocation,
                  onPressed: _goToMyLocation,
                  child: _locating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                ),
              ],
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: MapAttribution(satellite: _satellite),
          ),
        ],
      );
    },
  );
}
