import 'dart:async';

import 'package:flutter/material.dart';
import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_log_detail_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/travel_stats_card.dart';

/// Trip history (records) only. Starting a trip lives on the Trips
/// screen; this page never starts one. An ongoing trip still appears
/// in the list and opens its tracking map when tapped.
class TripLogsPage extends StatefulWidget {
  const TripLogsPage({super.key, required this.data, this.routeId});

  final BaganData data;
  final String? routeId;

  @override
  State<TripLogsPage> createState() => _TripLogsPageState();
}

class _TripLogsPageState extends State<TripLogsPage> {
  final _store = JourneyStore();
  late Future<AppUserData> _app = JourneyStore.loadApp();
  Timer? _clock;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    LiveTripTracker.instance.addListener(_onTracker);
    // Pending offline create-video badge per trip row.
    VideoJobService.instance.addListener(_onTracker);
    unawaited(VideoJobService.instance.loadPending());
    // Retry queued sync and pick up a server active trip, then refresh.
    unawaited(() async {
      await FreeTripService.retryPending();
      await FreeTripService.reconcileActive();
      if (mounted) _refresh();
    }());
  }

  @override
  void dispose() {
    _clock?.cancel();
    LiveTripTracker.instance.removeListener(_onTracker);
    VideoJobService.instance.removeListener(_onTracker);
    super.dispose();
  }

  void _onTracker() {
    if (mounted) setState(() {});
  }

  void _refresh() => setState(() {
    _app = JourneyStore.loadApp();
  });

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

  Future<void> _openTracking(TripLog log, String cityId, AppUserData app) async {
    final journey = app.journeyFor(cityId);
    final route = _routeOf(log, journey);
    await LiveTripTracker.instance.attach(log, cityId: cityId);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TripTrackingPage(
          route: route,
          places: _placesFor(route, journey),
        ),
      ),
    );
    _refresh();
  }

  Future<void> _open(TripLog log, AppUserData app) async {
    if (log.isOpen) {
      await _openTracking(log, _store.cityId, app);
      return;
    }
    final journey = app.journeyFor(_store.cityId);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TripLogDetailPage(
          log: log,
          route: _routeOf(log, journey),
          data: widget.data,
        ),
      ),
    );
    _refresh();
  }

  Future<void> _delete(TripLog log) async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.deleteTripConfirmTitle,
      message: l10n.deleteTripConfirmMessage(log.routeName),
    );
    if (!ok) return;
    if (LiveTripTracker.instance.log?.id == log.id) {
      await LiveTripTracker.instance.discard();
    }
    await _store.removeTripLog(log.id);
    _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AppUserData>(
    future: _app,
    builder: (context, snapshot) {
      final l10n = context.l10n;
      if (!snapshot.hasData) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }
      final app = snapshot.data!;
      final journey = app.journeyFor(_store.cityId);
      // Cancelled trips are deleted, not history: hide the hidden
      // pending-delete tombstone and any legacy cancelled record.
      final logs = [
        for (final log in journey.tripLogs.reversed)
          if (!log.isCancelled &&
              (widget.routeId == null || log.routeId == widget.routeId))
            log,
      ];
      return Scaffold(
        appBar: AppBar(
          title: Text(
            widget.routeId == null
                ? l10n.tripLogsTitle
                : l10n.routeTripLogsTitle,
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.routeId == null) ...[
              const TravelStatsCard(),
              const SizedBox(height: 16),
            ],
            if (logs.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: Center(child: Text(l10n.tripHistoryEmpty)),
              )
            else
              for (final log in logs) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(child: Icon(log.mode.icon)),
                  title: Text(log.routeName),
                  subtitle: Text(
                    [
                      log.mode.label,
                      FreeTripService.dateLabel(log.startedAt),
                      TripLog.formatClock(
                        log.isFromHere
                            ? log.elapsedDurationAt(log.endedAt ?? _now)
                            : log.movingDurationAt(log.endedAt ?? _now),
                      ),
                      TripLog.formatKm(log.distanceMeters),
                      if (log.startPlaceName.isNotEmpty &&
                          log.endPlaceName.isNotEmpty &&
                          log.endPlaceName != log.startPlaceName)
                        '${log.startPlaceName} → ${log.endPlaceName}'
                      else if (log.startPlaceName.isNotEmpty)
                        log.startPlaceName,
                      if (log.media.isNotEmpty) 'မီဒီယာ ${log.media.length}',
                      if (log.isCancelled) l10n.tripCancelledLabel,
                      if (log.isOpen) l10n.continueTrip,
                      if (log.needsSync) l10n.tripSyncPending,
                      if (VideoJobService.instance.pendingFor(
                            serverTripId: log.serverTripId,
                            localTripId: log.id,
                          ) !=
                          null)
                        l10n.videoJobPending,
                    ].join('  •  '),
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    tooltip: l10n.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(log),
                  ),
                  onTap: () => _open(log, app),
                ),
                const Divider(height: 1),
              ],
          ],
        ),
      );
    },
  );
}
