import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/community.dart';
import 'package:bagan_pilgrimage/models/transit.dart';
import 'package:bagan_pilgrimage/screens/community/community_section.dart';
import 'package:bagan_pilgrimage/screens/routes/personal_transit_page.dart';
import 'package:bagan_pilgrimage/screens/routes/ybs_routes_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/local_db.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/services/transit_cache.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/widgets/map/transit_stop_search.dart';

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


/// Stroke width on the all-routes map: tapped line thicker/raised.
double transitRouteStrokeWidth(String routeId, String? selectedRouteId) =>
    routeId == selectedRouteId ? 6 : 3;

/// Stroke opacity: unselected lines dim when one is selected.
double transitRouteStrokeAlpha(String routeId, String? selectedRouteId) =>
    selectedRouteId == null || routeId == selectedRouteId ? 0.9 : 0.18;

typedef TransitRouteLabelAnchor = ({String routeId, LatLng point});

/// Compact line label chip on a route polyline (mode icon + short name),
/// in the line's own colour with a white outline, like YBS numbers.
class TransitRouteLabel extends StatelessWidget {
  const TransitRouteLabel({super.key, required this.route});
  final TransitRouteDetail route;
  @override
  Widget build(BuildContext context) {
    final color = transitLineColor(route.colorValue);
    return IgnorePointer(
      child: Semantics(
        label: '${transitModeLabel(route.mode)} ${route.shortName}',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white, width: 1.2),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(transitModeIcon(route.mode), size: 10, color: Colors.white),
            const SizedBox(width: 2),
            Flexible(child: Text(route.shortName, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, height: 1.1, fontWeight: FontWeight.w800, color: Colors.white))),
          ]),
        ),
      ),
    );
  }
}

/// Label anchors thinned by zoom, same approach as YBS: longest lines
/// first, one label per line at overview, repeats when zoomed in,
/// greedy minimum separation so chips do not overlap.
List<TransitRouteLabelAnchor> transitRouteLabelAnchors(
  Map<String, TransitRouteDetail> routes, double zoom) {
  if (routes.isEmpty || zoom < 9.5) return const [];
  final degreesPerPixel = 360 / (256 * math.pow(2, zoom));
  final minSeparation = (zoom < 12.5 ? 56 : 50) * degreesPerPixel;
  final repeatSpacing = zoom < 12.5 ? double.infinity : (zoom < 13.5 ? 300 : 220) * degreesPerPixel;
  double lineLength(List<LatLng> line) {
    var total = 0.0;
    for (var i = 1; i < line.length; i++) {
      final dx = (line[i].longitude - line[i-1].longitude) * 0.95;
      final dy = line[i].latitude - line[i-1].latitude;
      total += math.sqrt(dx*dx + dy*dy);
    }
    return total;
  }
  LatLng pointAt(List<LatLng> line, double distance) {
    var walked = 0.0;
    for (var i = 1; i < line.length; i++) {
      final dx = (line[i].longitude - line[i-1].longitude) * 0.95;
      final dy = line[i].latitude - line[i-1].latitude;
      final segment = math.sqrt(dx*dx + dy*dy);
      if (segment > 0 && walked + segment >= distance) {
        final t = (distance - walked) / segment;
        return LatLng(line[i-1].latitude + (line[i].latitude-line[i-1].latitude)*t,
                      line[i-1].longitude + (line[i].longitude-line[i-1].longitude)*t);
      }
      walked += segment;
    }
    return line.last;
  }
  final candidates = <({String routeId, List<LatLng> line, double length})>[];
  for (final route in routes.values) {
    List<LatLng>? longest; var longestLength = 0.0;
    for (final line in route.lines) {
      if (line.length < 2) continue;
      final length = lineLength(line);
      if (length > longestLength) { longest = line; longestLength = length; }
    }
    if (longest != null && longestLength > 0) {
      candidates.add((routeId: route.id, line: longest, length: longestLength));
    }
  }
  candidates.sort((a,b){ final c=b.length.compareTo(a.length); return c!=0?c:a.routeId.compareTo(b.routeId); });
  final kept = <TransitRouteLabelAnchor>[];
  for (final candidate in candidates) {
    final hash = candidate.routeId.codeUnits.fold<int>(0,(a,c)=>a+c);
    final stagger = ((hash * 37) % 10) / 9;
    final distances = <double>[];
    if (!repeatSpacing.isFinite || candidate.length <= repeatSpacing) {
      distances.add(candidate.length * (0.38 + 0.24 * stagger));
    } else {
      for (var d = repeatSpacing*(0.35+0.3*stagger); d < candidate.length; d += repeatSpacing) distances.add(d);
    }
    for (final distance in distances) {
      final point = pointAt(candidate.line, distance);
      final crowded = kept.any((other){
        final dx=(point.longitude-other.point.longitude)*0.95;
        final dy=point.latitude-other.point.latitude;
        return math.sqrt(dx*dx+dy*dy) < minSeparation;
      });
      if (!crowded) { kept.add((routeId: candidate.routeId, point: point)); if (kept.length>=160) return kept; }
    }
  }
  return kept;
}

