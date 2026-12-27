import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_log_detail_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';

/// Trip history, plus "start a trip from here": a prominent start button
/// (shown even with zero trips) and, while a trip is ongoing, a card with
/// its title, start place/time, ticking elapsed time and finish/cancel.
/// The ongoing trip is read from local storage, so it survives restarts,
/// and only one can exist at a time across all cities.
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
  bool _starting = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    LiveTripTracker.instance.addListener(_onTracker);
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
    super.dispose();
  }

  void _onTracker() {
    if (mounted) setState(() {});
  }

  void _refresh() => setState(() {
    _app = JourneyStore.loadApp();
  });

  List<Pagoda> _placesFor(TravelRoute route, UserJourney journey) {
    final extras = journey.customPlaces.map(Pagoda.fromLocalJson).toList();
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

  Future<void> _startFromHere(AppUserData app) async {
    if (_starting || _busy) return;
    final l10n = context.l10n;
    if (app.openTripRef != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.tripAlreadyOngoing)));
      return;
    }
    setState(() => _starting = true);
    // GPS and reverse geocoding are best-effort: permission denied or no
    // fix still allows starting, with the current city as place fallback.
    final point = await FreeTripService.currentPointOrNull();
    var placeName = await FreeTripService.placeNameFor(point);
    if (placeName.isEmpty && TripSession.hasCity) {
      final city = TripSession.city;
      placeName = AppSettings.instance.localeCode == 'en'
          ? city.engName
          : city.mmName;
    }
    if (!mounted) return;
    setState(() => _starting = false);
    final choice = await _promptTitle(
      point: point,
      placeName: placeName,
    );
    if (choice == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final log = await FreeTripService.startHere(
        store: _store,
        title: choice.title,
        startPoint: point,
        startPlaceName: placeName,
        visibility: choice.visibility,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      final refreshed = await JourneyStore.loadApp();
      if (!mounted) return;
      await _openTracking(log, _store.cityId, refreshed);
    } on StateError {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.tripAlreadyOngoing)));
      _refresh();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
      _refresh();
    }
  }

  /// Quick, skippable title prompt: prefilled with date + start place,
  /// one tap on the start button accepts it as-is.
  Future<({String title, String visibility})?> _promptTitle({
    required LatLng? point,
    required String placeName,
  }) async {
    final l10n = context.l10n;
    final date = FreeTripService.dateLabel(DateTime.now());
    final fallback = placeName.isEmpty
        ? l10n.defaultFreeTripTitleNoPlace(date)
        : l10n.defaultFreeTripTitle(placeName, date);
    final controller = TextEditingController(text: fallback);
    var visibility = PostVisibility.private;
    final result = await showDialog<({String title, String visibility})>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(l10n.startTripFromHere),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                point == null
                    ? l10n.tripNoGpsHint
                    : l10n.tripStartedFrom(
                        placeName.isEmpty ? l10n.currentPlace : placeName,
                      ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.tripTitleLabel,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => Navigator.pop(context, (
                  title: controller.text.trim().isEmpty
                      ? fallback
                      : controller.text.trim(),
                  visibility: visibility.apiValue,
                )),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.visibilityLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final option in PostVisibility.values)
                    ChoiceChip(
                      avatar: Icon(option.icon, size: 18),
                      label: Text(switch (option) {
                        PostVisibility.private => l10n.visibilityPrivate,
                        PostVisibility.friends => l10n.friends,
                        PostVisibility.public => l10n.all,
                      }),
                      selected: visibility == option,
                      onSelected: (_) =>
                          setDialogState(() => visibility = option),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, (
                title: controller.text.trim().isEmpty
                    ? fallback
                    : controller.text.trim(),
                visibility: visibility.apiValue,
              )),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(l10n.startTripFromHere),
            ),
          ],
        ),
      ),
    );
    // Dispose after the dialog's exit animation has finished.
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 350), controller.dispose),
    );
    return result;
  }

  Future<void> _finishOngoing(LiveTripRef ongoing) async {
    if (_busy) return;
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.finishTripConfirmTitle,
      message: l10n.finishTripConfirmMessage,
      confirmLabel: l10n.finishTrip,
      destructive: false,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final done = await FreeTripService.finishHere(
      log: ongoing.log,
      store: JourneyStore(ongoing.cityId),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${l10n.tripFinished}  •  '
          '${TripLog.formatClock(done.elapsedDurationAt(DateTime.now()))}  •  '
          '${TripLog.formatKm(done.distanceMeters)}',
        ),
      ),
    );
    _refresh();
  }

  Future<void> _cancelOngoing(LiveTripRef ongoing) async {
    if (_busy) return;
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.cancelTripConfirmTitle,
      message: l10n.cancelTripConfirmMessage,
      confirmLabel: l10n.cancelTrip,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await FreeTripService.cancelHere(
      log: ongoing.log,
      store: JourneyStore(ongoing.cityId),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.tripCancelled)));
    _refresh();
  }

  String _timeLabel(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  Widget _ongoingCard(LiveTripRef ongoing, AppUserData app) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    // Prefer the tracker's live copy (distance/track) when it is this trip.
    final trackerLog = LiveTripTracker.instance.log;
    final log = trackerLog?.id == ongoing.log.id ? trackerLog! : ongoing.log;
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(child: Icon(log.mode.icon)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.ongoingTrip,
                        style: theme.textTheme.labelLarge,
                      ),
                      Text(
                        log.routeName,
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      TripLog.formatClock(log.elapsedDurationAt(_now)),
                      style: theme.textTheme.titleLarge,
                    ),
                    Text(
                      l10n.elapsedTime,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              [
                if (log.startPlaceName.isNotEmpty)
                  l10n.tripStartedFrom(log.startPlaceName)
                else if (log.startPoint != null)
                  l10n.tripStartedFrom(
                    '${log.startLatitude!.toStringAsFixed(4)}, '
                    '${log.startLongitude!.toStringAsFixed(4)}',
                  ),
                l10n.tripStartedAt(_timeLabel(log.startedAt)),
                TripLog.formatKm(log.distanceMeters),
                if (log.needsSync) l10n.tripSyncPending,
              ].join('  •  '),
            ),
            if (LiveTripTracker.instance.error != null &&
                trackerLog?.id == log.id) ...[
              const SizedBox(height: 8),
              Text(
                LiveTripTracker.instance.error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : () => _finishOngoing(ongoing),
                    icon: const Icon(Icons.stop_rounded),
                    label: Text(l10n.finishTrip),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _openTracking(log, ongoing.cityId, app),
                  icon: const Icon(Icons.map_outlined),
                  label: Text(l10n.openTripMap),
                ),
                IconButton(
                  tooltip: l10n.cancelTrip,
                  onPressed: _busy ? null : () => _cancelOngoing(ongoing),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _startButton(AppUserData app) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 56,
          child: FilledButton.icon(
            onPressed: (_starting || _busy) ? null : () => _startFromHere(app),
            icon: _starting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow_rounded),
            label: Text(
              _starting ? l10n.locating : l10n.startTripFromHere,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.startTripFromHereHint,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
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
      final ongoing = widget.routeId == null ? app.openTripRef : null;
      final logs = [
        for (final log in journey.tripLogs.reversed)
          if ((widget.routeId == null || log.routeId == widget.routeId) &&
              log.id != ongoing?.log.id)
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
              if (ongoing != null)
                _ongoingCard(ongoing, app)
              else
                _startButton(app),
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
