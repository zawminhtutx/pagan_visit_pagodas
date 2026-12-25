import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'local_journey_store.dart';
import 'location_service.dart';
import 'route_order.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BaganPilgrimageApp());
}

class BaganPilgrimageApp extends StatelessWidget {
  const BaganPilgrimageApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ပုဂံဘုရားဖူး',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff9b3c20)),
      useMaterial3: true,
    ),
    home: const BaganHomePage(),
  );
}

class BaganHomePage extends StatefulWidget {
  const BaganHomePage({super.key});

  @override
  State<BaganHomePage> createState() => _BaganHomePageState();
}

class _BaganHomePageState extends State<BaganHomePage> {
  late final Future<BaganData> _data = BaganRepository.load();
  int _selectedTab = 0;
  String _query = '';

  @override
  Widget build(BuildContext context) => FutureBuilder<BaganData>(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _LoadError(error: snapshot.error.toString());
      }
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final data = snapshot.data!;
      final pages = [
        _ExplorePage(
          data: data,
          query: _query,
          onQueryChanged: (value) => setState(() => _query = value),
        ),
        _MapPage(data: data),
        _RoutesPage(data: data),
        _MyJourneyPage(data: data),
      ];
      return Scaffold(
        appBar: AppBar(
          title: Text(
            [
              'ပုဂံဘုရားဖူး',
              'မြေပုံ',
              'ခရီးစဉ်များ',
              'ကျွန်ုပ်၏ ဘုရားဖူးမှတ်တမ်း',
            ][_selectedTab],
          ),
        ),
        body: pages[_selectedTab],
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedTab,
          onDestinationSelected: (value) =>
              setState(() => _selectedTab = value),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore),
              label: 'လေ့လာရန်',
            ),
            NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map),
              label: 'မြေပုံ',
            ),
            NavigationDestination(
              icon: Icon(Icons.route_outlined),
              selectedIcon: Icon(Icons.route),
              label: 'ခရီးစဉ်',
            ),
            NavigationDestination(
              icon: Icon(Icons.bookmark_outline),
              selectedIcon: Icon(Icons.bookmark),
              label: 'မှတ်တမ်း',
            ),
          ],
        ),
      );
    },
  );
}

class _ExplorePage extends StatefulWidget {
  const _ExplorePage({
    required this.data,
    required this.query,
    required this.onQueryChanged,
  });
  final BaganData data;
  final String query;
  final ValueChanged<String> onQueryChanged;

