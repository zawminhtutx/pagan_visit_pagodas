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

/// Start Trip live (ready) map: tapping the floating '+' button on
/// the Trips screen opens this screen first — a live map centred on
/// the user's current location with a Start button. The trip does
/// NOT start yet and no trip record is created; going back leaves
/// nothing behind. Only tapping Start here begins recording (with
/// defaults: private, last-used transport type, live share off,
/// default title) and hands over to live tracking. There is no
/// settings dialog/sheet — settings stay editable during the trip
/// from the tracking screen and after it from the trip detail/post.
///
/// Current GPS location is authoritative, whichever city is
/// selected for browsing; with no fix (GPS denied/off) the map
/// centres on the selected city and Start still works.
class StartTripMapPage extends StatefulWidget {
  const StartTripMapPage({super.key, required this.data});

  final BaganData data;

  @override
  State<StartTripMapPage> createState() => _StartTripMapPageState();
}

class _StartTripMapPageState extends State<StartTripMapPage> {
  final _mapController = MapController();
  LatLng? _current = TripSession.here;
  bool _locating = true;
  bool _starting = false;
  bool _satellite = false;
  double _rotation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_locate());
  }

  Future<void> _locate() async {
    final point = await FreeTripService.currentPointOrNull();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (point != null) {
        _current = point;
        TripSession.here = point;
      }
    });
    if (point != null) _mapController.move(point, 15);
  }

  List<Pagoda> _placesFor(TravelRoute route, UserJourney journey) {
    final extras = journey.placeExtras;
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

  /// The trip starts only here, when Start is tapped on the ready
  /// map — never on opening this screen.
  Future<void> _start() async {
    if (_starting) return;
    final l10n = context.l10n;
    setState(() => _starting = true);
    try {
      final started = await FreeTripService.startDirectly(
        titleFor: (placeName, date) => placeName.isEmpty
            ? l10n.defaultFreeTripTitleNoPlace(date)
            : l10n.defaultFreeTripTitle(placeName, date),
      );
      final app = await JourneyStore.loadApp();
      if (!mounted) return;
      final journey = app.journeyFor(started.cityId);
      final route = _routeOf(started.log, journey);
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
      Navigator.of(context).pop();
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final center = _current ?? TripSession.city.point;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.startTripFromHere)),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: _current == null ? 12 : 15,
              maxZoom: MapBasemap.maxZoomFor(_satellite),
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
                      width: 44,
                      height: 44,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Brand.terracotta,
                          border: Border.all(color: Brand.cream, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.my_location_rounded,
                          color: Brand.cream,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (_locating)
            Positioned(
              top: 16,
              left: 0,
              right: 0,
              child: Center(
                child: Chip(
                  avatar: const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  label: Text(l10n.locating),
                ),
              ),
            ),
          Positioned(
            right: 16,
            bottom: 104,
            child: MapControlsColumn(
              satellite: _satellite,
              heroPrefix: 'start-trip',
              rotation: _rotation,
              locating: _locating,
              onSatelliteToggle: () {
                final next = !_satellite;
                setState(() => _satellite = next);
                MapBasemap.clampZoom(_mapController, satellite: next);
              },
              onCompass: () {
                _mapController.rotate(0);
                setState(() => _rotation = 0);
              },
              onMyLocation: () => unawaited(_locate()),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 104,
            child: MapAttribution(satellite: _satellite),
          ),
          // Map + Start only — no settings dialog/sheet, and no
          // helper/suggestion text under the Start button.
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: SizedBox(
              height: 58,
              child: FilledButton.icon(
                onPressed: _starting ? null : () => unawaited(_start()),
                icon: _starting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Brand.cream,
                        ),
                      )
                    : const Icon(Icons.play_arrow_rounded, size: 28),
                label: const Text(
                  'Start',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.terracotta,
                  foregroundColor: Brand.cream,
                  elevation: 4,
                  shadowColor: Colors.black.withValues(alpha: 0.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
