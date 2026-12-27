import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';

/// "Ready" state before a free trip starts: the live map centred on the
/// user's current location, with a Start button. Nothing is recorded and
/// no trip exists until Start is tapped; leaving this screen creates
/// nothing. Tapping Start begins the trip from here (GPS track, ongoing
/// card, manual finish) and replaces this screen with the tracking map.
class StartTripMapPage extends StatefulWidget {
  const StartTripMapPage({super.key, required this.data});

  final BaganData data;

  @override
  State<StartTripMapPage> createState() => _StartTripMapPageState();
}

class _StartTripMapPageState extends State<StartTripMapPage> {
  final _mapController = MapController();
  final _store = JourneyStore();
  LatLng? _current;
  String _placeName = '';
  bool _locating = true;
  bool _mapReady = false;
  bool _starting = false;
  bool _satellite = false;
  double _rotation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_locate());
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  /// Best-effort fix: permission denied / GPS off still opens the map
  /// (centred on the selected city) and Start still works, exactly as
  /// starting did before this screen existed.
  Future<void> _locate() async {
    final point = await FreeTripService.currentPointOrNull();
    if (!mounted) return;
    setState(() {
      _current = point;
      _locating = false;
    });
    _moveToCurrent();
    final placeName = await FreeTripService.placeNameFor(point);
    if (!mounted || placeName.isEmpty) return;
    setState(() => _placeName = placeName);
  }

  void _moveToCurrent() {
    final point = _current;
    if (!_mapReady || point == null) return;
    _mapController.move(point, 15);
  }

  void _resetNorth() {
    _mapController.rotate(0);
    setState(() => _rotation = 0);
  }

  void _toggleSatellite() {
    final next = !_satellite;
    setState(() => _satellite = next);
    MapBasemap.clampZoom(_mapController, satellite: next);
  }

  List<Pagoda> _placesFor(TravelRoute route, UserJourney journey) {
    final extras = journey.customPlaces.map(Pagoda.fromLocalJson).toList();
    return widget.data.uniquePlaces(route.placeIds, extra: extras);
  }

  TravelRoute _routeOf(TripLog log, UserJourney journey) {
    for (final route in widget.data.routes) {
      if (route.id == log.routeId) return route;
    }
    for (final raw in journey.customRoutes) {
      final route = TravelRoute.fromLocalJson(raw);
      if (route.id == log.routeId) return route;
    }
    return TravelRoute(
      id: log.routeId,
      name: log.routeName,
      description: '',
      placeIds: const [],
    );
  }

  /// The trip begins here, and only here: create it from the current
  /// location with a default title (private), then hand over to the
  /// tracking map with its pause/finish controls.
  Future<void> _start() async {
    if (_starting) return;
    final l10n = context.l10n;
    setState(() => _starting = true);
    final point = _current ?? await FreeTripService.currentPointOrNull();
    var placeName = _placeName;
    if (placeName.isEmpty) {
      placeName = await FreeTripService.placeNameFor(point);
    }
    if (placeName.isEmpty && TripSession.hasCity) {
      final city = TripSession.city;
      placeName = AppSettings.instance.localeCode == 'en'
          ? city.engName
          : city.mmName;
    }
    final date = FreeTripService.dateLabel(DateTime.now());
    final title = placeName.isEmpty
        ? l10n.defaultFreeTripTitleNoPlace(date)
        : l10n.defaultFreeTripTitle(placeName, date);
    try {
      final log = await FreeTripService.startHere(
        store: _store,
        title: title,
        startPoint: point,
        startPlaceName: placeName,
        visibility: PostVisibility.private.apiValue,
      );
      final app = await JourneyStore.loadApp();
      if (!mounted) return;
      final journey = app.journeyFor(_store.cityId);
      final route = _routeOf(log, journey);
      await LiveTripTracker.instance.attach(log, cityId: _store.cityId);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => TripTrackingPage(
            route: route,
            places: _placesFor(route, journey),
          ),
        ),
      );
    } on StateError {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.tripAlreadyOngoing)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  String get _locationLabel {
    final l10n = context.l10n;
    if (_locating) return l10n.locating;
    if (_current == null) return l10n.tripNoGpsHint;
    if (_placeName.isNotEmpty) return _placeName;
    return '${_current!.latitude.toStringAsFixed(4)}, '
        '${_current!.longitude.toStringAsFixed(4)}';
  }

  Widget _readyCard() {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Brand.gold, Brand.terracotta],
                  ),
                ),
                child: const Icon(
                  Icons.route_rounded,
                  color: Brand.cream,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tripReadyTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.tripReadyHint,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Brand.cream,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  _current == null && !_locating
                      ? Icons.location_off_outlined
                      : Icons.my_location_rounded,
                  color: Brand.terracotta,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _locationLabel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF3E2A20),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_locating)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              onPressed: _starting ? null : _start,
              icon: _starting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Brand.cream,
                      ),
                    )
                  : const Icon(Icons.play_arrow_rounded, size: 26),
              label: Text(
                l10n.startTripNow,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                foregroundColor: Brand.cream,
                disabledBackgroundColor: Brand.terracotta.withValues(
                  alpha: 0.6,
                ),
                disabledForegroundColor: Brand.cream,
                elevation: 3,
                shadowColor: Brand.terracotta.withValues(alpha: 0.45),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final center = _current ?? TripSession.city.point;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.startTripFromHere)),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: 15,
              maxZoom: MapBasemap.maxZoomFor(_satellite),
              onMapReady: () {
                _mapReady = true;
                _moveToCurrent();
              },
              onMapEvent: (event) {
                final next = event.camera.rotation;
                if ((next - _rotation).abs() > 0.2) {
                  setState(() => _rotation = next);
                }
              },
            ),
            children: [
              MapBasemap.layer(satellite: _satellite),
              if (_current != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _current!,
                      width: 56,
                      height: 56,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Brand.terracotta.withValues(alpha: 0.18),
                            ),
                          ),
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Brand.terracotta,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Positioned(
            right: 12,
            top: 16,
            child: Column(
              children: [
                SatelliteToggleButton(
                  satellite: _satellite,
                  heroTag: 'start-trip-satellite',
                  onPressed: _toggleSatellite,
                ),
                const SizedBox(height: 12),
                CompassButton(rotation: _rotation, onPressed: _resetNorth),
                const SizedBox(height: 12),
                FloatingActionButton.small(
                  heroTag: 'start-trip-gps',
                  tooltip: context.l10n.currentLocationLabel,
                  onPressed: _locating
                      ? null
                      : () {
                          if (_current != null) {
                            _moveToCurrent();
                          } else {
                            setState(() => _locating = true);
                            unawaited(_locate());
                          }
                        },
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
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(top: false, child: _readyCard()),
          ),
        ],
      ),
    );
  }
}