  @override
  State<_ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<_ExplorePage> {
  final _location = const LocationService();
  bool _nearby = false;
  bool _locating = false;
  LatLng? _origin;
  String? _locationError;
  UserJourney? _journey;

  @override
  void initState() {
    super.initState();
    JourneyStore().load().then((journey) {
      if (mounted) setState(() => _journey = journey);
    });
  }

  Future<void> _enableNearby() async {
    setState(() {
      _nearby = true;
      _locating = true;
      _locationError = null;
    });
    try {
      final origin = await _location.current();
      if (!mounted) return;
      setState(() {
        _origin = origin;
        _locating = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  List<Pagoda> _places() {
    final extras =
        _journey?.customPlaces.map(Pagoda.fromLocalJson).toList() ?? const [];
    final catalog = widget.data.search(widget.query);
    final custom = extras.where((place) {
      final normalized = widget.query.trim().toLowerCase();
      if (normalized.isEmpty) return true;
      return place.mmName.toLowerCase().contains(normalized) ||
          place.engName.toLowerCase().contains(normalized);
    });
    final seen = <String>{};
    final merged = [
      for (final place in [...catalog, ...custom])
        if (seen.add(place.id)) place,
    ];
    if (_nearby && _origin != null) {
      return widget.data.nearby(merged, _origin!);
    }
    return merged;
  }

  @override
  Widget build(BuildContext context) {
    final places = _places();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SearchBar(
            leading: const Icon(Icons.search),
            hintText: 'ဘုရားအမည်ဖြင့် ရှာရန်',
            onChanged: widget.onQueryChanged,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              FilterChip(
                label: const Text('အားလုံး'),
                selected: !_nearby,
                onSelected: (_) => setState(() {
                  _nearby = false;
                  _locationError = null;
                }),
              ),
              const SizedBox(width: 8),
              FilterChip(
                avatar: _locating
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.near_me_outlined, size: 18),
                label: const Text('အနီးအနား'),
                selected: _nearby,
                onSelected: (_) => _enableNearby(),
              ),
              const Spacer(),
              Text(
                '${places.length} နေရာ',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),
        if (_locationError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              _locationError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: places.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final place = places[index];
              final distance = _nearby && _origin != null && place.point != null
                  ? LocationService.formatDistance(
                      LocationService.metersBetween(_origin!, place.point!),
                    )
                  : null;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                leading: CircleAvatar(
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.secondaryContainer,
                  child: Icon(
                    place.hasLocation
                        ? Icons.temple_buddhist
                        : Icons.location_off_outlined,
                  ),
                ),
                title: Text(place.mmName),
                subtitle: Text(
                  [
                    place.engName,
                    if (distance != null && distance.isNotEmpty) distance,
                  ].where((text) => text.isNotEmpty).join('  •  '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PlaceDetailPage(place: place),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MapPage extends StatefulWidget {
  const _MapPage({required this.data});
  final BaganData data;

  @override
  State<_MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<_MapPage> {
  final _mapController = MapController();
  final _location = const LocationService();
  final _store = JourneyStore();
  late Future<UserJourney> _journey = _store.load();
  double _rotation = 0;
  LatLng? _current;
  bool _locating = false;
  bool _satellite = false;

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
      _mapController.move(current, 15);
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

  @override
  Widget build(BuildContext context) => FutureBuilder<UserJourney>(
    future: _journey,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final journey = snapshot.data!;
      final extras = journey.customPlaces.map(Pagoda.fromLocalJson);
      final places = [
        ...widget.data.places,
        ...extras,
      ].where((place) => place.hasLocation).toList();
      final activeRoute = [
        ...widget.data.routes,
        ...journey.customRoutes.map(TravelRoute.fromLocalJson),
      ].where((route) => journey.isActiveRoute(route.id)).firstOrNull;
      final activePlaces = activeRoute == null
          ? const <Pagoda>[]
          : widget.data.uniquePlaces(
              journey.placeOrderFor(activeRoute.id, activeRoute.placeIds),
              extra: extras,
            );
      return Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(21.165, 94.87),
              initialZoom: 12,
              onMapEvent: (event) {
                final next = event.camera.rotation;
                if ((next - _rotation).abs() > 0.2) {
                  setState(() => _rotation = next);
                }
              },
            ),
            children: [
              _MapBasemap.layer(satellite: _satellite),
              MarkerLayer(
                markers: [
                  for (final place in places)
                    Marker(
                      point: place.point!,
                      width: 112,
                      height: 24,
                      alignment: Alignment.center,
                      rotate: true,
                      child: _PagodaMapPin(
                        name: place.mmName,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PlaceDetailPage(place: place),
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
          if (activeRoute != null)
            Positioned(
              left: 12,
              right: 72,
              top: 12,
              child: Card(
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(activeRoute.name),
                  subtitle: Text(
                    'တိုးတက်မှု ${journey.progressFor(activePlaces.map((place) => place.id)).label}',
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RouteDetailPage(
                          route: activeRoute,
                          places: activePlaces,
                          catalog: widget.data.routes.any(
                            (route) => route.id == activeRoute.id,
                          ),
                        ),
                      ),
                    );
                    setState(() => _journey = _store.load());
                  },
                ),
              ),
            ),
          Positioned(
            right: 12,
            bottom: 40,
            child: Column(
              children: [
                _SatelliteToggleButton(
                  satellite: _satellite,
                  heroTag: 'map-satellite',
                  onPressed: () => setState(() => _satellite = !_satellite),
                ),
                const SizedBox(height: 12),
                _CompassButton(rotation: _rotation, onPressed: _resetNorth),
                const SizedBox(height: 12),
                FloatingActionButton.small(
                  heroTag: 'map-my-location',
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
            child: _MapAttribution(satellite: _satellite),
          ),
        ],
      );
    },
  );
}

class _PagodaMapPin extends StatelessWidget {
  const _PagodaMapPin({required this.name, required this.onTap});
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(11),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 6, 2),
          child: Row(
            children: [
              Icon(Icons.temple_buddhist, size: 12, color: color),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    height: 1.1,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapBasemap {
  static const packageName = 'com.baganpilgrimage.bagan_pilgrimage';
  static const osmUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const satelliteUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

  static TileLayer layer({required bool satellite}) => TileLayer(
    key: ValueKey(satellite),
    urlTemplate: satellite ? satelliteUrl : osmUrl,
    userAgentPackageName: packageName,
    maxNativeZoom: 19,
  );

  static String attribution(bool satellite) => satellite
      ? '© Esri, Maxar, Earthstar Geographics'
      : '© OpenStreetMap contributors';
}

class _MapAttribution extends StatelessWidget {
  const _MapAttribution({required this.satellite});
  final bool satellite;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Text(
        _MapBasemap.attribution(satellite),
        style: const TextStyle(fontSize: 10),
      ),
    ),
  );
}

class _SatelliteToggleButton extends StatelessWidget {
  const _SatelliteToggleButton({
    required this.satellite,
    required this.onPressed,
    required this.heroTag,
  });
  final bool satellite;
  final VoidCallback onPressed;
  final Object heroTag;

  @override
  Widget build(BuildContext context) => FloatingActionButton.small(
    heroTag: heroTag,
    tooltip: satellite ? 'လမ်းမြေပုံ' : 'ဂြိုဟ်တုမြေပုံ',
    onPressed: onPressed,
    child: Icon(satellite ? Icons.map : Icons.satellite_alt),
  );
}

class _CompassButton extends StatelessWidget {
  const _CompassButton({required this.rotation, required this.onPressed});
  final double rotation;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    elevation: 3,
    color: Theme.of(context).colorScheme.surface,
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onPressed,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Tooltip(
          message: 'မြောက်အရပ်',
          child: AnimatedRotation(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            turns: rotation / 360,
            child: const CustomPaint(
              painter: _CompassPainter(),
              size: Size(40, 40),
            ),
          ),
        ),
      ),
    ),
  );
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 4;
    final ring = Paint()
      ..color = const Color(0xff5c4033)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(center, radius, ring);

    final north = ui.Path()
      ..moveTo(center.dx, center.dy - radius + 2)
      ..lineTo(center.dx - 5, center.dy)
      ..lineTo(center.dx + 5, center.dy)
      ..close();
    final south = ui.Path()
      ..moveTo(center.dx, center.dy + radius - 2)
      ..lineTo(center.dx - 5, center.dy)
      ..lineTo(center.dx + 5, center.dy)
      ..close();
    canvas.drawPath(north, Paint()..color = const Color(0xffc62828));
    canvas.drawPath(south, Paint()..color = const Color(0xff90a4ae));

    final text = TextPainter(
      text: const TextSpan(
        text: 'N',
        style: TextStyle(
          color: Color(0xffc62828),
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(center.dx - text.width / 2, 1));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RoutesPage extends StatefulWidget {
  const _RoutesPage({required this.data});
  final BaganData data;

  @override
  State<_RoutesPage> createState() => _RoutesPageState();
}

class _RoutesPageState extends State<_RoutesPage> {
  final _store = JourneyStore();
  late Future<UserJourney> _journey = _store.load();

  void _refresh() => setState(() => _journey = _store.load());

  Future<void> _addCustomRoute(UserJourney journey) async {
    final extras = journey.customPlaces.map(Pagoda.fromLocalJson).toList();
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => CreateCustomRoutePage(
          data: widget.data,
          extraPlaces: extras,
        ),
      ),
    );
    if (result == null) return;
    await _store.addCustomRoute(journey, result);
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${result['name']} ကို သိမ်းပြီးပါပြီ။')),
    );
  }

  Future<void> _openRoute(
    TravelRoute route,
    List<Pagoda> places, {
    required bool catalog,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            RouteDetailPage(route: route, places: places, catalog: catalog),
      ),
    );
    _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<UserJourney>(
    future: _journey,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final journey = snapshot.data!;
      final extras = journey.customPlaces.map(Pagoda.fromLocalJson);
      final customRoutes = journey.customRoutes
          .map(TravelRoute.fromLocalJson)
          .toList();
      final savedRecommended = [
        for (final route in widget.data.routes)
          if (journey.isRouteSaved(route.id)) route,
      ];
      final myRoutes = [...savedRecommended, ...customRoutes];
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'အကြံပြုခရီးစဉ်',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'ပုဂံတွင် အသင့်သုံးနိုင်သော ခရီးစဉ် ၂ ခု',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          for (final route in widget.data.routes)
            _RouteSummaryCard(
              route: route,
              places: widget.data.uniquePlaces(route.placeIds, extra: extras),
              journey: journey,
              recommended: true,
              onOpen: (places) =>
                  _openRoute(route, places, catalog: true),
              onSave: journey.isRouteSaved(route.id)
                  ? null
                  : () async {
                      await _store.saveRoute(journey, route.id);
                      _refresh();
                    },
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'ကျွန်ုပ်ရွေးထားသော ခရီးစဉ်',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _addCustomRoute(journey),
                icon: const Icon(Icons.add),
                label: const Text('ကိုယ်ပိုင်ခရီး'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (myRoutes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'အကြံပြုခရီးစဉ်ကို ရွေးပါ၊ သို့မဟုတ် မှတ်တမ်း tab မှ ကိုယ်ပိုင်ခရီးစဉ် ဖန်တီးပါ။',
              ),
            )
          else
            for (final route in myRoutes)
              _RouteSummaryCard(
                route: route,
                places: widget.data.uniquePlaces(
                  journey.placeOrderFor(route.id, route.placeIds),
                  extra: extras,
                ),
                journey: journey,
                recommended: false,
                onOpen: (places) => _openRoute(
                  route,
                  places,
                  catalog: widget.data.routes.any((item) => item.id == route.id),
                ),
              ),
        ],
      );
    },
  );
}

class _RouteSummaryCard extends StatelessWidget {
  const _RouteSummaryCard({
    required this.route,
    required this.places,
    required this.journey,
    required this.recommended,
    required this.onOpen,
    this.onSave,
  });
  final TravelRoute route;
  final List<Pagoda> places;
  final UserJourney journey;
  final bool recommended;
  final ValueChanged<List<Pagoda>> onOpen;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final progress = journey.progressFor(places.map((place) => place.id));
    final active = journey.isActiveRoute(route.id);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: () => onOpen(places),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    recommended ? Icons.recommend_outlined : Icons.route,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const Spacer(),
                  if (active)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: const Text('စောင့်ကြည့်နေသည်'),
                    ),
                  if (!active && journey.isRouteSaved(route.id) && recommended)
                    const Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text('ရွေးပြီး'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(route.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                route.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(value: progress.fraction),
              const SizedBox(height: 8),
              Text(
                '${places.length} နေရာ  •  တိုးတက်မှု ${progress.label}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              if (onSave != null) ...[
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: onSave,
                  child: const Text('ဤခရီးစဉ်ကို ရွေးမည်'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CreateCustomRoutePage extends StatefulWidget {
  const CreateCustomRoutePage({
    super.key,
    required this.data,
    required this.extraPlaces,
  });
  final BaganData data;
  final List<Pagoda> extraPlaces;

  @override
  State<CreateCustomRoutePage> createState() => _CreateCustomRoutePageState();
}

class _CreateCustomRoutePageState extends State<CreateCustomRoutePage> {
  final _name = TextEditingController();
  final _query = TextEditingController();
  final _selected = <String>{};

  @override
  void dispose() {
    _name.dispose();
    _query.dispose();
    super.dispose();
  }

  List<Pagoda> get _places {
    final seen = <String>{};
    final all = [
      for (final place in [...widget.data.places, ...widget.extraPlaces])
        if (seen.add(place.id)) place,
    ];
    final query = _query.text.trim().toLowerCase();
    if (query.isEmpty) return all;
    return [
      for (final place in all)
        if (place.mmName.toLowerCase().contains(query) ||
            place.engName.toLowerCase().contains(query))
          place,
    ];
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('ခရီးစဉ်အမည် ထည့်ပါ။')));
      return;
    }
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ဘုရားအနည်းဆုံး တစ်ဆူ ရွေးပါ။')),
      );
      return;
    }
    final selected = [
      for (final place in [...widget.data.places, ...widget.extraPlaces])
        if (_selected.contains(place.id)) place,
    ];
    final origin = await const LocationService().currentOrNull();
    final ordered = widget.data.arranged(selected, start: origin);
    if (!mounted) return;
    Navigator.of(context).pop(<String, dynamic>{
      'id': 'local-route-${DateTime.now().microsecondsSinceEpoch}',
      'name': name,
      'description': 'ကိုယ်တိုင်ဖန်တီးထားသော ခရီးစဉ်',
      'placeIds': [for (final place in ordered) place.id],
    });
  }

  @override
  Widget build(BuildContext context) {
    final places = _places;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ကိုယ်ပိုင်ခရီးစဉ်'),
        actions: [TextButton(onPressed: _save, child: const Text('သိမ်းမည်'))],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'ခရီးစဉ်အမည် *',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'ဘုရားရှာရန်',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('ရွေးထားသောနေရာ ${_selected.length} ခု'),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: places.length,
              itemBuilder: (context, index) {
                final place = places[index];
                return CheckboxListTile(
                  value: _selected.contains(place.id),
                  title: Text(place.mmName),
                  subtitle: Text(place.engName),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _selected.add(place.id);
                    } else {
                      _selected.remove(place.id);
                    }
                  }),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: _save,
            child: Text('သိမ်းမည်  (${_selected.length} နေရာ)'),
          ),
        ),
      ),
    );
  }
}

class AddCustomPlacePage extends StatefulWidget {
  const AddCustomPlacePage({super.key});

