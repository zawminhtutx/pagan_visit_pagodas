import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/community.dart';
import 'package:bagan_pilgrimage/models/transit.dart';
import 'package:bagan_pilgrimage/screens/community/community_section.dart';
import 'package:bagan_pilgrimage/screens/routes/ybs_routes_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';

/// Stop-label thinning on the transit map — same rule as Yangon YBS
/// (terminals always labelled, intermediate stops appear with zoom).
bool transitShowStopLabel({
  required int index,
  required int stopCount,
  required double zoom,
}) => ybsShowStopLabel(index: index, stopCount: stopCount, zoom: zoom);

/// Icon for a transit [mode] as seeded by the backend
/// (skytrain / metro / rail / ferry / tram / train / bus).
IconData transitModeIcon(String mode) => switch (mode.toLowerCase()) {
  'skytrain' || 'metro' || 'subway' || 'underground' => Icons.subway,
  'tram' => Icons.tram,
  'ferry' || 'boat' => Icons.directions_ferry,
  'bus' => Icons.directions_bus,
  'rail' || 'train' || 'intercity' => Icons.train,
  _ => Icons.directions_transit,
};

/// Short English mode label for chips and semantics (command-style text
/// stays English; descriptive names follow the UI language).
String transitModeLabel(String mode) => switch (mode.toLowerCase()) {
  'skytrain' => 'Skytrain',
  'metro' || 'subway' || 'underground' => 'Metro',
  'tram' => 'Tram',
  'ferry' || 'boat' => 'Ferry',
  'bus' => 'Bus',
  'rail' || 'train' || 'intercity' => 'Train',
  _ => 'Transit',
};

Color transitLineColor(int? colorValue) =>
    colorValue == null ? Brand.terracotta : Color(colorValue);

/// Line badge in the spirit of [YbsBusBadge]: the mode icon in cream on
/// the line's own colour, with the line short name/number centred on a
/// cream pill so it stays legible on any line colour.
class TransitBadge extends StatelessWidget {
  const TransitBadge({
    super.key,
    required this.mode,
    required this.shortName,
    this.colorValue,
    this.size = 56,
  });

  final String mode;
  final String shortName;
  final int? colorValue;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = transitLineColor(colorValue);
    final label = shortName.trim().isEmpty ? '•' : shortName.trim();
    // Shrink the label as it grows (A, 22, BTS, MRT, ARL, Ferry…) so it
    // stays inside the badge instead of spilling over the edge.
    final labelSize = size *
        switch (label.length) {
          <= 2 => 0.30,
          3 => 0.26,
          4 => 0.22,
          _ => 0.18,
        };
    return Semantics(
      label: '${transitModeLabel(mode)} $label',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(color, Colors.white, 0.18)!,
              color,
              Color.lerp(color, Colors.black, 0.28)!,
            ],
          ),
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: Brand.gold, width: 1.4),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              transitModeIcon(mode),
              size: size * 0.82,
              color: Brand.cream,
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: size * 0.09,
                vertical: size * 0.02,
              ),
              decoration: BoxDecoration(
                color: Brand.cream,
                borderRadius: BorderRadius.circular(size * 0.16),
              ),
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: labelSize,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _isMy(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'my';

/// Small-print note shown wherever seeded transit data appears: main
/// stations only, positions approximate — never an official timetable.
class _ApproximateNote extends StatelessWidget {
  const _ApproximateNote();

  @override
  Widget build(BuildContext context) => Text(
    _isMy(context)
        ? 'အဓိက မှတ်တိုင်/ဘူတာများသာ ပါဝင်ပြီး တည်နေရာများ '
              'အနီးစပ်ဆုံး ဖြစ်သည်။ အချိန်ဇယား အတိအကျ မဟုတ်ပါ။'
        : 'Main stations only — positions are approximate, '
              'not an official timetable.',
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Brand.terracotta.withValues(alpha: 0.85),
    ),
  );
}

/// Public-transport lines for one city (Bangkok / Prague): browse lines,
/// see route polyline + stops on the map. Any logged-in user can use
/// this; guests are prompted to log in, exactly like Yangon YBS. If the
/// backend has not deployed the transit endpoints yet the page shows a
/// graceful empty/error state instead of crashing.
class TransitRoutesPage extends StatefulWidget {
  const TransitRoutesPage({
    super.key,
    required this.cityId,
    required this.cityNameMy,
    required this.cityNameEn,
    required this.center,
  });

  /// Canonical transit city id (`bangkok` / `prague`).
  final String cityId;
  final String cityNameMy;
  final String cityNameEn;
  final LatLng center;

  @override
  State<TransitRoutesPage> createState() => _TransitRoutesPageState();
}

class _TransitRoutesPageState extends State<TransitRoutesPage> {
  late Future<List<TransitRouteSummary>> _routes = _load('');

  Future<List<TransitRouteSummary>> _load(String query) =>
      ApiClient.instance.transitRoutes(widget.cityId, query: query);

