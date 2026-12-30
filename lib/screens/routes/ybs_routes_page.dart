import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/community.dart';
import 'package:bagan_pilgrimage/models/ybs.dart';
import 'package:bagan_pilgrimage/screens/community/community_section.dart';
import 'package:bagan_pilgrimage/screens/routes/personal_transit_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/local_db.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/services/transit_cache.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/widgets/map/transit_stop_search.dart';

/// Whether a stop's name label is shown on the YBS route map at [zoom].
///
/// Terminals (first/last stop, ဂိတ်) are always labelled so the ends of the
/// line are readable at the fitted overview zoom. Intermediate stops would
/// overlap into clutter at that zoom, so they appear progressively: every
/// fourth stop from zoom 13.5, and every stop from zoom 15.
bool ybsShowStopLabel({
  required int index,
  required int stopCount,
  required double zoom,
}) {
  if (stopCount <= 0) return false;
  if (index == 0 || index == stopCount - 1) return true;
  if (zoom >= 15) return true;
  if (zoom >= 13.5) return index % 4 == 0;
  return false;
}

/// Terracotta bus badge with the YBS route number in the centre of the bus.
///
/// Used as the leading badge in the route list and in the detail header, so
/// a line is recognisable by its bus + number at a glance. The number sits
/// on a small gold pill over the bus body, which keeps 1–3 digit numbers
/// legible against the cream bus icon.
class YbsBusBadge extends StatelessWidget {
  const YbsBusBadge({super.key, required this.routeId, this.size = 56});

  final int routeId;

  /// Overall badge width/height; the bus icon and number scale with it.
  final double size;

  @override
  Widget build(BuildContext context) {
    final label = '$routeId';
    // Shrink the number a little for 3-digit lines so it stays inside the
    // bus body instead of spilling over the badge edge.
    final numberSize = size * (label.length >= 3 ? 0.24 : 0.28);
    return Semantics(
      label: 'YBS $label',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFB8542F), Brand.terracotta, Color(0xFF7A2E18)],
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
            Icon(Icons.directions_bus, size: size * 0.82, color: Brand.cream),
            // Number pill centred on the bus body.
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: size * 0.09,
                vertical: size * 0.02,
              ),
              decoration: BoxDecoration(
                color: Brand.gold,
                borderRadius: BorderRadius.circular(size * 0.16),
              ),
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: numberSize,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: Brand.terracotta,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small cream name chip shown above a stop/terminal point on the map,
/// with a stem dot that sits on the stop itself.
class YbsStopLabel extends StatelessWidget {
  const YbsStopLabel({
    super.key,
    required this.name,
    this.terminal = false,
    this.icon = Icons.directions_bus,
  });

  final String name;

  /// Mode icon for intermediate stops (bus for YBS; metro/tram/ferry/…
  /// on the Bangkok/Prague transit maps). Terminals always use a flag.
  final IconData icon;

  /// Terminals (ဂိတ်) get a terracotta chip with cream text so the ends of
  /// the line stand out from intermediate stops.
  final bool terminal;

  @override
  Widget build(BuildContext context) {
    final background = terminal ? Brand.terracotta : Brand.cream;
    final foreground = terminal ? Brand.cream : Brand.terracotta;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 128),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: background.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: terminal ? Brand.gold : Brand.terracotta,
              width: terminal ? 1.2 : 0.8,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 3,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                terminal ? Icons.flag : icon,
                size: 11,
                color: foreground,
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: terminal ? 10.5 : 9.5,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(width: 2, height: 5, color: Brand.terracotta),
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: terminal ? Brand.gold : Brand.cream,
            shape: BoxShape.circle,
            border: Border.all(color: Brand.terracotta, width: 2),
          ),
        ),
      ],
    );
  }
}