  @override
  State<AddCustomPlacePage> createState() => _AddCustomPlacePageState();
}

class _AddCustomPlacePageState extends State<AddCustomPlacePage> {
  static const _baganCenter = LatLng(21.165, 94.87);

  final _mm = TextEditingController();
  final _en = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _history = TextEditingController();
  final _mapController = MapController();
  final _location = const LocationService();
  LatLng _point = _baganCenter;
  bool _mapReady = false;
  bool _locating = true;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    _fillFromGps();
  }

  @override
  void dispose() {
    _mm.dispose();
    _en.dispose();
    _lat.dispose();
    _lng.dispose();
    _history.dispose();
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
    _mapController.move(point, 16);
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

  void _save() {
    final name = _mm.text.trim();
    final latitude = double.tryParse(_lat.text.trim());
    final longitude = double.tryParse(_lng.text.trim());
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('မြန်မာအမည် ထည့်ပါ။')));
      return;
    }
    if (latitude == null || longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Latitude နှင့် Longitude ထည့်ပါ။')),
      );
      return;
    }
    Navigator.of(context).pop(<String, dynamic>{
      'id': 'local-${DateTime.now().microsecondsSinceEpoch}',
      'mmName': name,
      'engName': _en.text.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'description': _history.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ဘုရားအသစ်ထည့်ရန်'),
        actions: [TextButton(onPressed: _save, child: const Text('သိမ်းမည်'))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          TextField(
            controller: _mm,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'မြန်မာအမည် *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _en,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'English အမည်',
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
            decoration: const InputDecoration(
              labelText: 'Latitude *',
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
            decoration: const InputDecoration(
              labelText: 'Longitude *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 220,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _point,
                      initialZoom: 16,
                      onMapReady: () {
                        _mapReady = true;
                        _moveMap(_point);
                      },
                      onTap: (_, point) => _applyPoint(
                        point,
                        fillFields: true,
                        moveMap: false,
                      ),
                    ),
                    children: [
                      _MapBasemap.layer(satellite: false),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _point,
                            width: 36,
                            height: 36,
                            child: Icon(
                              Icons.temple_buddhist,
                              color: Theme.of(context).colorScheme.primary,
                              size: 32,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: FloatingActionButton.small(
                      heroTag: 'add-place-gps',
                      tooltip: 'လက်ရှိတည်နေရာ',
                      onPressed: _locating ? null : _fillFromGps,
                      child: _locating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _locationError == null
                ? 'လက်ရှိတည်နေရာကို မြေပုံပေါ်မှာ ပြထားသည်။ နေရာရွှေ့ချင်ရင် မြေပုံကို နှိပ်ပါ။'
                : _locationError!,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _history,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'သမိုင်း / အကြောင်းအရာ',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(onPressed: _save, child: const Text('သိမ်းမည်')),
        ),
      ),
    );
  }
}

class _MyJourneyPage extends StatefulWidget {
  const _MyJourneyPage({required this.data});
  final BaganData data;

  @override
  State<_MyJourneyPage> createState() => _MyJourneyPageState();
}

class _MyJourneyPageState extends State<_MyJourneyPage> {
  final _store = JourneyStore();
  late Future<UserJourney> _journey = _store.load();

  void _refresh() => setState(() => _journey = _store.load());

  Future<void> _addPlace(UserJourney current) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const AddCustomPlacePage()),
    );
    if (result == null) return;
    await _store.addCustomPlace(current, result);
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${result['mmName']} ကို သိမ်းပြီးပါပြီ။')),
    );
  }

  Future<void> _addRoute(UserJourney current) async {
    final extras = current.customPlaces.map(Pagoda.fromLocalJson).toList();
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            CreateCustomRoutePage(data: widget.data, extraPlaces: extras),
      ),
    );
    if (result == null) return;
    await _store.addCustomRoute(current, result);
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${result['name']} ကို သိမ်းပြီးပါပြီ။')),
    );
  }

  Future<void> _confirmDelete({
    required String title,
    required Future<void> Function() onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('မလုပ်တော့ပါ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ဖျက်မည်'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await onConfirm();
      _refresh();
    }
  }

  Future<void> _exportBackup() async {
    final raw = await _store.exportRaw();
    await Clipboard.setData(ClipboardData(text: raw));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Backup ကို clipboard သို့ ကူးယူပြီးပါပြီ။')),
    );
  }

  Future<void> _importBackup() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Backup ပြန်သွင်းရန်'),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: 'bagan_user_data.json အကြောင်းအရာကို ကူးထည့်ပါ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('မလုပ်တော့ပါ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('သွင်းမည်'),
          ),
        ],
      ),
    );
    if (result == null || result.trim().isEmpty) return;
    try {
      await _store.importRaw(result);
      _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup ပြန်သွင်းပြီးပါပြီ။')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup JSON ပုံစံမမှန်ပါ။')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<UserJourney>(
    future: _journey,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final journey = snapshot.data!;
      final customPlaces = journey.customPlaces
          .map(Pagoda.fromLocalJson)
          .toList();
      final customRoutes = journey.customRoutes
          .map(TravelRoute.fromLocalJson)
          .toList();
      final visited = widget.data.uniquePlaces(
        journey.visitedPlaceIds.toList().reversed,
        extra: customPlaces,
      );
      final favorites = widget.data.uniquePlaces(
        journey.favoritePlaceIds.toList().reversed,
        extra: customPlaces,
      );
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _JourneyCount(
                  icon: Icons.check_circle_outline,
                  label: 'ဖူးပြီး',
                  count: visited.length,
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PlaceHistoryPage(
                          title: 'ဖူးပြီးသောဘုရားများ',
                          data: widget.data,
                          favorites: false,
                        ),
                      ),
                    );
                    _refresh();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _JourneyCount(
                  icon: Icons.favorite_border,
                  label: 'သိမ်းထား',
                  count: favorites.length,
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PlaceHistoryPage(
                          title: 'သိမ်းထားသောနေရာများ',
                          data: widget.data,
                          favorites: true,
                        ),
                      ),
                    );
                    _refresh();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addPlace(journey),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('ဘုရားထည့်ရန်'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addRoute(journey),
                  icon: const Icon(Icons.add_road),
                  label: const Text('ကိုယ်ပိုင်ခရီး'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _JourneySection(
            title: 'ဖူးပြီးသောဘုရားများ',
            places: visited,
            onChanged: _refresh,
          ),
          const SizedBox(height: 20),
          _JourneySection(
            title: 'ကိုယ်တိုင်ထည့်ထားသောဘုရားများ',
            places: customPlaces,
            onChanged: _refresh,
            onDelete: (place) => _confirmDelete(
              title: '${place.mmName} ကို ဖျက်မည်လား',
              onConfirm: () => _store.removeCustomPlace(journey, place.id),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'ကျွန်ုပ်ရွေးထားသော ခရီးစဉ်',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          ...[
            for (final route in widget.data.routes)
              if (journey.isRouteSaved(route.id)) route,
            ...customRoutes,
          ].map((route) {
            final catalog = widget.data.routes.any((item) => item.id == route.id);
            final places = widget.data.uniquePlaces(
              journey.placeOrderFor(route.id, route.placeIds),
              extra: customPlaces,
            );
            final progress = journey.progressFor(places.map((place) => place.id));
            return ListTile(
              leading: Icon(
                journey.isActiveRoute(route.id)
                    ? Icons.flag
                    : Icons.route,
              ),
              title: Text(route.name),
              subtitle: Text(
                '${places.length} နေရာ  •  တိုးတက်မှု ${progress.label}',
              ),
              trailing: IconButton(
                tooltip: catalog ? 'ရွေးထားမှုဖျက်ရန်' : 'ဖျက်ရန်',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _confirmDelete(
                  title: 'ခရီးစဉ်ဖျက်မည်လား',
                  onConfirm: catalog
                      ? () => _store.unsaveRoute(journey, route.id)
                      : () => _store.removeCustomRoute(journey, route.id),
                ),
              ),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => RouteDetailPage(
                      route: route,
                      places: places,
                      catalog: catalog,
                    ),
                  ),
                );
                _refresh();
              },
            );
          }),
          const SizedBox(height: 20),
          _JourneySection(
            title: 'သိမ်းထားသောနေရာများ',
            places: favorites,
            onChanged: _refresh,
          ),
          const SizedBox(height: 24),
          Text('Backup', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _exportBackup,
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Backup ထုတ်ရန်'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _importBackup,
                  icon: const Icon(Icons.paste_outlined),
                  label: const Text('ပြန်သွင်းရန်'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'အချက်အလက်များကို ဤဖုန်း၏ bagan_user_data.json တွင်သာ သိမ်းထားပါသည်။',
          ),
        ],
      );
    },
  );
}

