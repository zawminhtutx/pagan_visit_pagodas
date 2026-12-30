import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';

class AddCustomCityPage extends StatefulWidget {
  const AddCustomCityPage({
    super.key,
    this.existing,
    this.countryId = TravelCountry.defaultCountryId,
  });
  final TripCity? existing;

  /// Country the new custom city belongs to (selected in the picker).
  final String countryId;

  @override
  State<AddCustomCityPage> createState() => _AddCustomCityPageState();
}

class _AddCustomCityPageState extends State<AddCustomCityPage> {
  static const _myanmarCenter = LatLng(19.75, 96.15);

  final _mm = TextEditingController();
  final _en = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _mapController = MapController();
  final _location = const LocationService();
  late LatLng _point;
  bool _mapReady = false;
  bool _locating = false;
  bool _satellite = false;
  double _rotation = 0;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _mm.text = existing.mmName;
      _en.text = existing.engName;
      _point = existing.point;
      _locating = false;
      _lat.text = existing.latitude.toStringAsFixed(6);
      _lng.text = existing.longitude.toStringAsFixed(6);
    } else {
      _point = _myanmarCenter;
      _locating = true;
      _fillFromGps();
    }
  }

  @override
  void dispose() {
    _mm.dispose();
    _en.dispose();
    _lat.dispose();
    _lng.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _fillFromGps() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final current = await _location.current();
      if (!mounted) return;
      _applyPoint(current, fillFields: true, moveMap: true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationError = error.toString().replaceFirst('Exception: ', '');
      });
      _moveMap(_point);
    }
  }

  void _applyPoint(
    LatLng point, {
    required bool fillFields,
    required bool moveMap,
  }) {
    setState(() {
      _point = point;
      _locating = false;
      _locationError = null;
      if (fillFields) {
        _lat.text = point.latitude.toStringAsFixed(6);
        _lng.text = point.longitude.toStringAsFixed(6);
      }
    });
    if (moveMap) _moveMap(point);
  }

  void _moveMap(LatLng point) {
    if (!_mapReady) return;
    _mapController.move(point, 12);
  }

  void _onCoordTyped() {
    final latitude = double.tryParse(_lat.text.trim());
    final longitude = double.tryParse(_lng.text.trim());
    if (latitude == null || longitude == null) return;
    _applyPoint(
      LatLng(latitude, longitude),
      fillFields: false,
      moveMap: true,
    );
  }

  Future<void> _save() async {
    final name = _mm.text.trim();
    final latitude = double.tryParse(_lat.text.trim());
    final longitude = double.tryParse(_lng.text.trim());
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.enterCityName)));
      return;
    }
    if (latitude == null || longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.pickLocationOnMap)),
      );
      return;
    }
    final payload = <String, dynamic>{
      'id': widget.existing?.id ??
          'local-city-${DateTime.now().microsecondsSinceEpoch}',
      'mmName': name,
      'engName': _en.text.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'countryId': widget.existing?.countryId ?? widget.countryId,
    };
    final city = widget.existing == null
        ? await JourneyStore.addCustomCity(payload)
        : await JourneyStore.updateCustomCity(payload);
    if (!mounted || city == null) return;
    Navigator.of(context).pop(city);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? context.l10n.addCity : context.l10n.editCity),
        actions: [
          TextButton(onPressed: _save, child: Text(context.l10n.save)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          TextField(
            controller: _mm,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: context.l10n.cityNameLabel,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _en,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: context.l10n.englishNameLabel,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _lat,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            onChanged: (_) => _onCoordTyped(),
            decoration: InputDecoration(
              labelText: context.l10n.latitudeLabel,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _lng,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            onChanged: (_) => _onCoordTyped(),
            decoration: InputDecoration(
              labelText: context.l10n.longitudeLabel,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 240,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _point,
                      initialZoom: 6.5,
                      maxZoom: MapBasemap.maxZoomFor(_satellite),
                      onMapEvent: (event) {
                        final next = event.camera.rotation;
                        if ((next - _rotation).abs() > 0.2) {
                          setState(() => _rotation = next);
                        }
                      },
                      onMapReady: () {
                        _mapReady = true;
                        _moveMap(_point);
                      },
                      onTap: (_, point) =>
                          _applyPoint(point, fillFields: true, moveMap: true),
                    ),
                    children: [
                      MapBasemap.layer(satellite: _satellite),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _point,
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.location_city,
                              color: Theme.of(context).colorScheme.primary,
                              size: 36,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: MapControlsColumn(
                      satellite: _satellite,
                      heroPrefix: 'add-city',
                      rotation: _rotation,
                      locating: _locating,
                      onSatelliteToggle: () {
                        final next = !_satellite;
                        setState(() => _satellite = next);
                        MapBasemap.clampZoom(
                          _mapController,
                          satellite: next,
                        );
                      },
                      onCompass: () {
                        _mapController.rotate(0);
                        setState(() => _rotation = 0);
                      },
                      onMyLocation: _fillFromGps,
                    ),
                  ),
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: MapAttribution(satellite: _satellite),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_locationError != null)
            Text(
              _locationError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          OutlinedButton.icon(
            onPressed: _locating ? null : _fillFromGps,
            icon: _locating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: Text(context.l10n.useCurrentLocation),
          ),
          const SizedBox(height: 8),
          Text(context.l10n.pickCityCenterHint),
        ],
      ),
    );
  }
}