/// Deterministic colour for a YBS line on the all-routes map, so a
/// line keeps the same colour between visits.
Color ybsRouteColor(int routeId) {
  const palette = [
    Color(0xFFB8542F),
    Color(0xFF1B8EF2),
    Color(0xFF2E9E5B),
    Color(0xFF8E44AD),
    Color(0xFFE67E22),
    Color(0xFF16A3A3),
    Color(0xFFD6336C),
    Color(0xFF5B7C1E),
    Color(0xFF3D5AFE),
    Color(0xFFA05A2C),
    Color(0xFF00838F),
    Color(0xFF6D4C41),
  ];
  return palette[routeId.abs() % palette.length];
}



/// Stroke width for a line on the all-routes map: the tapped line is
/// drawn thicker (raised above the rest), others stay thin.
double ybsRouteStrokeWidth(int routeId, int? selectedRouteId) =>
    routeId == selectedRouteId ? 6 : 2.6;

/// Stroke opacity for a line on the all-routes map: when a line is
/// selected every other line dims so the selection stands out.
double ybsRouteStrokeAlpha(int routeId, int? selectedRouteId) =>
    selectedRouteId == null || routeId == selectedRouteId ? 0.85 : 0.18;

/// One YBS line-number label anchored on a drawn route polyline.
typedef YbsRouteLabelAnchor = ({int routeId, LatLng point});

/// Compact number chip sitting on a route line on the all-routes map.
///
/// The chip uses the line's own [ybsRouteColor] with a white outline so
/// the number reads against both the basemap and neighbouring lines.
/// It ignores pointers, so tapping through it still opens the line via
/// the map tap handler.
class YbsRouteNumberLabel extends StatelessWidget {
  const YbsRouteNumberLabel({super.key, required this.routeId});