class PlaceHistoryPage extends StatefulWidget {
  const PlaceHistoryPage({
    super.key,
    required this.title,
    required this.data,
    required this.favorites,
  });
  final String title;
  final BaganData data;
  final bool favorites;

  @override
  State<PlaceHistoryPage> createState() => _PlaceHistoryPageState();
}

class _PlaceHistoryPageState extends State<PlaceHistoryPage> {
  final _store = JourneyStore();
  late Future<UserJourney> _journey = _store.load();

  void _refresh() => setState(() => _journey = _store.load());

  @override
  Widget build(BuildContext context) => FutureBuilder<UserJourney>(
    future: _journey,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return Scaffold(
          appBar: AppBar(title: Text(widget.title)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      final journey = snapshot.data!;
      final extras = journey.customPlaces.map(Pagoda.fromLocalJson);
      final ids = widget.favorites
          ? journey.favoritePlaceIds
          : journey.visitedPlaceIds;
      final places = widget.data.uniquePlaces(ids.toList().reversed, extra: extras);
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: places.isEmpty
            ? Center(
                child: Text(
                  widget.favorites
                      ? 'သိမ်းထားသောနေရာ မရှိသေးပါ။'
                      : 'ဖူးပြီးသောဘုရား မရှိသေးပါ။',
                ),
              )
            : ListView.separated(
                itemCount: places.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final place = places[index];
                  return ListTile(
                    leading: Icon(
                      widget.favorites
                          ? Icons.favorite
                          : Icons.check_circle_outline,
                    ),
                    title: Text(place.mmName),
                    subtitle: Text(place.engName),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PlaceDetailPage(place: place),
                        ),
                      );
                      _refresh();
                    },
                  );
                },
              ),
      );
    },
  );
}

