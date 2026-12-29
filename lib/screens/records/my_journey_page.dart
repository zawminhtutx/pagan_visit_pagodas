import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/explore/place_filter.dart';
import 'package:bagan_pilgrimage/screens/places/add_custom_place_page.dart';
import 'package:bagan_pilgrimage/screens/records/saved_places_page.dart';
import 'package:bagan_pilgrimage/screens/records/saved_routes_page.dart';
import 'package:bagan_pilgrimage/screens/routes/create_custom_route_page.dart';
import 'package:bagan_pilgrimage/screens/social/social_hub_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_logs_page.dart';
import 'package:bagan_pilgrimage/widgets/journey_tiles.dart';

class MyJourneyPage extends StatefulWidget {
  const MyJourneyPage({super.key, required this.data});
  final BaganData data;

  @override
  State<MyJourneyPage> createState() => _MyJourneyPageState();
}

class _MyJourneyPageState extends State<MyJourneyPage> {
  final _store = JourneyStore();
  late Future<({AppUserData app, RecommendedPlacesData? recommended})>
  _loadFuture = _load();
  int _postCount = 0;

  /// Selected-city journey for add-place/route, plus every city's
  /// marks and the cached recommended dataset so the saved-places
  /// count includes သွားချင်သည် / ရောက်ပြီး marks made on
  /// recommended places in any city/country, not just Bagan.
  Future<({AppUserData app, RecommendedPlacesData? recommended})>
  _load() async {
    final app = await JourneyStore.loadApp();
    RecommendedPlacesData? recommended;
    try {
      recommended = await RecommendedPlacesStore.load();
    } catch (_) {
      // Mark snapshots still resolve the count offline.
    }
    return (app: app, recommended: recommended);
  }

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  void _loadPosts() {
    JourneyStore.loadApp().then((app) {
      if (mounted) setState(() => _postCount = app.posts.length);
    });
  }

  void _refresh() {
    setState(() => _loadFuture = _load());
    _loadPosts();
  }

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

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<({AppUserData app, RecommendedPlacesData? recommended})>(
        future: _loadFuture,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final app = snapshot.data!.app;
      final journey = app.journeyFor(_store.cityId);
      final customRoutes = journey.customRoutes
          .map(TravelRoute.fromLocalJson)
          .toList();
      final isMy = Localizations.localeOf(context).languageCode == 'my';
      final marks = aggregateJourneyMarks(
        app.cities,
        preferredCityId: _store.cityId,
      );
      final extra = [
        for (final place
            in snapshot.data!.recommended?.places ??
                const <RecommendedPlace>[])
          place.toPagoda(isMy: isMy),
        ...marks.customPlaces,
      ];
      final visited = resolveMarkedPlaces(
        widget.data,
        marks.visitedIds,
        extra: extra,
      );
      final favorites = resolveMarkedPlaces(
        widget.data,
        marks.favoriteIds,
        extra: extra,
      );
      final customPlaces = marks.customPlaces;
      final savedRoutes = [
        for (final route in widget.data.routes)
          if (journey.isRouteSaved(route.id)) route,
        ...customRoutes,
      ];
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addPlace(journey),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('နေရာထည့်ရန်'),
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
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 186,
            children: [
              JourneyCount(
                icon: Icons.place_outlined,
                label: 'မှတ်ထားသော နေရာများ',
                count: {
                  ...visited.map((place) => place.id),
                  ...customPlaces
                      .where(
                        (place) =>
                            !place.isAutoRouteWaypoint &&
                            !place.isRecommendedSnapshot,
                      )
                      .map((place) => place.id),
                  ...favorites.map((place) => place.id),
                }.length,
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SavedPlacesPage(data: widget.data),
                    ),
                  );
                  _refresh();
                },
              ),
              JourneyCount(
                icon: Icons.route,
                label: 'ရွေးထားသော ခရီးစဉ်များ',
                count: savedRoutes.length,
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SavedRoutesPage(data: widget.data),
                    ),
                  );
                  _refresh();
                },
              ),
              JourneyCount(
                icon: Icons.public,
                label: 'ခရီးပို့စ် / Timeline',
                count: _postCount,
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SocialHubPage(data: widget.data),
                    ),
                  );
                  _refresh();
                },
              ),
              JourneyCount(
                icon: Icons.directions_walk,
                label: 'ခရီးထွက်မှတ်တမ်း',
                count: journey.tripLogs.length,
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => TripLogsPage(data: widget.data),
                    ),
                  );
                  _refresh();
                },
              ),
            ],
          ),
        ],
      );
    },
  );
}