/// Nearest transit line to a tapped point, or null beyond [maxDegrees].
String? transitNearestRouteId(LatLng tap, Map<String, TransitRouteDetail> routes, {double maxDegrees = 0.006}) {
  String? bestId; var bestSquared = maxDegrees*maxDegrees;
  double segSq(LatLng a, LatLng b) {
    final dx=b.longitude-a.longitude, dy=b.latitude-a.latitude;
    final len2=dx*dx+dy*dy;
    final t=len2==0?0.0:(((tap.longitude-a.longitude)*dx+(tap.latitude-a.latitude)*dy)/len2).clamp(0.0,1.0);
    final px=a.longitude+dx*t-tap.longitude, py=a.latitude+dy*t-tap.latitude;
    return px*px+py*py;
  }
  for (final route in routes.values) {
    for (final line in route.lines) {
      for (var i=1;i<line.length;i++) {
        final d=segSq(line[i-1],line[i]);
        if (d<bestSquared){bestSquared=math.max(d,0);bestId=route.id;}
      }
    }
  }
  return bestId;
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

/// Transit for one city (Bangkok / Prague), map first like Yangon YBS:
/// entering shows the city map with every line drawn and labelled,
/// location/compass/fullscreen controls, and a button on the map
/// opening the route list. Tapping a line highlights it thicker/raised
/// with its label and stops, other lines dimmed; card opens detail.
/// Guests are prompted to log in, exactly like YBS.
class TransitRoutesPage extends StatefulWidget {
  const TransitRoutesPage({
    super.key,
    required this.cityId,
    required this.cityNameMy,
    required this.cityNameEn,
    required this.center,
  });
  final String cityId;
  final String cityNameMy;
  final String cityNameEn;
  final LatLng center;
  @override
  State<TransitRoutesPage> createState() => _TransitRoutesPageState();
}

class _TransitRoutesPageState extends State<TransitRoutesPage> {
  final _mapController = MapController();
  final _location = const LocationService();
  final Map<String, TransitRouteDetail> _routes = {};
  bool _mapReady = false;
  bool _mapFullscreen = false;
  bool _satellite = false;
  bool _locating = false;
  bool _loading = true;
  String? _error;
  int _total = 0;
  double _rotation = 0;
  double _zoom = 11;
  String? _selectedRouteId;
  LatLng? _current;
  bool _centeredOnLines = false;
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
  /// Both Burmese and English names are searchable.
  List<TransitStopHit> _stopHitsFor(bool isMy) =>
      transitStopSearchHits(
        [
          for (final route in _routes.values)
            for (final stop in route.stops)
              TransitStopHit(
                name: stop.displayName(isMy: isMy),
                names: [stop.nameMy, stop.nameEn],
                point: stop.point,
                routeLabels: [route.shortName],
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
    final hits = _stopHitsFor(_isMy(context));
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

  String _title(BuildContext context) => _isMy(context)
      ? '${widget.cityNameMy} သယ်ယူပို့ဆောင်ရေး လိုင်းများ'
      : '${widget.cityNameEn} transit lines';

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await TransitCache.loadTransit(widget.cityId);
      if (!mounted) return;
      setState(() {
        _total = data.summaries.length;
        _routes
          ..clear()
          ..addEntries(data.details.map((d) => MapEntry(d.id, d)));
        _loading = false;
      });
      _centerOnLinesIfNeeded();
    } catch (error) {
      if (!mounted) return;
      setState(() { _loading = false; _error = '$error'; });
    }
  }

  /// A city discovered from the transit index may have no known
  /// pin yet (centre 0,0): once its lines load, centre the map on
  /// the first line/stop instead of the ocean. Cities with a real
  /// pin keep their given centre; the existing version/etag cache
  /// refresh in TransitCache.loadTransit is untouched.
  void _centerOnLinesIfNeeded() {
    if (_centeredOnLines || !_mapReady) return;
    if (widget.center.latitude != 0 || widget.center.longitude != 0) {
      return;
    }
    for (final route in _routes.values) {
      final point = route.stops.isNotEmpty
          ? route.stops.first.point
          : (route.lines.isNotEmpty && route.lines.first.isNotEmpty
                ? route.lines.first.first
                : null);
      if (point == null) continue;
      if (point.latitude == 0 && point.longitude == 0) continue;
      _centeredOnLines = true;
      _mapController.move(point, 12);
      return;
    }
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    _mapController.move(camera.center,
        (camera.zoom + delta).clamp(5.0, MapBasemap.maxZoomFor(_satellite)));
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
      setState(() { _current = current; _locating = false; });
      if (_mapReady) _mapController.move(current, 15);
    } catch (error) {
      if (!mounted) return;
      setState(() => _locating = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', ''))));
    }
  }

  void _openRouteList() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _TransitRouteListPage(
        cityId: widget.cityId,
        cityNameMy: widget.cityNameMy,
        cityNameEn: widget.cityNameEn,
        center: widget.center,
      ),
    ));
  }

  void _onMapTap(TapPosition position, LatLng point) {
    setState(() => _selectedRouteId = transitNearestRouteId(point, _routes));
  }

  void _openSelectedRoute() {
    final id = _selectedRouteId;
    if (id == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TransitRouteDetailPage(
          cityId: widget.cityId, routeId: id, center: widget.center),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isMy = _isMy(context);
    if (!ApiClient.instance.isLoggedIn) {
      return Scaffold(
        appBar: AppBar(title: Text(_title(context))),
        body: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            isMy ? 'သယ်ယူပို့ဆောင်ရေး လိုင်းများ သုံးရန် အရင် Login ဝင်ပါ။'
                 : 'Log in first to use the transit lines.',
            textAlign: TextAlign.center),
        )),
      );
    }
    final selected = _routes[_selectedRouteId];
    final stopHits = _stopQuery.trim().isEmpty
        ? const <TransitStopHit>[]
        : _stopHitsFor(isMy);
    return PopScope(
      canPop: !_mapFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _mapFullscreen) setState(() => _mapFullscreen = false);
      },
      child: Scaffold(
        appBar: _mapFullscreen ? null : AppBar(
          title: Text(_title(context)),
          actions: [
            IconButton(
              tooltip: _isMy(context) ? 'ကိုယ်ပိုင် ယဉ်လိုင်းများ' : 'My lines',
              icon: const Icon(Icons.person_pin_circle_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PersonalTransitPage(
                  cityId: widget.cityId,
                  cityName: _isMy(context) ? widget.cityNameMy : widget.cityNameEn,
                  center: widget.center,
                ),
              )),
            ),
          ],
        ),
        body: Stack(children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: widget.center,
              initialZoom: 11,
              maxZoom: MapBasemap.maxZoomFor(_satellite),
              minZoom: 5,
              onTap: _onMapTap,
              onMapReady: () {
                _mapReady = true;
                _centerOnLinesIfNeeded();
              },
              onMapEvent: (event) {
                final rotation = event.camera.rotation;
                final zoom = event.camera.zoom;
                if ((rotation - _rotation).abs() > 0.2 ||
                    (zoom - _zoom).abs() > 0.05) {
                  setState(() { _rotation = rotation; _zoom = zoom; });
                }
              },
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.pinchZoom |
                    InteractiveFlag.doubleTapZoom |
                    InteractiveFlag.scrollWheelZoom |
                    InteractiveFlag.drag |
                    InteractiveFlag.pinchMove |
                    InteractiveFlag.rotate,
              ),
            ),
            children: [
              MapBasemap.layer(satellite: _satellite),
              PolylineLayer(polylines: [
                for (final route in _routes.values)
                  if (route.id != _selectedRouteId)
                    for (final line in route.lines)
                      if (line.length > 1)
                        Polyline(
                          points: line,
                          strokeWidth: transitRouteStrokeWidth(route.id, _selectedRouteId),
                          color: transitLineColor(route.colorValue).withValues(
                              alpha: transitRouteStrokeAlpha(route.id, _selectedRouteId)),
                        ),
                if (selected != null) ...[
                  for (final line in selected.lines)
                    if (line.length > 1)
                      Polyline(points: line, strokeWidth: 10,
                          color: Colors.white.withValues(alpha: 0.9)),
                  for (final line in selected.lines)
                    if (line.length > 1)
                      Polyline(
                        points: line,
                        strokeWidth: transitRouteStrokeWidth(selected.id, _selectedRouteId),
                        color: transitLineColor(selected.colorValue).withValues(
                            alpha: transitRouteStrokeAlpha(selected.id, _selectedRouteId)),
                      ),
                ],
              ]),
              MarkerLayer(markers: [
                for (final anchor in transitRouteLabelAnchors(
                    selected == null ? _routes : {selected.id: selected}, _zoom))
                  if (_routes[anchor.routeId] != null)
                    Marker(
                      point: anchor.point,
                      width: 64, height: 22, rotate: true,
                      child: TransitRouteLabel(route: _routes[anchor.routeId]!),
                    ),
              ]),
              if (selected != null)
                MarkerLayer(markers: [
                  for (var i = 0; i < selected.stops.length; i++)
                    if (transitShowStopLabel(index: i, stopCount: selected.stops.length, zoom: _zoom))
                      Marker(
                        point: selected.stops[i].point,
                        width: 140, height: 44,
                        alignment: Alignment.bottomCenter, rotate: true,
                        child: IgnorePointer(child: YbsStopLabel(
                          name: selected.stops[i].displayName(isMy: isMy),
                          terminal: i == 0 || i == selected.stops.length - 1,
                          icon: transitModeIcon(selected.mode),
                        )),
                      )
                    else
                      Marker(
                        point: selected.stops[i].point,
                        width: 12, height: 12, rotate: true,
                        child: IgnorePointer(child: Container(
                          decoration: BoxDecoration(
                            color: Brand.cream, shape: BoxShape.circle,
                            border: Border.all(color: transitLineColor(selected.colorValue), width: 2),
                          ),
                        )),
                      ),
                ]),
              // Stop-search highlights: every matching stop,
              // same-name stops included, on top of the lines.
              if (stopHits.isNotEmpty)
                MarkerLayer(markers: [
                  for (final hit in stopHits)
                    Marker(
                      point: hit.point,
                      width: 170, height: 66,
                      alignment: Alignment.bottomCenter, rotate: true,
                      child: TransitStopHighlightMarker(hit: hit),
                    ),
                ]),
              if (_current != null)
                MarkerLayer(markers: [
                  Marker(point: _current!, width: 28, height: 28,
                      child: const Icon(Icons.my_location, color: Colors.blue, size: 22)),
                ]),
            ],
          ),
          Positioned.fill(child: SafeArea(child: Stack(children: [
            Positioned(left: 8, top: 8,
                child: MapZoomButtons(onZoomIn: () => _zoomBy(1), onZoomOut: () => _zoomBy(-1))),
            Positioned(right: 8, top: 8, child: Column(children: [
              SatelliteToggleButton(
                satellite: _satellite, heroTag: 'transit-all-satellite',
                onPressed: () {
                  final next = !_satellite;
                  setState(() => _satellite = next);
                  if (_mapReady) MapBasemap.clampZoom(_mapController, satellite: next);
                },
              ),
              const SizedBox(height: 8),
              FullscreenMapButton(
                fullscreen: _mapFullscreen, heroTag: 'transit-all-fullscreen',
                onPressed: () => setState(() => _mapFullscreen = !_mapFullscreen),
              ),
            ])),
            Positioned(right: 8, bottom: selected == null ? 96 : 188, child: Column(children: [
              CompassButton(rotation: _rotation, onPressed: _resetNorth),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'transit-all-my-location',
                tooltip: context.l10n.currentLocation,
                onPressed: _goToMyLocation,
                child: _locating
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.my_location),
              ),
            ])),
            Positioned(left: 64, right: 64, top: 8,
              child: TransitStopSearchBar(
                controller: _stopSearchController,
                hintText: isMy ? 'မှတ်တိုင် ရှာရန်' : 'Search stop',
                onChanged: _onStopSearchChanged,
                onSubmitted: (_) => _fitStopHits(),
                onClear: _clearStopSearch,
              )),
            if (_stopQuery.trim().isNotEmpty)
              Positioned(left: 0, right: 0, top: 68, child: Center(
                child: Card(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Text(stopHits.isEmpty
                      ? (isMy ? 'မှတ်တိုင် မတွေ့ပါ။' : 'No stop found.')
                      : (isMy
                          ? 'မှတ်တိုင် ${stopHits.length} ခု တွေ့သည်'
                          : '${stopHits.length} stops found')),
                )),
              )),
            Positioned(left: 0, right: 0,
                top: _stopQuery.trim().isEmpty ? 68 : 112, child: Center(
              child: Card(child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: _error != null
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(isMy ? 'လိုင်း အချက်အလက် မရသေးပါ။' : 'Transit lines are not available yet.'),
                        TextButton(onPressed: _load, child: const Text('Retry')),
                      ])
                    : _loading
                        ? Row(mainAxisSize: MainAxisSize.min, children: [
                            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                            const SizedBox(width: 10),
                            Text(_total == 0
                                ? (isMy ? 'လိုင်းများ ဆွဲနေသည်…' : 'Drawing lines…')
                                : '${_routes.length}/$_total ${isMy ? 'လိုင်း' : 'lines'}'),
                          ])
                        : Text('${_routes.length} ${isMy ? 'လိုင်း' : 'lines'}'),
              )),
            )),
            if (selected != null)
              Positioned(left: 16, right: 16, bottom: 84, child: Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                  child: Row(children: [
                    TransitBadge(mode: selected.mode, shortName: selected.shortName,
                        colorValue: selected.colorValue, size: 44),
                    const SizedBox(width: 10),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(selected.displayName(isMy: isMy),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text('${selected.fromLabel(isMy: isMy)} → ${selected.toLabel(isMy: isMy)}',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    )),
                    FilledButton(onPressed: _openSelectedRoute, child: const Text('Open')),
                    IconButton(tooltip: 'Clear',
                        onPressed: () => setState(() => _selectedRouteId = null),
                        icon: const Icon(Icons.close)),
                  ]),
                ),
              )),
            Positioned(left: 16, right: 76, bottom: 20, child: FilledButton.icon(
              onPressed: _openRouteList,
              icon: const Icon(Icons.directions_transit),
              label: Text(isMy ? 'လိုင်းရွေးမည်' : 'Choose line'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            )),
            Positioned(right: 8, bottom: 8, child: MapAttribution(satellite: _satellite)),
          ]))),
        ]),
      ),
    );
  }
}