class _JourneyCount extends StatelessWidget {
  const _JourneyCount({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon),
            const SizedBox(height: 8),
            Text('$count', style: Theme.of(context).textTheme.headlineSmall),
            Text(label),
            const SizedBox(height: 4),
            Text(
              'စာရင်းကြည့်ရန်',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    ),
  );
}

class _JourneySection extends StatelessWidget {
  const _JourneySection({
    required this.title,
    required this.places,
    required this.onChanged,
    this.onDelete,
  });
  final String title;
  final List<Pagoda> places;
  final VoidCallback onChanged;
  final ValueChanged<Pagoda>? onDelete;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      if (places.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('မရှိသေးပါ။'),
        )
      else
        ...places.map(
          (place) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.temple_buddhist_outlined),
            title: Text(place.mmName),
            subtitle: Text(place.engName),
            trailing: onDelete == null
                ? null
                : IconButton(
                    tooltip: 'ဖျက်ရန်',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => onDelete!(place),
                  ),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PlaceDetailPage(place: place),
                ),
              );
              onChanged();
            },
          ),
        ),
    ],
  );
}

class PlaceDetailPage extends StatelessWidget {
  const PlaceDetailPage({super.key, required this.place});
  final Pagoda place;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(place.mmName)),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Icon(
          Icons.temple_buddhist,
          size: 56,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(place.mmName, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(place.engName, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 24),
        _LocationCard(place: place),
        const SizedBox(height: 12),
        _PlaceActions(placeId: place.id),
        const SizedBox(height: 24),
        _PersonalContent(place: place),
      ],
    ),
  );
}

