import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';

class LiveMapPage extends StatefulWidget {
  const LiveMapPage({super.key});

  @override
  State<LiveMapPage> createState() => _LiveMapPageState();
}

class _LiveMapPageState extends State<LiveMapPage> {
  final _mapController = MapController();
  final _location = const LocationService();
  List<LiveSharePoint> _points = const [];
  Timer? _timer;
  String? _error;
  bool _friendsOnly = false;
  bool _mapReady = false;
  bool _locating = false;
  LatLng? _current;
  double _rotation = 0;

  @override
  void initState() {
    super.initState();
    _goToMyLocation();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 12), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _moveToCurrent() {
    final point = _current;
    if (!_mapReady || point == null) return;
    _mapController.move(point, 15);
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
      _moveToCurrent();
    } catch (error) {
      if (!mounted) return;
      setState(() => _locating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  void _resetNorth() {
    _mapController.rotate(0);
    setState(() => _rotation = 0);
  }

  Future<void> _load() async {
    try {
      final public = await ApiClient.instance.publicLive();
      var friends = <LiveSharePoint>[];
      if (AppSettings.instance.isLoggedIn) {
        try {
          friends = await ApiClient.instance.friendsLive();
        } catch (_) {}
      }
      final seen = <String>{};
      final merged = <LiveSharePoint>[];
      for (final item in [...friends, ...public]) {
        if (seen.add(item.sessionId)) merged.add(item);
      }
      if (!mounted) return;
      setState(() {
        _points = merged;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = [
      for (final item in _points)
        if (item.point != null)
          if (!_friendsOnly || !item.publicShare) item,
    ];
    final center = _current ?? TripSession.city.point;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live လမ်းကြောင်း'),
        actions: [
          IconButton(
            tooltip: _friendsOnly ? 'လူထု Live' : 'သူငယ်ချင်း Live',
            onPressed: () => setState(() => _friendsOnly = !_friendsOnly),
            icon: Icon(_friendsOnly ? Icons.group : Icons.public),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_error != null)
            Material(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_error!),
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 15,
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
                    MapBasemap.layer(satellite: false),
                    MarkerLayer(
                      markers: [
                        if (_current != null)
                          Marker(
                            point: _current!,
                            width: 44,
                            height: 44,
                            child: const Icon(
                              Icons.my_location,
                              color: Brand.terracotta,
                              size: 28,
                            ),
                          ),
                        for (final item in visible)
                          Marker(
                            point: item.point!,
                            width: 48,
                            height: 48,
                            child: Tooltip(
                              message:
                                  '${item.user.displayName}  ·  ${item.title}',
                              child: CircleAvatar(
                                backgroundColor: item.publicShare
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.tertiary,
                                child: const Icon(
                                  Icons.near_me,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  right: 12,
                  bottom: 16,
                  child: Column(
                    children: [
                      CompassButton(
                        rotation: _rotation,
                        onPressed: _resetNorth,
                      ),
                      const SizedBox(height: 12),
                      FloatingActionButton.small(
                        heroTag: 'live-map-gps',
                        tooltip: 'လက်ရှိတည်နေရာ',
                        onPressed: _locating ? null : _goToMyLocation,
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
              ],
            ),
          ),
          SizedBox(
            height: 88,
            child: visible.isEmpty
                ? const Center(child: Text('Live ခရီးစဉ် မရှိသေးပါ။'))
                : ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.all(12),
                    children: [
                      for (final item in visible)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            avatar: Icon(
                              item.publicShare ? Icons.public : Icons.lock,
                              size: 16,
                            ),
                            label: Text(item.user.displayName),
                            onSelected: (_) {},
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
