import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';

class NavigationRoutePage extends StatefulWidget {
  const NavigationRoutePage({super.key, required this.destination});
  final Pagoda destination;

  @override
  State<NavigationRoutePage> createState() => _NavigationRoutePageState();
}

class _NavigationRoutePageState extends State<NavigationRoutePage> {
  final _mapController = MapController();
  final _location = const LocationService();
  List<LatLng>? _points;
  LatLng? _current;
  String? _error;
  double? _distanceKm;
  bool _satellite = false;
  double _rotation = 0;

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  Future<void> _loadRoute() async {
    setState(() {
      _error = null;
      _points = null;
    });
    try {
      final current = await _location.current();
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/${current.longitude},${current.latitude};${widget.destination.longitude},${widget.destination.latitude}?overview=full&geometries=geojson',
      );
      final response = await http
          .get(
            uri,
            headers: const {
              'User-Agent': 'com.baganpilgrimage.bagan_pilgrimage',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw Exception('Route service မရရှိသေးပါ။');
      }
      final parsed = OsrmRoute.parse(response.body);
      if (!mounted) return;
      setState(() {
        _current = current;
        _points = parsed.points;
        _distanceKm = parsed.distanceKm;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _points == null || _points!.isEmpty) return;
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints([
              ..._points!,
              current,
              LatLng(
                widget.destination.latitude!,
                widget.destination.longitude!,
              ),
            ]),
            padding: const EdgeInsets.all(48),
          ),
        );
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final destination = LatLng(
      widget.destination.latitude!,
      widget.destination.longitude!,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.directionsToTitle(widget.destination.mmName)),
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadRoute,
                      child: const Text('ထပ်ကြိုးစားရန်'),
                    ),
                  ],
                ),
              ),
            )
          : _points == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _current ?? destination,
                    initialZoom: 13,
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
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: _points!,
                          strokeWidth: 5,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _current!,
                          width: 44,
                          height: 44,
                          child: const Icon(
                            Icons.my_location,
                            color: Colors.blue,
                            size: 34,
                          ),
                        ),
                        Marker(
                          point: destination,
                          width: 44,
                          height: 44,
                          child: Icon(
                            widget.destination.kind.icon,
                            color: widget.destination.kind.color,
                            size: 34,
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
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        '${widget.destination.mmName}  •  ${_distanceKm!.toStringAsFixed(1)} km',
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 40,
                  child: MapControlsColumn(
                    satellite: _satellite,
                    heroPrefix: 'nav',
                    rotation: _rotation,
                    onSatelliteToggle: () {
                      final next = !_satellite;
                      setState(() => _satellite = next);
                      MapBasemap.clampZoom(_mapController, satellite: next);
                    },
                    onCompass: () {
                      _mapController.rotate(0);
                      setState(() => _rotation = 0);
                    },
                    onMyLocation: () {
                      final current = _current;
                      if (current != null) {
                        _mapController.move(current, 15);
                      }
                    },
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: MapAttribution(satellite: _satellite),
                ),
              ],
            ),
    );
  }
}