class _PersonalContent extends StatefulWidget {
  const _PersonalContent({required this.place});
  final Pagoda place;

  @override
  State<_PersonalContent> createState() => _PersonalContentState();
}

class _PersonalContentState extends State<_PersonalContent> {
  final _store = JourneyStore();
  UserJourney? _journey;

  @override
  void initState() {
    super.initState();
    _store.load().then((journey) {
      if (mounted) setState(() => _journey = journey);
    });
  }

  Future<void> _edit({required bool history}) async {
    final current = _journey;
    if (current == null) return;
    final controller = TextEditingController(
      text: history
          ? current.historyOverrides[widget.place.id] ??
                widget.place.description ??
                ''
          : current.notes[widget.place.id] ?? '',
    );
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(history ? 'သမိုင်းပြင်ဆင်ရန်' : 'ကိုယ်ပိုင်မှတ်စု'),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('မလုပ်တော့ပါ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('သိမ်းမည်'),
          ),
        ],
      ),
    );
    if (result == null) return;
    final updated = history
        ? await _store.saveHistoryOverride(current, widget.place.id, result)
        : await _store.saveNote(current, widget.place.id, result);
    if (mounted) setState(() => _journey = updated);
  }

  @override
  Widget build(BuildContext context) {
    final journey = _journey;
    if (journey == null) return const SizedBox.shrink();
    final history =
        journey.historyOverrides[widget.place.id] ?? widget.place.description;
    final note = journey.notes[widget.place.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'သမိုင်းနှင့် အကြောင်းအရာ',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Spacer(),
            IconButton(
              onPressed: () => _edit(history: true),
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'သမိုင်းပြင်ဆင်ရန်',
            ),
          ],
        ),
        Text(
          history?.trim().isNotEmpty == true
              ? history!
              : 'ဤနေရာအတွက် သမိုင်းအချက်အလက် မထည့်သွင်းရသေးပါ။',
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Text(
              'ကိုယ်ပိုင်မှတ်စု',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Spacer(),
            IconButton(
              onPressed: () => _edit(history: false),
              icon: const Icon(Icons.edit_note),
              tooltip: 'မှတ်စုရေးရန်',
            ),
          ],
        ),
        Text(note?.trim().isNotEmpty == true ? note! : 'မှတ်စုမရှိသေးပါ။'),
      ],
    );
  }
}