  final int routeId;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Semantics(
        label: 'YBS $routeId',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: ybsRouteColor(routeId).withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white, width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 3,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.directions_bus, size: 10, color: Colors.white),
              const SizedBox(width: 2),
              Text(
                '$routeId',
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 10.5,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Number-label anchors for the all-routes map at [zoom], thinned so
/// the ~60 lines do not bury Yangon under overlapping chips.
///
/// Labels sit on each line's longest polyline. At overview zoom each
/// line gets at most one label (staggered along the line by route id
/// so parallel lines do not stack their numbers at the same spot);
/// zooming in repeats the number along the line. A greedy pass then
/// drops any label closer than roughly a chip width to an already
/// kept one — longer lines win, so the surviving numbers stay spread
/// out and readable, and more appear as the user zooms in.
List<YbsRouteLabelAnchor> ybsRouteLabelAnchors(
  Map<int, YbsRouteDetail> routes,
  double zoom,
) {
  if (routes.isEmpty || zoom < 10.5) return const [];
  // Web-mercator ground resolution in longitude degrees per pixel.
  final degreesPerPixel = 360 / (256 * math.pow(2, zoom));
  final minSeparation = (zoom < 12.5 ? 48 : 44) * degreesPerPixel;
  final repeatSpacing = zoom < 12.5
      ? double.infinity
      : (zoom < 13.5 ? 280 : 200) * degreesPerPixel;

  double lineLength(List<LatLng> line) {
    var total = 0.0;
    for (var i = 1; i < line.length; i++) {
      final dx = (line[i].longitude - line[i - 1].longitude) * 0.956;
      final dy = line[i].latitude - line[i - 1].latitude;
      total += math.sqrt(dx * dx + dy * dy);
    }
    return total;
  }

  LatLng pointAt(List<LatLng> line, double distance) {
    var walked = 0.0;
    for (var i = 1; i < line.length; i++) {
      final dx = (line[i].longitude - line[i - 1].longitude) * 0.956;
      final dy = line[i].latitude - line[i - 1].latitude;
      final segment = math.sqrt(dx * dx + dy * dy);
      if (segment > 0 && walked + segment >= distance) {
        final t = (distance - walked) / segment;
        return LatLng(
          line[i - 1].latitude +
              (line[i].latitude - line[i - 1].latitude) * t,
          line[i - 1].longitude +
              (line[i].longitude - line[i - 1].longitude) * t,
        );
      }
      walked += segment;
    }
    return line.last;
  }

  // Longest lines first so their numbers survive the thinning pass.
  final candidates = <({int routeId, List<LatLng> line, double length})>[];
  for (final route in routes.values) {
    List<LatLng>? longest;
    var longestLength = 0.0;
    for (final line in route.lines) {
      if (line.length < 2) continue;
      final length = lineLength(line);
      if (length > longestLength) {
        longest = line;
        longestLength = length;
      }
    }
    if (longest != null && longestLength > 0) {
      candidates.add((routeId: route.id, line: longest, length: longestLength));
    }
  }
  candidates.sort((a, b) {
    final byLength = b.length.compareTo(a.length);
    return byLength != 0 ? byLength : a.routeId.compareTo(b.routeId);
  });

  final kept = <YbsRouteLabelAnchor>[];
  for (final candidate in candidates) {
    // Deterministic stagger so neighbouring lines offset their numbers.
    final stagger = ((candidate.routeId.abs() * 37) % 10) / 9;
    final distances = <double>[];
    if (!repeatSpacing.isFinite || candidate.length <= repeatSpacing) {
      distances.add(candidate.length * (0.38 + 0.24 * stagger));
    } else {
      for (
        var d = repeatSpacing * (0.35 + 0.3 * stagger);
        d < candidate.length;
        d += repeatSpacing
      ) {
        distances.add(d);
      }
    }
    for (final distance in distances) {
      final point = pointAt(candidate.line, distance);
      final crowded = kept.any((other) {
        final dx = (point.longitude - other.point.longitude) * 0.956;
        final dy = point.latitude - other.point.latitude;
        return math.sqrt(dx * dx + dy * dy) < minSeparation;
      });
      if (!crowded) {
        kept.add((routeId: candidate.routeId, point: point));
        if (kept.length >= 240) return kept;
      }
    }
  }
  return kept;
}

/// Nearest YBS line to a tapped map point, or null when the tap is
/// farther than [maxDegrees] from every drawn route segment.
int? ybsNearestRouteId(
  LatLng tap,
  Map<int, YbsRouteDetail> routes, {
  double maxDegrees = 0.004,
}) {
  int? bestId;
  var bestSquared = maxDegrees * maxDegrees;
  double segmentDistanceSquared(LatLng a, LatLng b) {
    final dx = b.longitude - a.longitude;
    final dy = b.latitude - a.latitude;
    final length2 = dx * dx + dy * dy;
    final t = length2 == 0
        ? 0.0
        : (((tap.longitude - a.longitude) * dx +
                      (tap.latitude - a.latitude) * dy) /
                  length2)
              .clamp(0.0, 1.0);
    final px = a.longitude + dx * t - tap.longitude;
    final py = a.latitude + dy * t - tap.latitude;
    return px * px + py * py;
  }

  for (final route in routes.values) {
    for (final line in route.lines) {
      for (var i = 1; i < line.length; i++) {
        final distance = segmentDistanceSquared(line[i - 1], line[i]);
        if (distance < bestSquared) {
          bestSquared = math.max(distance, 0);
          bestId = route.id;
        }
      }
    }
  }
  return bestId;
}

/// Yangon YBS, map first: entering shows Yangon with every YBS route
/// drawn, location/compass/fullscreen controls, and a button on the
/// map opening the route list to choose a line. Tapping a drawn
/// route highlights it (thicker/raised, number + stops shown, other
/// lines dimmed); its card opens the full line detail. Any logged-in user can use this; guests
/// are prompted to log in.
class YbsRoutesPage extends StatefulWidget {
  const YbsRoutesPage({super.key});

  @override
  State<YbsRoutesPage> createState() => _YbsRoutesPageState();
}

class _YbsRoutesPageState extends State<YbsRoutesPage> {
  final _mapController = MapController();
  final _location = const LocationService();
  final Map<int, YbsRouteDetail> _routes = {};
  bool _mapReady = false;
  bool _mapFullscreen = false;
  bool _satellite = false;
  bool _locating = false;
  bool _loading = true;
  String? _error;
  int _total = 0;
  double _rotation = 0;
  double _zoom = 11;
  int? _selectedRouteId;
  LatLng? _current;
  final _stopSearchController = TextEditingController();
  String _stopQuery = '';
  Timer? _stopSearchFitTimer;

  @override
  void initState() {
    super.initState();
    if (ApiClient.instance.isLoggedIn) _load();
  }

  @override
  void dispose() {
    _stopSearchFitTimer?.cancel();
    _stopSearchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  /// Every stop on every loaded line, for the map stop search.
  List<TransitStopHit> get _stopHits => transitStopSearchHits(
    [
      for (final route in _routes.values)
        for (final stop in route.stops)
          TransitStopHit(
            name: stop.name,
            point: stop.point,
            routeLabels: ['YBS ${route.id}'],
          ),
    ],
    _stopQuery,
  );

  void _onStopSearchChanged(String value) {
    setState(() => _stopQuery = value);
    // Frame the highlights shortly after typing pauses, so same-name
    // stops are all on screen without the map jumping per keystroke.
    _stopSearchFitTimer?.cancel();
    _stopSearchFitTimer = Timer(
      const Duration(milliseconds: 650),
      _fitStopHits,
    );
  }

  void _fitStopHits() {
    if (!_mapReady || !mounted) return;
    final hits = _stopHits;
    if (hits.isEmpty) return;
    if (hits.length == 1) {
      _mapController.move(hits.single.point, 16);
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: [for (final hit in hits) hit.point],
        padding: const EdgeInsets.fromLTRB(48, 120, 48, 120),
        maxZoom: 16,
      ),
    );
  }

  void _clearStopSearch() {
    _stopSearchFitTimer?.cancel();
    _stopSearchController.clear();
    setState(() => _stopQuery = '');
    FocusScope.of(context).unfocus();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Version-checked local DB cache; offline falls back to cache.
      final data = await TransitCache.loadYbs();
      if (!mounted) return;
      setState(() {
        _total = data.summaries.length;
        _routes
          ..clear()
          ..addEntries(data.details.map((d) => MapEntry(d.id, d)));
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    final next = (camera.zoom + delta).clamp(
      5.0,
      MapBasemap.maxZoomFor(_satellite),
    );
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
      if (_mapReady) _mapController.move(current, 15);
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

  void _openRouteList() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const _YbsRouteListPage()),
    );
  }

  void _onMapTap(TapPosition position, LatLng point) {
    // Tapping a line highlights it in place (thicker, raised, its
    // number and stops shown, other lines dimmed); tapping empty map
    // clears the highlight. The selected card's Open button goes to
    // the full line detail.
    final routeId = ybsNearestRouteId(point, _routes);
    setState(() => _selectedRouteId = routeId);
  }

  void _openSelectedRoute() {
    final routeId = _selectedRouteId;
    if (routeId == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => YbsRouteDetailPage(routeId: routeId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ApiClient.instance.isLoggedIn) {
      return Scaffold(
        appBar: AppBar(title: Text(context.l10n.ybsLinesTitle)),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'YBS ယာဉ်လိုင်းများ သုံးရန် အရင် Login ဝင်ပါ။',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final selectedRoute = _routes[_selectedRouteId];
    final stopHits = _stopQuery.trim().isEmpty
        ? const <TransitStopHit>[]
        : _stopHits;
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
            : AppBar(
                title: Text(context.l10n.ybsLinesTitle),
                actions: [
                  IconButton(
                    tooltip: 'ကိုယ်ပိုင် ယဉ်လိုင်းများ',
                    icon: const Icon(Icons.person_pin_circle_outlined),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PersonalTransitPage(
                          cityId: 'yangon',
                          cityName: 'ရန်ကုန်',
                          center: LatLng(16.8409, 96.1735),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
        body: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: const LatLng(16.8409, 96.1735),
                initialZoom: 11,
                maxZoom: MapBasemap.maxZoomFor(_satellite),
                minZoom: 5,
                onTap: _onMapTap,
                onMapReady: () => _mapReady = true,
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
                    // Dimmed/unselected lines first, selected line last
                    // so it is raised above the rest, with a white
                    // casing under it for extra lift.
                    for (final route in _routes.values)
                      if (route.id != _selectedRouteId)
                        for (final line in route.lines)
                          if (line.length > 1)
                            Polyline(
                              points: line,
                              strokeWidth: ybsRouteStrokeWidth(
                                route.id,
                                _selectedRouteId,
                              ),
                              color: ybsRouteColor(route.id).withValues(
                                alpha: ybsRouteStrokeAlpha(
                                  route.id,
                                  _selectedRouteId,
                                ),
                              ),
                            ),
                    if (selectedRoute != null) ...[
                      for (final line in selectedRoute.lines)
                        if (line.length > 1)
                          Polyline(
                            points: line,
                            strokeWidth: 10,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                      for (final line in selectedRoute.lines)
                        if (line.length > 1)
                          Polyline(
                            points: line,
                            strokeWidth: ybsRouteStrokeWidth(
                              selectedRoute.id,
                              _selectedRouteId,
                            ),
                            color: ybsRouteColor(selectedRoute.id)
                                .withValues(
                                  alpha: ybsRouteStrokeAlpha(
                                    selectedRoute.id,
                                    _selectedRouteId,
                                  ),
                                ),
                          ),
                    ],
                  ],
                ),
                // Line numbers on the routes, thinned by zoom so the
                // overview stays readable (see ybsRouteLabelAnchors).
                MarkerLayer(
                  markers: [
                    for (final anchor in ybsRouteLabelAnchors(
                      selectedRoute == null
                          ? _routes
                          : {selectedRoute.id: selectedRoute},
                      _zoom,
                    ))
                      Marker(
                        point: anchor.point,
                        width: anchor.routeId >= 100 ? 48 : 40,
                        height: 22,
                        rotate: true,
                        child: YbsRouteNumberLabel(routeId: anchor.routeId),
                      ),
                  ],
                ),
                // Selected line's stops: terminal names always, the
                // rest progressively by zoom (same rule as detail).
                if (selectedRoute != null)
                  MarkerLayer(
                    markers: [
                      for (var i = 0; i < selectedRoute.stops.length; i++)
                        if (ybsShowStopLabel(
                          index: i,
                          stopCount: selectedRoute.stops.length,
                          zoom: _zoom,
                        ))
                          Marker(
                            point: selectedRoute.stops[i].point,
                            width: 140,
                            height: 44,
                            alignment: Alignment.bottomCenter,
                            rotate: true,
                            child: IgnorePointer(
                              child: YbsStopLabel(
                                name: selectedRoute.stops[i].name,
                                terminal:
                                    i == 0 ||
                                    i == selectedRoute.stops.length - 1,
                              ),
                            ),
                          )
                        else
                          Marker(
                            point: selectedRoute.stops[i].point,
                            width: 12,
                            height: 12,
                            rotate: true,
                            child: IgnorePointer(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Brand.cream,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: ybsRouteColor(selectedRoute.id),
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                // Stop-search highlights: every matching stop,
                // same-name stops included, on top of the lines.
                if (_stopQuery.trim().isNotEmpty)
                  MarkerLayer(
                    markers: [
                      for (final hit in stopHits)
                        Marker(
                          point: hit.point,
                          width: 170,
                          height: 66,
                          alignment: Alignment.bottomCenter,
                          rotate: true,
                          child: TransitStopHighlightMarker(hit: hit),
                        ),
                    ],
                  ),
                if (_current != null)
                  MarkerLayer(
                    markers: [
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
                            heroTag: 'ybs-all-satellite',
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
                            heroTag: 'ybs-all-fullscreen',
                            onPressed: () => setState(
                              () => _mapFullscreen = !_mapFullscreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 8,
                      bottom: selectedRoute == null ? 96 : 188,
                      child: Column(
                        children: [
                          CompassButton(
                            rotation: _rotation,
                            onPressed: _resetNorth,
                          ),
                          const SizedBox(height: 8),
                          FloatingActionButton.small(
                            heroTag: 'ybs-all-my-location',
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
                      left: 64,
                      right: 64,
                      top: 8,
                      child: TransitStopSearchBar(
                        controller: _stopSearchController,
                        hintText: 'မှတ်တိုင် ရှာရန်',
                        onChanged: _onStopSearchChanged,
                        onSubmitted: (_) => _fitStopHits(),
                        onClear: _clearStopSearch,
                      ),
                    ),
                    if (_stopQuery.trim().isNotEmpty)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 68,
                        child: Center(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              child: Text(
                                stopHits.isEmpty
                                    ? 'မှတ်တိုင် မတွေ့ပါ။'
                                    : 'မှတ်တိုင် ${stopHits.length} ခု တွေ့သည်',
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: _stopQuery.trim().isEmpty ? 68 : 112,
                      child: Center(
                        child: _loading || _error != null
                            ? Card(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  child: _error != null
                                      ? Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'YBS အချက်အလက် မရသေးပါ။',
                                            ),
                                            TextButton(
                                              onPressed: _load,
                                              child: const Text('Retry'),
                                            ),
                                          ],
                                        )
                                      : Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child:
                                                  CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              _total == 0
                                                  ? 'YBS လိုင်းများ ဆွဲနေသည်…'
                                                  : 'YBS ${_routes.length}/$_total လိုင်း',
                                            ),
                                          ],
                                        ),
                                ),
                              )
                            : Card(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  child: Text('YBS ${_routes.length} လိုင်း'),
                                ),
                              ),
                      ),
                    ),
                    if (selectedRoute != null)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 84,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                            child: Row(
                              children: [
                                YbsBusBadge(
                                  routeId: selectedRoute.id,
                                  size: 44,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'YBS ${selectedRoute.id}',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        '${selectedRoute.from} → ${selectedRoute.to}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                FilledButton(
                                  onPressed: _openSelectedRoute,
                                  child: const Text('Open'),
                                ),
                                IconButton(
                                  tooltip: 'Clear',
                                  onPressed: () => setState(
                                    () => _selectedRouteId = null,
                                  ),
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 16,
                      right: 76,
                      bottom: 20,
                      child: FilledButton.icon(
                        onPressed: _openRouteList,
                        icon: const Icon(Icons.directions_bus),
                        label: const Text('လိုင်းရွေးမည်'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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
        ),
      ),
    );
  }
}

/// Route list to choose a YBS line (opened from the all-routes map).
class _YbsRouteListPage extends StatefulWidget {
  const _YbsRouteListPage();

  @override
  State<_YbsRouteListPage> createState() => _YbsRouteListPageState();
}

class _YbsRouteListPageState extends State<_YbsRouteListPage> {
  late Future<List<YbsRouteSummary>> _routes = _loadRoutes('');

  Future<List<YbsRouteSummary>> _loadRoutes(String query) async {
    try {
      return await ApiClient.instance.ybsRoutes(query: query);
    } on ApiException catch (error) {
      if (error.statusCode == 401) rethrow;
      final cached = await TransitCache.cachedYbsSummaries(query);
      if (cached != null) return cached;
      rethrow;
    } catch (_) {
      final cached = await TransitCache.cachedYbsSummaries(query);
      if (cached != null) return cached;
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.ybsChooseLineTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SearchBar(
              hintText: 'လိုင်းနံပါတ် / မှတ်တိုင် ရှာရန်',
              leading: const Icon(Icons.search),
              onChanged: (value) => setState(() {
                _routes = _loadRoutes(value);
              }),
              onSubmitted: (value) =>
                  LocalDb.instance.addSearchHistory('ybs', value),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<YbsRouteSummary>>(
              future: _routes,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'YBS အချက်အလက် မရသေးပါ။\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final routes = snapshot.data ?? const [];
                if (routes.isEmpty) {
                  return const Center(child: Text('လိုင်း မတွေ့ပါ။'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: routes.length + 1,
                  itemBuilder: (context, index) {
                    if (index == routes.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'Data: Yangon-Bus-Data (Apache-2.0), 2017 community '
                          'data — လမ်းကြောင်းများ ပြောင်းလဲနိုင်ပါသည်။',
                          textAlign: TextAlign.center,
                        ),
                      );
                    }
                    final route = routes[index];
                    return Card(
                      child: ListTile(
                        leading: YbsBusBadge(routeId: route.id),
                        title: Text('YBS ${route.id}'),
                        subtitle: Text(
                          '${route.from} → ${route.to}\n'
                          'မှတ်တိုင် ${route.stopCount} ခု',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                YbsRouteDetailPage(routeId: route.id),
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

class YbsRouteDetailPage extends StatefulWidget {
  const YbsRouteDetailPage({super.key, required this.routeId});

  final int routeId;

  @override
  State<YbsRouteDetailPage> createState() => _YbsRouteDetailPageState();
}

class _YbsRouteDetailPageState extends State<YbsRouteDetailPage> {
  late final Future<YbsRouteDetail> _detail = _loadDetail();

  Future<YbsRouteDetail> _loadDetail() async {
    try {
      return await ApiClient.instance.ybsRoute(widget.routeId);
    } on ApiException catch (error) {
      if (error.statusCode == 401) rethrow;
      final cached = await TransitCache.cachedYbsDetail(widget.routeId);
      if (cached != null) return cached;
      rethrow;
    } catch (_) {
      final cached = await TransitCache.cachedYbsDetail(widget.routeId);
      if (cached != null) return cached;
      rethrow;
    }
  }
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

  /// Route map with stop/terminal name labels and the same controls as the
  /// other map pages (zoom, satellite, fullscreen, compass, my location).
  /// Fullscreen is in place — the same [MapController] keeps centre, zoom,
  /// rotation and label state when expanding/collapsing.
  Widget _routeMap(YbsRouteDetail route) {
    final points = [for (final line in route.lines) ...line];
    final stops = route.stops;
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
            initialCenter: const LatLng(16.8409, 96.1735),
            initialZoom: 11,
            maxZoom: MapBasemap.maxZoomFor(_satellite),
            minZoom: 5,
            onMapReady: () {
              _mapReady = true;
              // Pick up the fitted zoom so stop labels match the overview;
              // deferred because onMapReady can fire during a build.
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
                for (final line in route.lines)
                  if (line.length > 1)
                    Polyline(
                      points: line,
                      strokeWidth: 4,
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ],
            ),
            MarkerLayer(
              markers: [
                for (var i = 0; i < stops.length; i++)
                  if (ybsShowStopLabel(
                    index: i,
                    stopCount: stops.length,
                    zoom: _zoom,
                  ))
                    Marker(
                      point: stops[i].point,
                      width: 140,
                      height: 44,
                      // Anchor the stem dot (bottom centre) on the stop,
                      // with the name chip above it.
                      alignment: Alignment.bottomCenter,
                      rotate: true,
                      child: YbsStopLabel(
                        name: stops[i].name,
                        terminal: i == 0 || i == stops.length - 1,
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
                          border: Border.all(
                            color: Brand.terracotta,
                            width: 2,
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
                        heroTag: 'ybs-satellite',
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
                        heroTag: 'ybs-fullscreen',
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
                        heroTag: 'ybs-my-location',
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
            : AppBar(
                title: Row(
                  children: [
                    YbsBusBadge(routeId: widget.routeId, size: 38),
                    const SizedBox(width: 10),
                    Text('YBS ${widget.routeId}'),
                  ],
                ),
              ),
        body: FutureBuilder<YbsRouteDetail>(
          future: _detail,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Center(
                child: Text('မရသေးပါ။\n${snapshot.error ?? ''}'),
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
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            YbsBusBadge(routeId: route.id, size: 48),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${route.from} → ${route.to} · '
                                'မှတ်တိုင် ${route.stops.length} ခု',
                                style: Theme.of(
                                  context,
                                ).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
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
                                  child: Text('${index + 1}'),
                                ),
                                title: Text(route.stops[index].name),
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
                                key: ValueKey('community-ybs-${route.id}'),
                                targetType: CommunityTarget.ybsRoute,
                                targetId: '${route.id}',
                                targetTitle: 'YBS ${route.id}',
                                initialName: '${route.from} → ${route.to}',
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
