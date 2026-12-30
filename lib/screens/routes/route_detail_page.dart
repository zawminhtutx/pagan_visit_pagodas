import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_logs_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/widgets/map/pagoda_map_pin.dart';

class RouteDetailPage extends StatefulWidget {
  const RouteDetailPage({
    super.key,
    required this.route,
    required this.places,
    this.catalog = false,
  });
  final TravelRoute route;
  final List<Pagoda> places;
  final bool catalog;

  @override
  State<RouteDetailPage> createState() => _RouteDetailPageState();
}

class _RouteDetailPageState extends State<RouteDetailPage> {
  final _store = JourneyStore();
  final _location = const LocationService();
  final _mapController = MapController();
  UserJourney? _journey;
  late List<Pagoda> _places = widget.places;
  bool _optimizing = false;
  bool _satellite = false;
  bool _mapReady = false;
  bool _mapFullscreen = false;
  double _rotation = 0;
  LatLng? _current;
  bool _locating = false;

  bool _isUserRoute(UserJourney journey) =>
      !widget.catalog ||
      journey.isRouteSaved(widget.route.id) ||
      journey.customRoutes.any((route) => route['id'] == widget.route.id);

  @override
  void initState() {
    super.initState();
    _store.load().then((journey) async {
      if (!mounted) return;
      final byId = {for (final place in widget.places) place.id: place};
      final ordered = [
        for (final id in journey.placeOrderFor(
          widget.route.id,
          widget.places.map((place) => place.id),
        ))
          ?byId[id],
      ];
      setState(() {
        _journey = journey;
        if (ordered.isNotEmpty) _places = ordered;
      });
      if (_isUserRoute(journey)) {
        await _optimizeFromLocation();
      }
    });
  }

  Future<void> _optimizeFromLocation() async {
    if (_optimizing) return;
    setState(() => _optimizing = true);
    final origin = await _location.currentOrNull();
    if (!mounted) return;
    final journey = _journey;
    final visited = [
      for (final place in _places)
        if (journey?.isVisited(place.id) == true) place,
    ];
    final remaining = [
      for (final place in _places)
        if (journey?.isVisited(place.id) != true) place,
    ];
    final start = origin ?? visited.lastOrNull?.point;
    final orderedRemaining = RouteOrder.arrange(
      remaining,
      pointOf: (place) => place.point,
      start: start,
    );
    final ordered = [...visited, ...orderedRemaining];
    UserJourney? updated = journey;
    if (journey != null) {
      updated = await _store.savePlaceOrder(
        journey,
        widget.route.id,
        [for (final place in ordered) place.id],
      );
    }
    if (!mounted) return;
    setState(() {
      _places = ordered;
      _journey = updated ?? journey;
      _optimizing = false;
    });
  }

  Future<void> _saveRoute() async {
    final current = _journey;
    if (current == null) return;
    final updated = await _store.saveRoute(current, widget.route.id);
    if (mounted) setState(() => _journey = updated);
    await _optimizeFromLocation();
  }

