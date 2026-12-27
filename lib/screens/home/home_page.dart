import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/city/city_select_page.dart';
import 'package:bagan_pilgrimage/screens/explore/explore_page.dart';
import 'package:bagan_pilgrimage/screens/home/welcome_page.dart';
import 'package:bagan_pilgrimage/screens/map/map_page.dart';
import 'package:bagan_pilgrimage/screens/records/my_journey_page.dart';
import 'package:bagan_pilgrimage/screens/routes/routes_page.dart';
import 'package:bagan_pilgrimage/screens/social/live_map_page.dart';
import 'package:bagan_pilgrimage/screens/social/notifications_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/screens/video/videos_page.dart';
import 'package:bagan_pilgrimage/widgets/google_logo.dart';
import 'package:bagan_pilgrimage/widgets/load_error.dart';
import 'package:bagan_pilgrimage/widgets/profile_avatar.dart';

class BaganHomePage extends StatefulWidget {
  const BaganHomePage({super.key});

  @override
  State<BaganHomePage> createState() => _BaganHomePageState();
}

class _BaganHomePageState extends State<BaganHomePage> {
  late Future<BaganData> _data = BaganRepository.loadLocal();
  int _selectedTab = 0;
  String _query = '';
  TripCity _city = TripSession.city;

  @override
  void initState() {
    super.initState();
    LiveTripTracker.instance.addListener(_onLiveTrip);
    AppSettings.instance.addListener(_onAccount);
    unawaited(_loadInitialCity());
    BaganRepository.refreshRemote().then((data) {
      if (data == null || !mounted) return;
      setState(() => _data = Future.value(data));
    });
  }

  @override
  void dispose() {
    LiveTripTracker.instance.removeListener(_onLiveTrip);
    AppSettings.instance.removeListener(_onAccount);
    super.dispose();
  }

  void _onLiveTrip() {
    if (mounted) setState(() {});
  }

  void _onAccount() {
    if (mounted) setState(() {});
  }

  Future<void> _loadInitialCity() async {
    try {
      final app = await JourneyStore.loadApp();
      if (!mounted) return;
      if (app.hasSelectedCity) {
        final city = cityById(app.activeCityId);
        if (city != null) {
          TripSession.city = city;
          setState(() => _city = city);
        }
      } else {
        TripSession.clearCity();
        setState(() => _city = TripSession.city);
      }
    } catch (_) {
      // Keep the default city; auto-detect below may still select one.
    }
    // After the stored selection is applied, so a detection result is
    // never overwritten by it. Fire-and-forget: runs once per session,
    // skips manual choices, and fails silently (see LocationAutoDetect).
    unawaited(_autoDetectLocation());
  }

