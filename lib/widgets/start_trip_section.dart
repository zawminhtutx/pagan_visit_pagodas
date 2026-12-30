import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_log_detail_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';

/// "Start a trip from here" section: a prominent start button (shown even
/// with zero trips, any selected city or none, logged in or guest) and,
/// while a trip is ongoing, a card with finish/cancel. Shared by the
/// trips tab (RoutesPage) and trip history (TripLogsPage) so the button
/// is visible where users look for trips. The trip ends only when the
/// user taps finish.
class StartTripSection extends StatefulWidget {
  const StartTripSection({
    super.key,
    required this.data,
    this.onChanged,
    this.hideStartCard = false,
  });

  final BaganData data;

  /// Called after a trip is started/finished/cancelled so the host page
  /// can refresh its own lists.
  final VoidCallback? onChanged;

  /// Trips screen: no Start Trip card — starting is the floating
  /// '+' button there, which opens the ready map first. The ongoing
  /// trip card still shows here while a trip is running.
  final bool hideStartCard;

  @override
  State<StartTripSection> createState() => _StartTripSectionState();
}

class _StartTripSectionState extends State<StartTripSection> {
  late Future<AppUserData> _app = JourneyStore.loadApp();
  Timer? _clock;
  DateTime _now = DateTime.now();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    LiveTripTracker.instance.addListener(_onTracker);
    unawaited(() async {
      await FreeTripService.retryPending();
      await FreeTripService.reconcileActive();
      if (mounted) _refreshSelf();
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

  void _refreshSelf() {
    if (!mounted) return;
    setState(() {
      _app = JourneyStore.loadApp();
    });
    widget.onChanged?.call();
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
    _refreshSelf();
  }

  /// Start on a prepared (ready) trip card: this tap is the real
  /// start. Begin tracking now, then open the live map already
  /// running — before this tap there is no timer and no Finish.
  Future<void> _startReady(LiveTripRef ready, AppUserData app) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await LiveTripTracker.instance.attach(
        ready.log,
        cityId: ready.cityId,
      );
      await LiveTripTracker.instance.begin();
      if (!mounted) return;
      setState(() => _busy = false);
      final started = LiveTripTracker.instance.log;
      await _openTracking(
        started?.id == ready.log.id ? started! : ready.log,
        ready.cityId,
        app,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
      _refreshSelf();
    }
  }

  /// Starts the trip immediately, like a regular trip: tapping
  /// Start Trip goes straight to live tracking. No settings
  /// dialog/sheet and no second Start button on a ready map.
  /// Defaults apply (private, last-used transport, live share off,
  /// default title); settings are editable during the trip from
  /// the tracking screen and after it from the trip detail/post.
  Future<void> _startTripDirectly(AppUserData app) async {
    if (_busy) return;
    final l10n = context.l10n;
    if (app.openTripRef != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.tripAlreadyOngoing)),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final started = await FreeTripService.startDirectly(
        titleFor: (placeName, date) => placeName.isEmpty
            ? l10n.defaultFreeTripTitleNoPlace(date)
            : l10n.defaultFreeTripTitle(placeName, date),
      );
      final fresh = await JourneyStore.loadApp();
      if (!mounted) return;
      setState(() => _busy = false);
      await _openTracking(started.log, started.cityId, fresh);
    } on StateError {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.tripAlreadyOngoing)));
      _refreshSelf();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
      _refreshSelf();
    }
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
    // Relive-style finish: do NOT post yet. Finish private (Only
    // me), then open the trip detail screen first — review the
    // photo/video row, remove unwanted media, then create the
    // video / post from there.
    final app = await JourneyStore.loadApp();
    if (!mounted) return;
    final journey = app.journeyFor(ongoing.cityId);
    final route = _routeOf(ongoing.log, journey);
    final caption = TripBlogCaption.generate(
      ongoing.log.copyWith(endedAt: DateTime.now()),
      visited: TripSummary.visitedPlaces(
        ongoing.log,
        candidates: _placesFor(route, journey),
      ),
      languageCode: Localizations.localeOf(context).languageCode,
    );
    setState(() => _busy = true);
    final done = await FreeTripService.finishHere(
      log: ongoing.log,
      store: JourneyStore(ongoing.cityId),
      visibility: PostVisibility.private.apiValue,
      caption: caption,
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
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TripLogDetailPage(
          log: done,
          route: route,
          data: widget.data,
          justFinished: true,
        ),
      ),
    );
    _refreshSelf();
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
    _refreshSelf();
  }

  String _timeLabel(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  /// Prepared route, Start not tapped yet: show Start only.
  /// No elapsed timer (it has not started counting), no Finish
  /// and no Open Map — those belong to a trip already running.
  /// The small cancel icon only discards the prepared trip.
  Widget _readyCard(LiveTripRef ready, AppUserData app) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final log = ready.log;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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
                      Text('စတင်ရန်', style: theme.textTheme.labelLarge),
                      Text(log.routeName, style: theme.textTheme.titleMedium),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.cancelTrip,
                  onPressed: _busy ? null : () => _cancelOngoing(ready),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _startReady(ready, app),
                icon: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Icon(Icons.play_arrow_rounded),
                label: const Text('Start'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ongoingCard(LiveTripRef ongoing, AppUserData app) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    // Prefer the tracker's live copy (distance/track) when it is this trip.
    final trackerLog = LiveTripTracker.instance.log;
    final log = trackerLog?.id == ongoing.log.id ? trackerLog! : ongoing.log;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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
            if (log.pendingMediaCount > 0) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    log.blockedMediaCount > 0
                        ? Icons.cloud_off_outlined
                        : Icons.cloud_upload_outlined,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      log.blockedMediaCount > 0
                          ? l10n.mediaSyncBlocked
                          : l10n.mediaPendingCount(log.pendingMediaCount),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () => TripMomentSync.retryNow(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ],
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

  /// Polished start card in the app's brand language (terracotta/gold/
  /// cream): tapping Start Trip starts recording immediately and
  /// opens live tracking, with no settings dialog in between.
  /// Command labels stay in English in both language
  /// modes (Zaw's preference); descriptive text is localized.
  Widget _startButton(AppUserData app) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFB8542F), Brand.terracotta, Color(0xFF7A2E18)],
        ),
        boxShadow: [
          BoxShadow(
            color: Brand.terracotta.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -28,
              child: Icon(
                Icons.route_rounded,
                size: 150,
                color: Brand.gold.withValues(alpha: 0.16),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Brand.gold,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.explore_rounded,
                          color: Brand.terracotta,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          l10n.startTripFromHere,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Brand.cream,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.startTripFromHereHint,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Brand.cream.withValues(alpha: 0.88),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _startTripDirectly(app),
                      icon: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Brand.terracotta,
                              ),
                            )
                          : const Icon(Icons.play_arrow_rounded, size: 26),
                      label: Text(
                        l10n.startTripButton,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Brand.cream,
                        foregroundColor: Brand.terracotta,
                        disabledBackgroundColor: Brand.cream.withValues(
                          alpha: 0.6,
                        ),
                        elevation: 2,
                        shadowColor: Colors.black.withValues(alpha: 0.25),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AppUserData>(
    future: _app,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        if (widget.hideStartCard) return const SizedBox.shrink();
        // Keep the button visible while local data loads; starting is
        // disabled until we know whether a trip is already ongoing.
        return Container(
          height: 196,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFB8542F), Brand.terracotta, Color(0xFF7A2E18)],
            ),
          ),
          child: const Center(
            child: CircularProgressIndicator(color: Brand.cream),
          ),
        );
      }
      final app = snapshot.data!;
      final ongoing = app.openTripRef;
      // openTripRef also returns a merely prepared (ready) trip so
      // the one-trip rule holds, but a ready trip is not ongoing:
      // Start only, no timer, no Finish.
      final trackerLog = LiveTripTracker.instance.log;
      if (ongoing != null &&
          ongoing.log.isReady &&
          !(trackerLog?.id == ongoing.log.id && trackerLog!.hasStarted)) {
        return _readyCard(ongoing, app);
      }
      if (ongoing != null) return _ongoingCard(ongoing, app);
      return widget.hideStartCard
          ? const SizedBox.shrink()
          : _startButton(app);
    },
  );
}
