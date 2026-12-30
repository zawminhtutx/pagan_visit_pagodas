import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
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
  bool _satellite = false;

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

  bool _isSelf(LiveSharePoint item) =>
      item.user.id.isNotEmpty &&
      item.user.id == AppSettings.instance.authUserId;

  /// Named live marker: avatar (photo or initial) with a name label
  /// chip under it, so everyone on the same trip/route is
  /// identifiable at a glance. Self is gold-ringed and labelled
  /// "You"; friends are terracotta, other public sharers gold.
  Widget _namedMarker({
    required String name,
    required String initial,
    String avatarUrl = '',
    required bool isSelf,
    required bool publicShare,
  }) {
    final ring = isSelf
        ? Brand.gold
        : publicShare
        ? const Color(0xFFB8542F)
        : Brand.terracotta;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ring, width: isSelf ? 3.5 : 2.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.30),
                blurRadius: 7,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: CircleAvatar(
            radius: 19,
            backgroundColor: Brand.cream,
            backgroundImage: avatarUrl.isEmpty
                ? null
                : NetworkImage(avatarUrl),
            child: avatarUrl.isEmpty
                ? Text(
                    initial,
                    style: const TextStyle(
                      color: Brand.terracotta,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          constraints: const BoxConstraints(maxWidth: 118),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: isSelf ? Brand.terracotta : Brand.cream,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelf ? Brand.gold : Brand.gold.withValues(alpha: 0.7),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelf ? Brand.cream : const Color(0xFF3E2A20),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
        ),
      ],
    );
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
        title: Text(context.l10n.liveRouteTitle),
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
                    MarkerLayer(
                      markers: [
                        // Own position, named — skipped when own live
                        // session is already shown as a named marker.
                        if (_current != null &&
                            !visible.any(_isSelf))
                          Marker(
                            point: _current!,
                            width: 124,
                            height: 76,
                            alignment: Alignment.topCenter,
                            child: _namedMarker(
                              name: AppSettings.instance.authName.isEmpty
                                  ? context.l10n.liveMapYou
                                  : '${context.l10n.liveMapYou} · ${AppSettings.instance.authName}',
                              initial: AppSettings.instance.authName.isEmpty
                                  ? '•'
                                  : AppSettings
                                        .instance
                                        .authName
                                        .characters
                                        .first,
                              isSelf: true,
                              publicShare: false,
                            ),
                          ),
                        for (final item in visible)
                          Marker(
                            point: item.point!,
                            width: 124,
                            height: 76,
                            alignment: Alignment.topCenter,
                            child: Tooltip(
                              message:
                                  '${item.user.displayName}  ·  ${item.title}',
                              child: _namedMarker(
                                name: _isSelf(item)
                                    ? '${context.l10n.liveMapYou} · ${item.user.displayName}'
                                    : item.user.displayName,
                                initial: item.user.initial,
                                avatarUrl: item.user.avatarUrl,
                                isSelf: _isSelf(item),
                                publicShare: item.publicShare,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: MapAttribution(satellite: _satellite),
                ),
                Positioned(
                  right: 12,
                  bottom: 16,
                  child: Column(
                    children: [
                      SatelliteToggleButton(
                        satellite: _satellite,
                        heroTag: 'live-map-satellite',
                        onPressed: () {
                          final next = !_satellite;
                          setState(() => _satellite = next);
                          MapBasemap.clampZoom(
                            _mapController,
                            satellite: next,
                          );
                        },
                      ),
                      const SizedBox(height: 12),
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
                            avatar: CircleAvatar(
                              backgroundColor: _isSelf(item)
                                  ? Brand.gold
                                  : Brand.terracotta,
                              backgroundImage: item.user.avatarUrl.isEmpty
                                  ? null
                                  : NetworkImage(item.user.avatarUrl),
                              child: item.user.avatarUrl.isEmpty
                                  ? Text(
                                      item.user.initial,
                                      style: const TextStyle(
                                        color: Brand.cream,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    )
                                  : null,
                            ),
                            label: Text(
                              _isSelf(item)
                                  ? '${context.l10n.liveMapYou} · ${item.user.displayName}'
                                  : item.user.displayName,
                            ),
                            selected: _isSelf(item),
                            selectedColor: Brand.gold.withValues(alpha: 0.35),
                            onSelected: (_) {
                              final point = item.point;
                              if (point != null && _mapReady) {
                                _mapController.move(point, 15);
                              }
                            },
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