  Future<void> _autoDetectLocation() async {
    final previousCityId = _city.id;
    final hadCity = TripSession.hasCity;
    final result = await LocationAutoDetect.run();
    if (!mounted) return;
    switch (result.outcome) {
      case LocationAutoDetectOutcome.selected:
        final city = result.city;
        if (city == null) return;
        final changed = !hadCity || city.id != previousCityId;
        setState(() => _city = city);
        if (changed) {
          final name = AppSettings.instance.localeCode == 'en' &&
                  city.engName.isNotEmpty
              ? city.engName
              : (city.mmName.isNotEmpty ? city.mmName : city.engName);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.autoDetectedCity(name))),
          );
        }
      case LocationAutoDetectOutcome.countryUnavailable:
        final name = result.countryName.trim();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.countryNotAvailableYet(
                name.isEmpty ? context.l10n.yourCountry : name,
              ),
            ),
          ),
        );
      case LocationAutoDetectOutcome.skipped:
      case LocationAutoDetectOutcome.failed:
        return;
    }
  }

  Future<void> _resumeLiveTrip(BaganData bagan) async {
    final tracker = LiveTripTracker.instance;
    final log = tracker.log;
    if (log == null || !log.isOpen) return;
    final city = cityById(tracker.cityId ?? TripSession.city.id);
    if (city != null && city.id != _city.id) {
      TripSession.city = city;
      await JourneyStore.setActiveCity(city.id);
      if (mounted) setState(() => _city = city);
    }
    final journey = await JourneyStore(city?.id).load();
    TravelRoute? route;
    for (final item in bagan.routes) {
      if (item.id == log.routeId) {
        route = item;
        break;
      }
    }
    if (route == null) {
      for (final raw in journey.customRoutes) {
        final item = TravelRoute.fromLocalJson(raw);
        if (item.id == log.routeId) {
          route = item;
          break;
        }
      }
    }
    route ??= TravelRoute(
      id: log.routeId,
      name: log.routeName,
      description: '',
      placeIds: const [],
    );
    final opened = route;
    final extras = journey.customPlaces.map(Pagoda.fromLocalJson).toList();
    await tracker.attach(log, cityId: city?.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TripTrackingPage(
          route: opened,
          places: bagan.uniquePlaces(opened.placeIds, extra: extras),
        ),
      ),
    );
  }

  BaganData _catalog(BaganData bagan) => bagan.forCity(_city.id);

  Future<void> _pickCity() async {
    final city = await Navigator.of(context).push<TripCity>(
      MaterialPageRoute(builder: (_) => const CitySelectPage()),
    );
    if (city == null || !mounted) return;
    TripSession.city = city;
    // A hand-picked city locks out GPS auto-detect until the user turns
    // auto-detect back on in Settings.
    await AppSettings.instance.setManualCountryCitySelection(true);
    await JourneyStore.setActiveCity(city.id);
    if (mounted) {
      setState(() {
        _city = city;
        _query = '';
      });
    }
  }

  Widget _barIcon({
    required String tooltip,
    required IconData icon,
    double size = 22,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const Size(40, 40),
        padding: const EdgeInsets.all(8),
      ),
      icon: Icon(icon, size: size),
      onPressed: onPressed,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<BaganData>(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return LoadError(error: snapshot.error.toString());
      }
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final data = _catalog(snapshot.data!);
      Widget locationMap() => MapPage(
        data: data,
        city: TripSession.hasCity ? _city : TripSession.hereCity,
        followUser: !TripSession.hasCity,
      );
      final pages = [
        WelcomeHomePage(data: snapshot.data!),
        const VideosPage(),
        locationMap(),
        TripSession.hasCity
            ? ExplorePage(
                data: data,
                query: _query,
                onQueryChanged: (value) => setState(() => _query = value),
              )
            : locationMap(),
        TripSession.hasCity ? RoutesPage(data: data) : locationMap(),
        MyJourneyPage(data: data),
      ];
      final live = LiveTripTracker.instance.log;
      return Scaffold(
        appBar: _selectedTab == 1
            ? null
            : AppBar(
          title: _selectedTab == 0
              ? Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.all(Radius.circular(8)),
                      child: Image(
                        image: AssetImage('assets/app_icon.png'),
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                      ),
                    ),
                    SizedBox(width: 10),
                    Text(context.l10n.appTitle),
                  ],
                )
              : Text(
                  [
                    context.l10n.appTitle,
                    context.l10n.navClips,
                    TripSession.hasCity
                        ? context.l10n.cityMapTitle(_city.mmName)
                        : context.l10n.currentPlace,
                    TripSession.hasCity ? _city.mmName : context.l10n.currentPlace,
                    TripSession.hasCity
                        ? context.l10n.cityTripTitle(_city.mmName)
                        : context.l10n.currentPlace,
                    context.l10n.cityRecordsTitle(_city.mmName),
                  ][_selectedTab],
                ),
          actionsPadding: const EdgeInsets.only(right: 4),
          actions: [
            if (!AppSettings.instance.isLoggedIn)
              IconButton(
                tooltip: context.l10n.signInWithGoogle,
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(40, 40),
                  padding: const EdgeInsets.all(8),
                ),
                icon: const GoogleLogo(size: 22),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SignupPage()),
                ),
              )
            else
              _barIcon(
                tooltip: context.l10n.liveMap,
                icon: Icons.public,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LiveMapPage()),
                ),
              ),
            const NotificationsButton(),
            _barIcon(
              tooltip: context.l10n.pickCity,
              icon: Icons.location_city_outlined,
              onPressed: _pickCity,
            ),
            ProfileAvatar(radius: 14, data: data),
          ],
        ),
        body: Column(
          children: [
            if (live != null && live.hasStarted)
              Material(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  leading: Icon(live.mode.icon),
                  title: Text(context.l10n.tripInProgress),
                  subtitle: Text(live.routeName),
                  trailing: Text(context.l10n.open),
                  onTap: () => _resumeLiveTrip(snapshot.data!),
                ),
              ),
            Expanded(
              child: KeyedSubtree(
                key: ValueKey('${_city.id}-$_selectedTab'),
                child: pages[_selectedTab],
              ),
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedTab,
          onDestinationSelected: (value) => setState(() {
            _selectedTab = value;
            _city = TripSession.city;
          }),
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: context.l10n.navHome,
            ),
            NavigationDestination(
              icon: Icon(Icons.movie_outlined),
              selectedIcon: Icon(Icons.movie),
              label: context.l10n.navClips,
            ),
            NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map),
              label: context.l10n.navMap,
            ),
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore),
              label: context.l10n.navExplore,
            ),
            NavigationDestination(
              icon: Icon(Icons.route_outlined),
              selectedIcon: Icon(Icons.route),
              label: context.l10n.navTrip,
            ),
            NavigationDestination(
              icon: Icon(Icons.bookmark_outline),
              selectedIcon: Icon(Icons.bookmark),
              label: context.l10n.navRecords,
            ),
          ],
        ),
      );
    },
  );
}
