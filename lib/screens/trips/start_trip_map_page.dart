import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Starts a free trip immediately and hands over to live tracking,
/// exactly like a regular trip. There is no "ready" map with a
/// settings dialog/sheet and no second Start button: opening this
/// screen starts recording from the current GPS location with
/// defaults (private, last-used transport type, live share off,
/// default title). Settings stay editable during the trip from the
/// tracking screen (activity, live share, voice guidance) and after
/// it from the trip detail/post (title, visibility).
///
/// The Start Trip button normally starts directly without pushing
/// this screen at all; it remains only so any other entry point
/// gets the same no-dialog behaviour.
class StartTripMapPage extends StatefulWidget {
  const StartTripMapPage({super.key, required this.data});

  final BaganData data;

  @override
  State<StartTripMapPage> createState() => _StartTripMapPageState();
}

class _StartTripMapPageState extends State<StartTripMapPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_start());
    });
  }

  List<Pagoda> _placesFor(TravelRoute route, UserJourney journey) {
    final extras = journey.placeExtras;
    return widget.data.uniquePlaces(route.placeIds, extra: extras);
  }

  TravelRoute _routeOf(TripLog log, UserJourney journey) {
    for (final route in widget.data.routes) {
      if (route.id == log.routeId) return route;
    }
    for (final raw in journey.customRoutes) {
      final route = TravelRoute.fromLocalJson(raw);
      if (route.id == log.routeId) return route;
    }
    return TravelRoute(
      id: log.routeId,
      name: log.routeName,
      description: '',
      placeIds: const [],
    );
  }

  Future<void> _start() async {
    final l10n = context.l10n;
    try {
      final started = await FreeTripService.startDirectly(
        titleFor: (placeName, date) => placeName.isEmpty
            ? l10n.defaultFreeTripTitleNoPlace(date)
            : l10n.defaultFreeTripTitle(placeName, date),
      );
      final app = await JourneyStore.loadApp();
      if (!mounted) return;
      final journey = app.journeyFor(started.cityId);
      final route = _routeOf(started.log, journey);
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => TripTrackingPage(
            route: route,
            places: _placesFor(route, journey),
          ),
        ),
      );
    } on StateError {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.tripAlreadyOngoing)));
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Brief locating state only — no settings card, no Start button.
    // Back is blocked while starting so the trip cannot be left
    // half-started; it opens in live tracking a moment later.
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(title: Text(context.l10n.startTripFromHere)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Brand.terracotta),
              const SizedBox(height: 16),
              Text(context.l10n.locating),
            ],
          ),
        ),
      ),
    );
  }
}
