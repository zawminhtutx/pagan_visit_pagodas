import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/places/add_custom_place_page.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/routes/navigation_route_page.dart';
import 'package:bagan_pilgrimage/screens/routes/route_detail_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/widgets/business_places.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/widgets/map/pagoda_map_pin.dart';
import 'package:bagan_pilgrimage/widgets/place_gallery_sheet.dart';

class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    required this.data,
    required this.city,
    this.followUser = false,
    this.onPickCity,
    this.onDisplayedCityChanged,
  });
  final BaganData data;
  final TripCity city;
  final bool followUser;

  /// Opens the country/city selector. The button lives on the map
  /// screen (not the AppBar); the home shell owns the selected city,
  /// so picking goes through this callback. Null hides the button.
  final VoidCallback? onPickCity;

  /// Reports the city the map is currently showing — after the user
  /// pans to another city or taps my-location — so the home shell
  /// can name it in the AppBar title. Null means the map centre is
  /// not near any known city. Picking a city does not come through
  /// here; the shell already knows that selection.
  final ValueChanged<TripCity?>? onDisplayedCityChanged;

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
  List<BusinessPlace> _businessPlaces = const [];

  /// Last city reported via [MapPage.onDisplayedCityChanged], so the
  /// shell is only rebuilt when the named city actually changes.
  /// [_reportedCityKnown] separates "nothing reported yet" from a
  /// reported null (map centre near no known city).
  TripCity? _reportedCity;
  bool _reportedCityKnown = false;
  Timer? _panReportTimer;

  /// Long-press direction selection: points the user long-pressed,
  /// in selection order. Display/route order is nearest-first from
  /// the current GPS position (see [MapDirection.orderNearestFirst]).
  final List<LatLng> _selected = [];
  List<LatLng> _routePoints = const [];
  double? _routeKm;
  bool _routing = false;
  bool _routeIsRoad = false;
  int _routeSeq = 0;
  bool _going = false;

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';

  List<LatLng> get _orderedSelected =>
      MapDirection.orderNearestFirst(_selected, current: _current);

  @override
  void initState() {
    super.initState();
    if (widget.followUser) {
      _current = TripSession.here;
    }
    _loadCommunity();
    _loadBusinessPlaces();
  }

  @override
  void didUpdateWidget(MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.city.id != widget.city.id) {
      _loadCommunity();
      _loadBusinessPlaces();
      // A new selected city recentres the map on it; any city the
      // user had panned to no longer describes what is showing.
      // The shell titles the selection itself, so just forget the
      // last report instead of sending a new one from here (this
      // runs during the shell's build).
      _reportedCity = null;
      _reportedCityKnown = false;
      _panReportTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _panReportTimer?.cancel();
    super.dispose();
  }

  void _reportDisplayedCity(TripCity? city) {
    if (_reportedCityKnown && _reportedCity?.id == city?.id) return;
    _reportedCity = city;
    _reportedCityKnown = true;
    widget.onDisplayedCityChanged?.call(city);
  }

  /// The map moved: once it settles, name the nearest known city to
  /// its centre (null when there is none within range). Debounced
  /// so a long pan across several cities only retitles at the end.
  void _schedulePanReport(LatLng center) {
    _panReportTimer?.cancel();
    _panReportTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      // Still centred on the selected city (a zoom/rotate, or a
      // picked city the registry does not know): keep its name
      // instead of snapping to some other nearby registry city.
      final onSelectedCity = !widget.followUser &&
          LocationService.metersBetween(center, widget.city.point) < 1000;
      _reportDisplayedCity(
        onSelectedCity
            ? widget.city
            : TripSession.nearestKnownCity(center),
      );
    });
  }

  Future<void> _loadCommunity() async {
    final cityId = TripSession.hasCity ? widget.city.id : '';
    var places = const <Pagoda>[];
    try {
      final rows = await ApiClient.instance.sharedPlaces(cityId: cityId);
      places = [
        for (final row in rows)
          if (!Pagoda.fromSharedJson(row).isTripPoint)
            Pagoda.fromSharedJson(row),
      ];
    } catch (_) {}
    // Approved Add Location submissions (audience-filtered by the
    // server; login required, so guest/offline simply adds none).
    // Merged as pins, deduped by their submission-<id> id.
    if (AppSettings.instance.isLoggedIn) {
      try {
        final approved = await ApiClient.instance.approvedPlaceSubmissions(
          cityId: cityId,
        );
        places = Pagoda.mergeUnique([
          ...places,
          for (final item in approved)
            item.toPagoda(cityFallback: cityId),
        ]);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _community = places);
  }

  /// Sponsored pins for the selected city. Graceful by design:
  /// guest/offline/old backend = no pins, never an error on the map.
  Future<void> _loadBusinessPlaces() async {
    final city = widget.city;
    final places = await BusinessPlacesService.forCity([
      if (city.engName.isNotEmpty) city.engName,
      city.id,
      if (city.mmName.isNotEmpty) city.mmName,
    ]);
    if (!mounted || widget.city.id != city.id) return;
    setState(() => _businessPlaces = places);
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
      // The map now shows where the user actually is, which may be
      // a different city from the selected browsing city: retitle.
      _panReportTimer?.cancel();
      _reportDisplayedCity(TripSession.authoritativeCity(current));
    } catch (error) {
      if (!mounted) return;
      setState(() => _locating = false);
      if (silent) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  /// Tapping a place pin opens the Google-Maps-style drawer:
  /// photo gallery (tap a photo for full-screen), name, kind and
  /// Directions / Details. Recommended pins carry their credited
  /// Wikimedia photos through [Pagoda.galleryPhotos].
  Future<void> _showPlaceDrawer(Pagoda place) async {
    final action = await showPlaceGallerySheet(
      context,
      title: _isMy
          ? (place.mmName.isNotEmpty ? place.mmName : place.engName)
          : (place.engName.isNotEmpty ? place.engName : place.mmName),
      subtitle: [
        place.kind.label,
        if (_isMy && place.engName.isNotEmpty) place.engName,
        if (!_isMy && place.mmName.isNotEmpty) place.mmName,
      ].join('  •  '),
      snippet: place.description ?? '',
      photos: place.galleryPhotos,
      primaryLabel: place.hasLocation ? context.l10n.directionsAction : null,
      secondaryLabel: context.l10n.viewDetails,
    );
    if (!mounted || action == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => action == PlaceGalleryAction.primary
            ? NavigationRoutePage(destination: place)
            : PlaceDetailPage(place: place),
      ),
    );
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
    // Add Location submission already went to the server: PRIVATE/
    // FRIENDS are published to that audience, PUBLIC is pending
    // admin approval — never save a local copy that would show a
    // pending place instantly or duplicate the approved pin.
    if (result['placeSubmission'] == true) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${result['submissionMessage'] ?? ''}')),
      );
      await _loadCommunity();
      return;
    }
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

  /// Add-place button (the only add entry on this screen; no
  /// long-press-to-add): opens the form pinned at the current
  /// location when known, otherwise at the centre of the map.
  Future<void> _addPlace() =>
      _addAt(_current ?? _mapController.camera.center);

  /// Long-press selects a point for directions; long-pressing near
  /// an already-selected point (or tapping its numbered pin)
  /// deselects it. Two or more selected points draw the route.
  void _toggleSelected(LatLng point) {
    final existing = _selected.indexWhere(
      (selected) => MapDirection.metersBetween(selected, point) < 40,
    );
    setState(() {
      if (existing >= 0) {
        _selected.removeAt(existing);
      } else {
        _selected.add(point);
      }
    });
    unawaited(_refreshRoute());
  }

  void _clearSelected() {
    _routeSeq++;
    setState(() {
      _selected.clear();
      _routePoints = const [];
      _routeKm = null;
      _routing = false;
      _routeIsRoad = false;
    });
  }


  /// Go: turn the long-press direction selection into a trip.
  /// The stops (nearest-first) become a custom route, a ready
  /// (not yet started) trip is prepared for it, and the Start
  /// Trip ready map opens — tracking begins only when Start is
  /// tapped there, exactly like a route trip.
  Future<void> _goTrip() async {
    if (_going || _selected.isEmpty) return;
    setState(() => _going = true);
    try {
      // Only one ongoing trip at a time, across all cities.
      final ongoing = (await JourneyStore.loadApp()).openTripRef;
      if (!mounted) return;
      final existing = ongoing?.log;
      if (existing != null) {
        // A prepared (ready) trip has not started: it cannot be
        // finished, only discarded. A running trip is finished.
        final ready = existing.isReady;
        final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              ready ? 'စတင်ရန် ပြင်ထားသော ခရီးစဉ်' : 'ခရီးစဉ် တစ်ခု လုပ်နေသည်',
            ),
            content: Text(
              ready
                  ? '${existing.routeName} ကို မစတင်ရသေးပါ။ ဖျက်ပြီး ဒီလမ်းကြောင်းကို ပြင်မလား။'
                  : '${existing.routeName} ကို အရင် ပြီးအောင်လုပ်မလား။',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('မလုပ်တော့ပါ'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(ready ? 'ဖျက်မည်' : 'ပြီးမည်'),
              ),
            ],
          ),
        );
        if (proceed != true) return;
        if (ready) {
          await FreeTripService.cancelHere(
            log: existing,
            store: JourneyStore(ongoing!.cityId),
          );
        } else {
          await FreeTripService.finishHere(
            log: existing,
            store: JourneyStore(ongoing!.cityId),
          );
        }
        if (!mounted) return;
      }
      final ordered = _orderedSelected;
      // The trip is filed under the city the traveller is actually
      // in (GPS authoritative), falling back to the first stop.
      final cityId = TripSession.authoritativeCityId(
        _current ?? ordered.first,
      );
      final store = JourneyStore(cityId);
      final routeJson = MapDirection.tripRouteJson(
        orderedStops: ordered,
        cityId: cityId,
        stamp: DateTime.now().microsecondsSinceEpoch,
        myanmar: _isMy,
      );
      final journey = await store.addCustomRoute(
        const UserJourney.empty(),
        routeJson,
      );
      final route = TravelRoute.fromLocalJson(
        journey.customRoutes.lastWhere(
          (raw) => raw['id'] == routeJson['id'],
          orElse: () => routeJson,
        ),
      );
      final log = await store.startTrip(
        routeId: route.id,
        routeName: route.name,
        mode: AppSettings.instance.lastMode,
      );
      await LiveTripTracker.instance.prepare(log, cityId: cityId);
      if (!mounted) return;
      _clearSelected();
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              TripTrackingPage(route: route, places: route.waypoints),
        ),
      );
      if (!mounted) return;
      setState(() {
        _journey = _store.load();
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _going = false);
    }
  }

  /// Recompute the direction route for the current selection.
  /// Road route via OSRM through current GPS (when known) then the
  /// stops nearest-first; offline/failure falls back to straight
  /// lines so the direction is still visible.
  Future<void> _refreshRoute() async {
    final seq = ++_routeSeq;
    if (_selected.length < 2) {
      setState(() {
        _routePoints = const [];
        _routeKm = null;
        _routing = false;
        _routeIsRoad = false;
      });
      return;
    }
    // Nearest-first needs the current position; fetch it silently
    // (no map move) the first time a route is drawn.
    if (_current == null) {
      try {
        final current = await _location.current();
        if (!mounted || seq != _routeSeq) return;
        TripSession.here = current;
        setState(() => _current = current);
      } catch (_) {
        // No GPS: order from the first selected point instead.
      }
    }
    if (!mounted || seq != _routeSeq) return;
    final waypoints = <LatLng>[
      ?_current,
      ..._orderedSelected,
    ];
    // Straight-line preview immediately, replaced by the road
    // route when OSRM answers.
    setState(() {
      _routePoints = waypoints;
      _routeKm = MapDirection.straightDistanceKm(waypoints);
      _routeIsRoad = false;
      _routing = true;
    });
    try {
      final response = await http
          .get(
            MapDirection.osrmUri(waypoints),
            headers: const {
              'User-Agent': 'com.baganpilgrimage.bagan_pilgrimage',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted || seq != _routeSeq) return;
      if (response.statusCode != 200) {
        throw Exception('route unavailable');
      }
      final parsed = OsrmRoute.parse(response.body);
      setState(() {
        _routePoints = parsed.points;
        _routeKm = parsed.distanceKm;
        _routeIsRoad = true;
        _routing = false;
      });
    } catch (_) {
      if (!mounted || seq != _routeSeq) return;
      // Keep the straight-line direction already on screen.
      setState(() => _routing = false);
    }
  }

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
              onLongPress: (tapPosition, point) => _toggleSelected(point),
              onMapReady: widget.followUser
                  ? () => unawaited(_goToMyLocation(silent: true))
                  : null,
              onMapEvent: (event) {
                final next = event.camera.rotation;
                if ((next - _rotation).abs() > 0.2) {
                  setState(() => _rotation = next);
                }
                _schedulePanReport(event.camera.center);
              },
            ),
            children: [
              MapBasemap.layer(satellite: _satellite),
              if (_routePoints.length >= 2)
                PolylineLayer(
                  polylines: [
                    // White casing under a Google-Maps-style blue line.
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 9,
                      color: Colors.white,
                    ),
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 6,
                      color: const Color(0xFF1A73E8),
                    ),
                  ],
                ),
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
                        onTap: () => _showPlaceDrawer(place),
                      ),
                    ),
                  // Sponsored business pins (gold, labelled) above
                  // the organic place pins.
                  for (final place in _businessPlaces)
                    if (place.hasLocation)
                      Marker(
                        point: LatLng(place.latitude!, place.longitude!),
                        width: 150,
                        height: 58,
                        alignment: Alignment.center,
                        rotate: true,
                        child: BusinessMapPin(
                          place: place,
                          onTap: () =>
                              showBusinessPlaceSheet(context, place),
                        ),
                      ),
                  // Numbered direction stops in visit order
                  // (nearest to current GPS first); tap to deselect.
                  for (final (index, point) in _orderedSelected.indexed)
                    Marker(
                      point: point,
                      width: 36,
                      height: 36,
                      child: GestureDetector(
                        onTap: () => _toggleSelected(point),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A73E8),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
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
          if (_selected.isNotEmpty)
            Positioned(
              left: 12,
              right: 72,
              bottom: 40,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.directions,
                        size: 20,
                        color: Color(0xFF1A73E8),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _selected.length < 2
                              ? (_isMy
                                    ? 'နေရာ ၁ ခု ရွေးထားသည် — နောက်တစ်နေရာ ကြာကြာနှိပ်ပါ'
                                    : '1 place selected — long-press another')
                              : '${_isMy ? 'နေရာ' : ''} ${_selected.length} ${_isMy ? 'ခု' : 'places'}'
                                    '${_routeKm == null ? '' : ' • ${_routeKm!.toStringAsFixed(1)} km'}'
                                    '${_routing ? ' …' : _routeIsRoad ? '' : (_isMy ? ' (မျဉ်းဖြောင့်)' : ' (straight line)')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      if (_routing)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 104,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: _going
                                  ? null
                                  : () => unawaited(_goTrip()),
                              icon: _going
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.directions, size: 18),
                              label: const Text('Go'),
                            ),
                            const SizedBox(height: 4),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 32),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: _going ? null : _clearSelected,
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                              ),
                              label: const Text('Delete'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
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