  String _title(BuildContext context) => _isMy(context)
      ? '${widget.cityNameMy} သယ်ယူပို့ဆောင်ရေး လိုင်းများ'
      : '${widget.cityNameEn} transit lines';

  @override
  Widget build(BuildContext context) {
    if (!ApiClient.instance.isLoggedIn) {
      return Scaffold(
        appBar: AppBar(title: Text(_title(context))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _isMy(context)
                  ? 'သယ်ယူပို့ဆောင်ရေး လိုင်းများ သုံးရန် အရင် Login ဝင်ပါ။'
                  : 'Log in first to use the transit lines.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final isMy = _isMy(context);
    return Scaffold(
      appBar: AppBar(title: Text(_title(context))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: SearchBar(
              hintText: isMy
                  ? 'လိုင်း / မှတ်တိုင် ရှာရန်'
                  : 'Search line / station',
              leading: const Icon(Icons.search),
              onChanged: (value) => setState(() {
                _routes = _load(value);
              }),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 4),
            child: _ApproximateNote(),
          ),
          Expanded(
            child: FutureBuilder<List<TransitRouteSummary>>(
              future: _routes,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.directions_transit_outlined,
                            size: 44,
                            color: Brand.terracotta.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isMy
                                ? 'လိုင်း အချက်အလက် မရသေးပါ။'
                                : 'Transit lines are not available yet.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            onPressed: () => setState(() {
                              _routes = _load('');
                            }),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final routes = snapshot.data ?? const [];
                if (routes.isEmpty) {
                  return Center(
                    child: Text(
                      isMy ? 'လိုင်း မတွေ့ပါ။' : 'No lines found.',
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: routes.length,
                  itemBuilder: (context, index) {
                    final route = routes[index];
                    final color = transitLineColor(route.colorValue);
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TransitRouteDetailPage(
                              cityId: widget.cityId,
                              routeId: route.id,
                              center: widget.center,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              TransitBadge(
                                mode: route.mode,
                                shortName: route.shortName,
                                colorValue: route.colorValue,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      route.displayName(isMy: isMy),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${route.fromLabel(isMy: isMy)} → '
                                      '${route.toLabel(isMy: isMy)}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        Chip(
                                          visualDensity:
                                              VisualDensity.compact,
                                          avatar: Icon(
                                            transitModeIcon(route.mode),
                                            size: 16,
                                            color: color,
                                          ),
                                          label: Text(
                                            transitModeLabel(route.mode),
                                          ),
                                        ),
                                        if (route.stopCount > 0)
                                          Chip(
                                            visualDensity:
                                                VisualDensity.compact,
                                            label: Text(
                                              isMy
                                                  ? 'မှတ်တိုင် '
                                                        '${route.stopCount} ခု'
                                                  : '${route.stopCount} '
                                                        'stations',
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class TransitRouteDetailPage extends StatefulWidget {
  const TransitRouteDetailPage({
    super.key,
    required this.cityId,
    required this.routeId,
    required this.center,
  });

  final String cityId;
  final String routeId;
  final LatLng center;

  @override
  State<TransitRouteDetailPage> createState() => _TransitRouteDetailPageState();
}

class _TransitRouteDetailPageState extends State<TransitRouteDetailPage> {
  late final Future<TransitRouteDetail> _detail = ApiClient.instance
      .transitRoute(widget.cityId, widget.routeId);
  final _mapController = MapController();
  final _location = const LocationService();
  bool _mapReady = false;
  bool _mapFullscreen = false;
  bool _satellite = false;
  bool _locating = false;
  double _rotation = 0;
  double _zoom = 11;
  LatLng? _current;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    final max = MapBasemap.maxZoomFor(_satellite);
    final next = (camera.zoom + delta).clamp(5.0, max);
    _mapController.move(camera.center, next);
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
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  /// Route map in the line's colour with stop/terminal name labels and
  /// the same controls as the YBS detail map (zoom, satellite,
  /// fullscreen/collapse in place, compass, my location).
  Widget _routeMap(TransitRouteDetail route) {
    final points = [for (final line in route.lines) ...line];
    final stops = route.stops;
    final color = transitLineColor(route.colorValue);
    final isMy = _isMy(context);
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCameraFit: points.isEmpty
                ? null
                : CameraFit.coordinates(
                    coordinates: points,
                    padding: const EdgeInsets.all(40),
                  ),
            initialCenter: widget.center,
            initialZoom: 11,
            maxZoom: MapBasemap.maxZoomFor(_satellite),
            minZoom: 5,
            onMapReady: () {
              _mapReady = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                final zoom = _mapController.camera.zoom;
                if ((zoom - _zoom).abs() > 0.05) {
                  setState(() => _zoom = zoom);
                }
              });
            },
            onMapEvent: (event) {
              final rotation = event.camera.rotation;
              final zoom = event.camera.zoom;
              if ((rotation - _rotation).abs() > 0.2 ||
                  (zoom - _zoom).abs() > 0.05) {
                setState(() {
                  _rotation = rotation;
                  _zoom = zoom;
                });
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
          ),
          children: [
            MapBasemap.layer(satellite: _satellite),
            PolylineLayer(
              polylines: [
                // Cream casing under the line colour, like a printed
                // transit map, so pale line colours stay readable.
                for (final line in route.lines)
                  if (line.length > 1)
                    Polyline(points: line, strokeWidth: 7, color: Brand.cream),
                for (final line in route.lines)
                  if (line.length > 1)
                    Polyline(points: line, strokeWidth: 4, color: color),
              ],
            ),
            MarkerLayer(
              markers: [
                for (var i = 0; i < stops.length; i++)
                  if (transitShowStopLabel(
                    index: i,
                    stopCount: stops.length,
                    zoom: _zoom,
                  ))
                    Marker(
                      point: stops[i].point,
                      width: 140,
                      height: 44,
                      alignment: Alignment.bottomCenter,
                      rotate: true,
                      child: YbsStopLabel(
                        name: stops[i].displayName(isMy: isMy),
                        terminal: i == 0 || i == stops.length - 1,
                        icon: transitModeIcon(route.mode),
                      ),
                    )
                  else
                    Marker(
                      point: stops[i].point,
                      width: 14,
                      height: 14,
                      rotate: true,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Brand.cream,
                          shape: BoxShape.circle,
                          border: Border.all(color: color, width: 2),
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
                        heroTag: 'transit-satellite',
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
                        heroTag: 'transit-fullscreen',
                        onPressed: () => setState(
                          () => _mapFullscreen = !_mapFullscreen,
                        ),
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
                        heroTag: 'transit-my-location',
                        tooltip: context.l10n.currentLocation,
                        onPressed: _goToMyLocation,
                        child: _locating
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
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
    final isMy = _isMy(context);
    return PopScope(
      canPop: !_mapFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _mapFullscreen) {
          setState(() => _mapFullscreen = false);
        }
      },
      child: Scaffold(
        appBar: _mapFullscreen
            ? null
            : AppBar(title: Text(isMy ? 'လိုင်း အသေးစိတ်' : 'Line detail')),
        body: FutureBuilder<TransitRouteDetail>(
          future: _detail,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    isMy
                        ? 'လိုင်း အချက်အလက် မရသေးပါ။'
                        : 'This line is not available yet.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final route = snapshot.data!;
            return LayoutBuilder(
              builder: (context, constraints) {
                final mapHeight = _mapFullscreen
                    ? constraints.maxHeight
                    : 320.0;
                return Column(
                  children: [
                    SizedBox(height: mapHeight, child: _routeMap(route)),
                    if (!_mapFullscreen) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Row(
                          children: [
                            TransitBadge(
                              mode: route.mode,
                              shortName: route.shortName,
                              colorValue: route.colorValue,
                              size: 48,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    route.displayName(isMy: isMy),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  Text(
                                    '${route.fromLabel(isMy: isMy)} → '
                                    '${route.toLabel(isMy: isMy)} · '
                                    '${transitModeLabel(route.mode)} · '
                                    '${route.stops.length} '
                                    '${isMy ? 'မှတ်တိုင်' : 'stations'}',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24),
                        child: _ApproximateNote(),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView(
                          children: [
                            for (
                              var index = 0;
                              index < route.stops.length;
                              index++
                            )
                              ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: transitLineColor(
                                    route.colorValue,
                                  ).withValues(alpha: 0.15),
                                  foregroundColor: transitLineColor(
                                    route.colorValue,
                                  ),
                                  child: Text('${index + 1}'),
                                ),
                                title: Text(
                                  route.stops[index].displayName(isMy: isMy),
                                ),
                                subtitle:
                                    route.stops[index].displayName(
                                          isMy: !isMy,
                                        ) !=
                                        route.stops[index].displayName(
                                          isMy: isMy,
                                        )
                                    ? Text(
                                        route.stops[index].displayName(
                                          isMy: !isMy,
                                        ),
                                      )
                                    : null,
                                trailing:
                                    index == 0 ||
                                        index == route.stops.length - 1
                                    ? const Icon(
                                        Icons.flag,
                                        color: Brand.terracotta,
                                        size: 18,
                                      )
                                    : null,
                              ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                16,
                                16,
                                32,
                              ),
                              child: CommunitySection(
                                key: ValueKey(
                                  'community-transit-'
                                  '${widget.cityId}-${route.id}',
                                ),
                                targetType: CommunityTarget.transitRoute,
                                targetId: '${widget.cityId}:${route.id}',
                                targetTitle:
                                    '${transitModeLabel(route.mode)} '
                                    '${route.shortName}',
                                initialName: route.displayName(isMy: isMy),
                                initialFrom: route.from,
                                initialTo: route.to,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