class _PlaceActions extends StatefulWidget {
  const _PlaceActions({required this.placeId});
  final String placeId;

  @override
  State<_PlaceActions> createState() => _PlaceActionsState();
}

class _PlaceActionsState extends State<_PlaceActions> {
  final _store = JourneyStore();
  UserJourney? _journey;

  @override
  void initState() {
    super.initState();
    _store.load().then((journey) {
      if (mounted) setState(() => _journey = journey);
    });
  }

  Future<void> _toggle({required bool visited}) async {
    final current = _journey;
    if (current == null) return;
    final updated = visited
        ? await _store.toggleVisited(current, widget.placeId)
        : await _store.toggleFavorite(current, widget.placeId);
    if (mounted) setState(() => _journey = updated);
  }

  @override
  Widget build(BuildContext context) {
    final journey = _journey;
    if (journey == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(8),
          child: CircularProgressIndicator(),
        ),
      );
    }
    final visited = journey.isVisited(widget.placeId);
    final favorite = journey.isFavorite(widget.placeId);
    return Row(
      children: [
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => _toggle(visited: true),
            icon: Icon(
              visited ? Icons.check_circle : Icons.check_circle_outline,
            ),
            label: Text(visited ? 'ဖူးပြီးပါပြီ' : 'ဖူးပြီးပြီ'),
          ),
        ),
        const SizedBox(width: 12),
        IconButton.filledTonal(
          tooltip: favorite ? 'သိမ်းထားမှုဖျက်ရန်' : 'သိမ်းရန်',
          onPressed: () => _toggle(visited: false),
          icon: Icon(favorite ? Icons.favorite : Icons.favorite_border),
        ),
      ],
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.place});
  final Pagoda place;
  @override
  Widget build(BuildContext context) {
    final text = place.hasLocation
        ? '${place.latitude!.toStringAsFixed(5)}, ${place.longitude!.toStringAsFixed(5)}'
        : 'တည်နေရာအချက်အလက် မရရှိသေးပါ';
    return Card(
      child: ListTile(
        leading: Icon(
          place.hasLocation
              ? Icons.location_on_outlined
              : Icons.location_off_outlined,
        ),
        title: const Text('တည်နေရာ'),
        subtitle: Text(text),
        trailing: place.hasLocation ? const Icon(Icons.directions) : null,
        onTap: place.hasLocation
            ? () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NavigationRoutePage(destination: place),
                ),
              )
            : null,
      ),
    );
  }
}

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
        title: Text('${widget.destination.mmName} သို့ လမ်းညွှန်'),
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
                  ),
                  children: [
                    _MapBasemap.layer(satellite: _satellite),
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
                          child: const Icon(
                            Icons.temple_buddhist,
                            color: Colors.deepOrange,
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
                  child: _SatelliteToggleButton(
                    satellite: _satellite,
                    heroTag: 'nav-satellite',
                    onPressed: () => setState(() => _satellite = !_satellite),
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: _MapAttribution(satellite: _satellite),
                ),
              ],
            ),
    );
  }
}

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
  UserJourney? _journey;
  late List<Pagoda> _places = widget.places;
  bool _optimizing = false;
  bool _satellite = false;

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
    if (mounted) setState(() => _journey = next);
  }

  Future<void> _toggleVisited(String placeId) async {
    final current = _journey;
    if (current == null) return;
    final updated = await _store.toggleVisited(current, placeId);
    if (mounted) setState(() => _journey = updated);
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.route.name)),
      body: ListView.separated(
        itemCount: _places.length + 3,
        separatorBuilder: (_, index) =>
            index < 3 ? const SizedBox.shrink() : const Divider(height: 1),
        itemBuilder: (context, index) {
          if (index == 0) {
            if (mapped.isEmpty) return const SizedBox.shrink();
            final points = [for (final place in mapped) place.point!];
            return SizedBox(
              height: 240,
              child: Stack(
                children: [
                  FlutterMap(
                    options: MapOptions(
                      initialCameraFit: CameraFit.coordinates(
                        coordinates: points,
                        padding: const EdgeInsets.all(36),
                      ),
                    ),
                    children: [
                      _MapBasemap.layer(satellite: _satellite),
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
                              width: 36,
                              height: 36,
                              child: CircleAvatar(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primary,
                                foregroundColor: Theme.of(
                                  context,
                                ).colorScheme.onPrimary,
                                child: Text('${i + 1}'),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: _SatelliteToggleButton(
                      satellite: _satellite,
                      heroTag: 'route-satellite',
                      onPressed: () => setState(() => _satellite = !_satellite),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: _MapAttribution(satellite: _satellite),
                  ),
                ],
              ),
            );
          }
          if (index == 1) {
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
                          : 'ဖူးပြီးသောနေရာကို ရှေ့မှာထားပြီး ကျန်တာကို အနီးဆုံးအစဉ်အတိုင်း စီထားသည်။',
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
                      FilledButton(
                        onPressed: _toggleActive,
                        child: Text(
                          journey?.isActiveRoute(widget.route.id) == true
                              ? 'စောင့်ကြည့်မှု ရပ်မည်'
                              : 'ခရီးစဉ် စတင်မည်',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }
          if (index == 2) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(widget.route.description),
            );
          }
          final placeIndex = index - 3;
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
              tooltip: visited ? 'ဖူးပြီးမှု ဖျက်ရန်' : 'ဖူးပြီးပြီ',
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
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error});
  final String error;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Data ဖတ်၍မရပါ။\n$error', textAlign: TextAlign.center),
      ),
    ),
  );
}