  Future<void> _toggleActive() async {
    final current = _journey;
    if (current == null) return;
    var next = current;
    if (widget.catalog && !current.isRouteSaved(widget.route.id)) {
      next = await _store.saveRoute(current, widget.route.id);
    }
    next = await _store.setActiveRoute(
      next,
      next.isActiveRoute(widget.route.id) ? null : widget.route.id,
    );
    if (!mounted) return;
    setState(() => _journey = next);
    final watching = next.isActiveRoute(widget.route.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          watching
              ? 'ဤခရီးစဉ်ကို မြေပုံ tab တွင် စောင့်ကြည့်နေပါသည်။ တိုးတက်မှုကို အပေါ်ကတ်တွင် ပြမည်။'
              : 'စောင့်ကြည့်မှု ရပ်လိုက်ပါပြီ။',
        ),
      ),
    );
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    final max = MapBasemap.maxZoomFor(_satellite);
    final next = (camera.zoom + delta).clamp(5.0, max);
    _mapController.move(camera.center, next);
  }

  void _toggleMapFullscreen() {
    setState(() => _mapFullscreen = !_mapFullscreen);
  }

  void _resetNorth() {
    if (!_mapReady) return;
    _mapController.rotate(0);
    setState(() => _rotation = 0);
  }

  Future<void> _goToMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final current = await _location.current();
      if (!mounted) return;
      setState(() {
        _current = current;
        _locating = false;
      });
      if (_mapReady) _mapController.move(current, 16);
    } catch (error) {
      if (!mounted) return;
      setState(() => _locating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _startTravel() async {
    var journey = _journey;
    if (journey == null) return;
    // Only one ongoing trip at a time, across all cities and including
    // a trip started from the user's current location.
    final ongoing = (await JourneyStore.loadApp()).openTripRef;
    if (!mounted) return;
    final existing = ongoing?.log;
    if (existing != null &&
        existing.routeId == widget.route.id &&
        ongoing!.cityId == _store.cityId) {
      await LiveTripTracker.instance.attach(existing, cityId: _store.cityId);
    } else {
      if (existing != null) {
        // A prepared (ready) trip has not started: it cannot be
        // finished, only discarded. A running trip is finished.
        final ready = existing.isReady;
        final finishPrevious = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              ready ? 'စတင်ရန် ပြင်ထားသော ခရီးစဉ်' : 'ခရီးစဉ် တစ်ခု လုပ်နေသည်',
            ),
            content: Text(
              ready
                  ? '${existing.routeName} ကို မစတင်ရသေးပါ။ ဖျက်ပြီး ဒီခရီးစဉ်ကို ပြင်မလား။'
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
        if (finishPrevious != true) return;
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
      }
      if (!mounted) return;
      final log = await _store.startTrip(
        routeId: widget.route.id,
        routeName: widget.route.name,
        mode: AppSettings.instance.lastMode,
      );
      await LiveTripTracker.instance.prepare(log, cityId: _store.cityId);
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            TripTrackingPage(route: widget.route, places: _places),
      ),
    );
    final refreshed = await _store.load();
    if (mounted) setState(() => _journey = refreshed);
  }

  Future<void> _toggleVisited(String placeId) async {
    final current = _journey;
    if (current == null) return;
    final updated = await _store.toggleVisited(current, placeId);
    if (mounted) setState(() => _journey = updated);
  }

  Widget _routeMap(List<Pagoda> mapped) {
    final points = [for (final place in mapped) place.point!];
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            maxZoom: MapBasemap.maxZoomFor(_satellite),
            minZoom: 5,
            onMapReady: () => _mapReady = true,
            onMapEvent: (event) {
              final next = event.camera.rotation;
              if ((next - _rotation).abs() > 0.2) {
                setState(() => _rotation = next);
              }
            },
            interactionOptions: const InteractionOptions(
              flags:
                  InteractiveFlag.pinchZoom |
                  InteractiveFlag.doubleTapZoom |
                  InteractiveFlag.scrollWheelZoom |
                  InteractiveFlag.drag |
                  InteractiveFlag.pinchMove |
                  InteractiveFlag.rotate,
            ),
            initialCameraFit: CameraFit.coordinates(
              coordinates: points,
              padding: const EdgeInsets.all(36),
              maxZoom: MapBasemap.maxZoomFor(_satellite),
            ),
          ),
          children: [
            MapBasemap.layer(satellite: _satellite),
            if (points.length > 1)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: points,
                    strokeWidth: 3,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                for (var i = 0; i < mapped.length; i++)
                  Marker(
                    point: mapped[i].point!,
                    width: 128,
                    height: 24,
                    alignment: Alignment.center,
                    rotate: true,
                    child: PagodaMapPin(
                      name: '${i + 1}. ${mapped[i].mmName}',
                      icon: mapped[i].kind.icon,
                      color: mapped[i].kind.color,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PlaceDetailPage(place: mapped[i]),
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
        Positioned.fill(
          child: SafeArea(
            child: Stack(
              children: [
                Positioned(
                  left: 8,
                  top: 8,
                  child: MapZoomButtons(
                    onZoomIn: () => _zoomBy(1),
                    onZoomOut: () => _zoomBy(-1),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Column(
                    children: [
                      SatelliteToggleButton(
                        satellite: _satellite,
                        heroTag: 'route-satellite',
                        onPressed: () {
                          final next = !_satellite;
                          setState(() => _satellite = next);
                          if (_mapReady) {
                            MapBasemap.clampZoom(
                              _mapController,
                              satellite: next,
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      FullscreenMapButton(
                        fullscreen: _mapFullscreen,
                        onPressed: _toggleMapFullscreen,
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 32,
                  child: Column(
                    children: [
                      CompassButton(
                        rotation: _rotation,
                        onPressed: _resetNorth,
                      ),
                      const SizedBox(height: 8),
                      FloatingActionButton.small(
                        heroTag: 'route-my-location',
                        tooltip: 'လက်ရှိတည်နေရာ',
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
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final mapped = _places.where((place) => place.hasLocation).toList();
    final journey = _journey;
    final progress = journey?.progressFor(_places.map((place) => place.id));
    final nextStop = journey == null
        ? null
        : _places.where((place) => !journey.isVisited(place.id)).firstOrNull;
    final owned = journey != null && _isUserRoute(journey);
    final details = ListView.separated(
      itemCount: _places.length + 2,
      separatorBuilder: (_, index) =>
          index < 2 ? const SizedBox.shrink() : const Divider(height: 1),
      itemBuilder: (context, index) {
          if (index == 0) {
            if (progress == null) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: LinearProgressIndicator(),
              );
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('တိုးတက်မှု ${progress.label}'),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: progress.fraction),
                  if (nextStop != null) ...[
                    const SizedBox(height: 8),
                    Text('နောက်တစ်ဆင့် — ${nextStop.mmName}'),
                  ] else if (progress.isComplete)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('ဤခရီးစဉ်ကို ပြီးဆုံးပါပြီ။'),
                    ),
                  if (owned) ...[
                    const SizedBox(height: 8),
                    Text(
                      _optimizing
                          ? 'အနီးဆုံးလမ်းကြောင်း စီနေသည်...'
                          : 'ရောက်ပြီးသောနေရာကို ရှေ့မှာထားပြီး ကျန်တာကို အနီးဆုံးအစဉ်အတိုင်း စီထားသည်။',
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.catalog &&
                          journey != null &&
                          !journey.isRouteSaved(widget.route.id))
                        FilledButton.tonal(
                          onPressed: _saveRoute,
                          child: const Text('ဤခရီးစဉ်ကို ရွေးမည်'),
                        ),
                      if (owned)
                        FilledButton.tonal(
                          onPressed: _optimizing ? null : _optimizeFromLocation,
                          child: const Text('အနီးဆုံးအစီအစဉ်'),
                        ),
                      FilledButton.icon(
                        onPressed: _startTravel,
                        icon: Icon(
                          journey?.openTrip?.routeId == widget.route.id
                              ? Icons.play_arrow
                              : Icons.directions,
                        ),
                        label: Text(
                          journey?.openTrip?.routeId == widget.route.id
                              ? 'ခရီးဆက်ရန်'
                              : 'ခရီးထွက်မည်',
                        ),
                      ),
                      FilledButton.tonal(
                        onPressed: _toggleActive,
                        child: Text(
                          journey?.isActiveRoute(widget.route.id) == true
                              ? 'စောင့်ကြည့်မှု ရပ်မည်'
                              : 'မြေပုံတွင် စောင့်ကြည့်မည်',
                        ),
                      ),
                      if ((journey?.tripsFor(widget.route.id).isNotEmpty ??
                          false))
                        OutlinedButton(
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => TripLogsPage(
                                  data: BaganData(
                                    places: widget.places,
                                    routes: [widget.route],
                                  ),
                                  routeId: widget.route.id,
                                ),
                              ),
                            );
                            final refreshed = await _store.load();
                            if (mounted) setState(() => _journey = refreshed);
                          },
                          child: const Text('ခရီးမှတ်တမ်း'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }
          if (index == 1) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(widget.route.description),
            );
          }
          final placeIndex = index - 2;
          final place = _places[placeIndex];
          final visited = journey?.isVisited(place.id) == true;
          final hop = placeIndex == 0
              ? null
              : LocationService.formatDistance(
                  RouteOrder.hopMeters(
                    _places[placeIndex - 1],
                    place,
                    (item) => item.point,
                  ),
                );
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: visited
                  ? Theme.of(context).colorScheme.primary
                  : null,
              foregroundColor: visited
                  ? Theme.of(context).colorScheme.onPrimary
                  : null,
              child: visited
                  ? const Icon(Icons.check, size: 18)
                  : Text('${placeIndex + 1}'),
            ),
            title: Text(place.mmName),
            subtitle: Text(
              [
                place.engName,
                if (hop != null && hop.isNotEmpty) 'ယခင်နေရာမှ $hop',
              ].where((text) => text.isNotEmpty).join('  •  '),
            ),
            trailing: IconButton(
              tooltip: visited ? 'ရောက်ပြီးမှု ဖျက်ရန်' : 'ရောက်ပြီးဟု မှတ်မည်',
              icon: Icon(
                visited ? Icons.check_circle : Icons.check_circle_outline,
              ),
              onPressed: () => _toggleVisited(place.id),
            ),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PlaceDetailPage(place: place),
                ),
              );
              final refreshed = await _store.load();
              if (mounted) setState(() => _journey = refreshed);
            },
          );
        },
      );
    return PopScope(
      canPop: !_mapFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _mapFullscreen) {
          setState(() => _mapFullscreen = false);
        }
      },
      child: Scaffold(
        appBar: _mapFullscreen ? null : AppBar(title: Text(widget.route.name)),
        body: mapped.isEmpty
            ? details
            : LayoutBuilder(
                builder: (context, constraints) {
                  final mapHeight = _mapFullscreen
                      ? constraints.maxHeight
                      : 260.0;
                  return Column(
                    children: [
                      SizedBox(height: mapHeight, child: _routeMap(mapped)),
                      if (!_mapFullscreen) Expanded(child: details),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