/// Route list to choose a transit line (opened from all-routes map).
///
/// Public-transport lines for one city (Bangkok / Prague): browse lines,
/// see route polyline + stops on the map. Any logged-in user can use
/// this; guests are prompted to log in, exactly like Yangon YBS. If the
/// backend has not deployed the transit endpoints yet the page shows a
/// graceful empty/error state instead of crashing.
class _TransitRouteListPage extends StatefulWidget {
  const _TransitRouteListPage({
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
  State<_TransitRouteListPage> createState() => _TransitRouteListPageState();
}

class _TransitRouteListPageState extends State<_TransitRouteListPage> {
  late Future<List<TransitRouteSummary>> _routes = _load('');

  Future<List<TransitRouteSummary>> _load(String query) async {
    try {
      return await ApiClient.instance.transitRoutes(widget.cityId, query: query);
    } on ApiException catch (error) {
      if (error.statusCode == 401) rethrow;
      final cached =
          await TransitCache.cachedTransitSummaries(widget.cityId, query);
      if (cached != null) return cached;
      rethrow;
    } catch (_) {
      final cached =
          await TransitCache.cachedTransitSummaries(widget.cityId, query);
      if (cached != null) return cached;
      rethrow;
    }
  }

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
              onSubmitted: (value) => LocalDb.instance
                  .addSearchHistory('transit:${widget.cityId}', value),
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
  late final Future<TransitRouteDetail> _detail = _loadDetail();

  Future<TransitRouteDetail> _loadDetail() async {
    try {
      return await ApiClient.instance
          .transitRoute(widget.cityId, widget.routeId);
    } on ApiException catch (error) {
      if (error.statusCode == 401) rethrow;
      final cached = await TransitCache.cachedTransitDetail(
          widget.cityId, widget.routeId);
      if (cached != null) return cached;
      rethrow;
    } catch (_) {
      final cached = await TransitCache.cachedTransitDetail(
          widget.cityId, widget.routeId);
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