class BaganRepository {
  static Future<BaganData> load() async {
    final source = await rootBundle.loadString('BaganMap.json');
    final json = jsonDecode(source) as Map<String, dynamic>;
    final descriptions = <String, String?>{
      for (final raw in json['Tbl_BaganMapInfoDetailData'] as List<dynamic>)
        (raw as Map<String, dynamic>)['Id'] as String:
            raw['Description'] as String?,
    };
    final places = (json['Tbl_BaganMapInfoData'] as List<dynamic>).map((raw) {
      final item = raw as Map<String, dynamic>;
      return Pagoda.fromJson(item, descriptions[item['Id'] as String]);
    }).toList();
    final routes = (json['Tbl_TravelRouteListData'] as List<dynamic>)
        .map((raw) => TravelRoute.fromJson(raw as Map<String, dynamic>))
        .toList();
    return BaganData(places: places, routes: routes);
  }
}

class BaganData {
  BaganData({required this.places, required this.routes})
    : _placesById = {for (final place in places) place.id: place};
  final List<Pagoda> places;
  final List<TravelRoute> routes;
  final Map<String, Pagoda> _placesById;
  Pagoda? placeById(String id) => _placesById[id];

  List<Pagoda> arranged(Iterable<Pagoda> places, {LatLng? start}) =>
      RouteOrder.arrange(places, pointOf: (place) => place.point, start: start);

  List<Pagoda> nearby(Iterable<Pagoda> places, LatLng origin) {
    final ranked = [
      for (final place in places)
        if (place.point case final point?)
          (place: place, meters: LocationService.metersBetween(origin, point)),
    ]..sort((a, b) => a.meters.compareTo(b.meters));
    return [for (final item in ranked) item.place];
  }

  List<Pagoda> uniquePlaces(
    Iterable<String> ids, {
    Iterable<Pagoda> extra = const [],
  }) {
    final extras = {for (final place in extra) place.id: place};
    final seen = <String>{};
    return [
      for (final id in ids)
        if (seen.add(id)) ?(placeById(id) ?? extras[id]),
    ];
  }

  List<Pagoda> search(String query) {
    final normalized = query.trim().toLowerCase();
    return normalized.isEmpty
        ? places
        : places
              .where(
                (place) =>
                    place.mmName.toLowerCase().contains(normalized) ||
                    place.engName.toLowerCase().contains(normalized),
              )
              .toList();
  }
}

class Pagoda {
  const Pagoda({
    required this.id,
    required this.mmName,
    required this.engName,
    required this.latitude,
    required this.longitude,
    this.description,
  });
  factory Pagoda.fromJson(Map<String, dynamic> json, String? description) =>
      Pagoda(
        id: json['Id'] as String,
        mmName: json['PagodaMmName'] as String,
        engName: json['PagodaEngName'] as String,
        latitude: (json['Latitude'] as num?)?.toDouble(),
        longitude: (json['Longitude'] as num?)?.toDouble(),
        description: description,
      );
  factory Pagoda.fromLocalJson(Map<String, dynamic> json) => Pagoda(
    id: json['id'] as String,
    mmName: json['mmName'] as String,
    engName: json['engName'] as String? ?? '',
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    description: json['description'] as String?,
  );
  final String id;
  final String mmName;
  final String engName;
  final double? latitude;
  final double? longitude;
  final String? description;
  bool get hasLocation =>
      latitude != null && longitude != null && latitude != 0 && longitude != 0;
  LatLng? get point =>
      hasLocation ? LatLng(latitude!, longitude!) : null;
}

class OsrmRoute {
  const OsrmRoute({required this.points, required this.distanceKm});

  final List<LatLng> points;
  final double distanceKm;

  static OsrmRoute parse(String body) {
    final json = jsonDecode(body);
    if (json is! Map<String, dynamic> ||
        json['code'] != 'Ok' ||
        json['routes'] is! List ||
        (json['routes'] as List).isEmpty) {
      throw Exception('Route service မရရှိသေးပါ။');
    }
    final route = (json['routes'] as List).first as Map<String, dynamic>;
    final coordinates =
        (route['geometry'] as Map<String, dynamic>)['coordinates']
            as List<dynamic>;
    final points = [
      for (final item in coordinates)
        LatLng(
          ((item as List<dynamic>)[1] as num).toDouble(),
          (item[0] as num).toDouble(),
        ),
    ];
    if (points.isEmpty) {
      throw Exception('Route service မရရှိသေးပါ။');
    }
    return OsrmRoute(
      points: points,
      distanceKm: (route['distance'] as num).toDouble() / 1000,
    );
  }
}

class TravelRoute {
  const TravelRoute({
    required this.id,
    required this.name,
    required this.description,
    required this.placeIds,
  });
  factory TravelRoute.fromJson(Map<String, dynamic> json) => TravelRoute(
    id: json['TravelRouteId'] as String,
    name: json['TravelRouteName'] as String,
    description: json['TravelRouteDescription'] as String,
    placeIds: (json['PagodaList'] as List<dynamic>).cast<String>(),
  );
  factory TravelRoute.fromLocalJson(Map<String, dynamic> json) => TravelRoute(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    placeIds: [
      for (final id in json['placeIds'] as List<dynamic>? ?? const [])
        id.toString(),
    ],
  );
  final String id;
  final String name;
  final String description;
  final List<String> placeIds;
}
