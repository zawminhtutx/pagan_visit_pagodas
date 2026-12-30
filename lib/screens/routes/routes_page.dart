import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/routes/create_custom_route_page.dart';
import 'package:bagan_pilgrimage/screens/routes/route_detail_page.dart';
import 'package:bagan_pilgrimage/widgets/city_transit_card.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/start_trip_section.dart';
import 'package:bagan_pilgrimage/screens/trips/start_trip_map_page.dart';
import 'package:bagan_pilgrimage/screens/trips/saved_trips_page.dart';

class RoutesPage extends StatefulWidget {
  const RoutesPage({super.key, required this.data});
  final BaganData data;

  @override
  State<RoutesPage> createState() => _RoutesPageState();
}

class _RoutesPageState extends State<RoutesPage> {
  // Browsing store: catalog/recommended routes and saved/custom
  // routes for the selected city. It never decides where the user
  // is — current-location features below use GPS instead.
  final _store = JourneyStore();
  late Future<UserJourney> _journey = _store.load();

  /// Current GPS fix (or the last known one). On the Trips screen
  /// the user's current location is authoritative, whichever city
  /// is selected for browsing in Explore.
  LatLng? _current = TripSession.here;

  /// Cities with admin transit lines, discovered from the backend
  /// (`GET /transit/cities`): cached copy first (offline), then a
  /// fresh fetch on every screen load — switching back to Trips
  /// recreates this state, so a newly added city (e.g. Mandalay)
  /// appears without an app restart. Empty (guest / offline with
  /// no cache / fetch failed) still shows the seeded Yangon/
  /// Bangkok/Prague card for the GPS city.
  List<TransitCityIndexEntry> _transitIndex = const [];

  /// City the user is actually in, from GPS. Null with no fix or
  /// no known city nearby — never the selected browsing city.
  TripCity? get _localCity =>
      _current == null ? null : TripSession.nearestKnownCity(_current!);

  /// Transit card to show: current-location city only, and only
  /// when that city actually has transit lines (seeded Yangon YBS /
  /// Bangkok / Prague, or an admin-added city in the backend
  /// index). Selecting Yangon for browsing must not surface YBS
  /// here while the user is somewhere else; with no
  /// current-location transit, no card shows at all.
  TripCity? get _transitCity {
    final local = _localCity;
    if (local == null) return null;
    final entryId = tripsTransitEntryCityIdFor(
      hasCurrentLocation: _current != null,
      currentCityId: local.id,
      currentCityEngName: local.engName,
      index: _transitIndex,
    );
    return entryId == null ? null : local;
  }

  /// Cached city index first, then a fresh fetch; rebuilds only
  /// when the index actually changed, so this never loops.
  Future<void> _loadTransitIndex() async {
    final cached = await TransitCache.cachedCityIndex();
    if (!mounted) return;
    if (cached.isNotEmpty &&
        transitCityIndexSignature(cached) !=
            transitCityIndexSignature(_transitIndex)) {
      setState(() => _transitIndex = cached);
    }
    final fresh = await TransitCache.refreshCityIndex();
    if (!mounted || fresh == null) return;
    if (transitCityIndexSignature(fresh) !=
        transitCityIndexSignature(_transitIndex)) {
      setState(() => _transitIndex = fresh);
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_locate());
    unawaited(_loadTransitIndex());
  }

  Future<void> _locate() async {
    final point = await FreeTripService.currentPointOrNull();
    if (point == null) return;
    TripSession.here = point;
    if (!mounted) return;
    setState(() => _current = point);
  }

  void _refresh() => setState(() {
    _journey = _store.load();
  });

  /// Delete a saved/custom (incl. shared-from-others) route from the
  /// Trips screen after confirmation.
  Future<void> _deleteRoute(UserJourney journey, TravelRoute route) async {
    final catalog = widget.data.routes.any((item) => item.id == route.id);
    final ok = await confirmAction(
      context,
      title: 'ခရီးစဉ်ဖျက်မည်လား',
      message: route.name,
    );
    if (!ok) return;
    if (catalog) {
      await _store.unsaveRoute(journey, route.id);
    } else {
      await _store.removeCustomRoute(journey, route.id);
    }
    if (!mounted) return;
    _refresh();
  }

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
      final extras = journey.placeExtras;
      final customRoutes = journey.customRoutes
          .map(TravelRoute.fromLocalJson)
          .toList();
      final savedRecommended = [
        for (final route in widget.data.routes)
          if (journey.isRouteSaved(route.id)) route,
      ];
      final myRoutes = [...savedRecommended, ...customRoutes];
      return Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton(
          tooltip: 'Start Trip',
          backgroundColor: Brand.terracotta,
          foregroundColor: Brand.cream,
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => StartTripMapPage(data: widget.data),
              ),
            );
            _refresh();
          },
          child: const Icon(Icons.add, size: 30),
        ),
        body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // No Start Trip card here: starting is the floating '+'
          // button, which opens the Start Trip live (ready) map
          // first; the trip only starts from Start on that screen.
          // Only the ongoing-trip card shows in the list.
          StartTripSection(
            data: widget.data,
            onChanged: _refresh,
            hideStartCard: true,
          ),
          // Saved Trips: bookmarked posts (friends' shared trips
          // and my own) in one dedicated screen.
          Card(
            margin: const EdgeInsets.only(bottom: 24),
            child: ListTile(
              leading: const Icon(Icons.bookmark_outline),
              title: Text(context.l10n.savedTripsTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SavedTripsPage(),
                ),
              ),
            ),
          ),
          // Transit lines (Yangon YBS / Bangkok / Prague):
          // current-location city only, hidden when that city has
          // no lines. The Explore browsing selection never adds a
          // card here.
          if (_transitCity != null) ...[
            CityTransitCard(
              city: _transitCity!,
              center: _current,
              isCurrentLocation: true,
              transitIndex: _transitIndex,
            ),
            const SizedBox(height: 24),
          ],
          if (widget.data.routes.isNotEmpty) ...[
            Text(
              'အကြံပြုခရီးစဉ်',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              '${TripSession.city.mmName} အတွက် အသင့်သုံးနိုင်သော ခရီးစဉ်များ',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            for (final route in widget.data.routes)
              RouteSummaryCard(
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
          ] else
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                '${TripSession.city.mmName} အတွက် အကြံပြုခရီးစဉ် မရှိသေးပါ။ ကိုယ်ပိုင်ခရီး ဖန်တီး၍ နေရာများ ထည့်နိုင်သည်။',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.myChoicesTripsTitle,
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
                'ကိုယ်ပိုင်ခရီးစဉ် ဖန်တီး၍ ဤမြို့တွင် သုံးနိုင်သည်။',
              ),
            )
          else
            for (final route in myRoutes)
              RouteSummaryCard(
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
                onDelete: () => _deleteRoute(journey, route),
              ),
        ],
        ),
      );
    },
  );
}

class RouteSummaryCard extends StatelessWidget {
  const RouteSummaryCard({
    super.key,
    required this.route,
    required this.places,
    required this.journey,
    required this.recommended,
    required this.onOpen,
    this.onSave,
    this.onDelete,
  });
  final TravelRoute route;
  final List<Pagoda> places;
  final UserJourney journey;
  final bool recommended;
  final ValueChanged<List<Pagoda>> onOpen;
  final VoidCallback? onSave;
  final VoidCallback? onDelete;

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
                  if (onDelete != null)
                    IconButton(
                      tooltip: 'ဖျက်ရန်',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: onDelete,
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
                '${places.length} နေရာ  •  ရောက်ရှိပြီး ${progress.label}',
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
