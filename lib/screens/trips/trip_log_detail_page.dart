import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/social/compose_post_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_media_viewer_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_replay_page.dart';
import 'package:bagan_pilgrimage/screens/video/create_video_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/widgets/premium_upsell_sheet.dart';
import 'package:bagan_pilgrimage/widgets/trip_share_card.dart';
import 'package:bagan_pilgrimage/widgets/trip_video_job_card.dart';

/// One polished trip detail screen: route map with polyline and
/// moment/place pins, terracotta summary card (distance, duration,
/// places, moments), places visited, photo/video moments, replay
/// entry and share-card preview. Descriptive text is localized
/// my/en; command labels (Replay, Share, Trim) stay English.
class TripLogDetailPage extends StatefulWidget {
  const TripLogDetailPage({
    super.key,
    required this.log,
    required this.route,
    this.data,
    this.justFinished = false,
  });

  final TripLog log;
  final TravelRoute route;
  final BaganData? data;

  /// Opened straight after finishing a trip (Relive-style): the
  /// trip is NOT posted yet — the user first reviews the
  /// photo/video row, removes unwanted media, then creates the
  /// video / posts from here.
  final bool justFinished;

  @override
  State<TripLogDetailPage> createState() => _TripLogDetailPageState();
}

class _TripLogDetailPageState extends State<TripLogDetailPage> {
  late TripLog _log = widget.log;
  final _mapController = MapController();
  bool _satellite = false;
  double _rotation = 0;
  bool _locating = false;

  Future<void> _goToMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final current = await const LocationService().current();
      if (!mounted) return;
      _mapController.move(current, 15);
    } catch (_) {
      // GPS denied/off: stay on the trip route.
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }
  RangeValues? _trim;
  JourneyStore? _resolvedStore;

  @override
  void initState() {
    super.initState();
    _syncMoments();
    PremiumService.loadCached().then((_) {
      PremiumService.refreshInBackground();
      if (mounted) setState(() {});
    });
  }

  /// The store holding this trip (trips live per city; the detail page
  /// can be opened for a trip from another city than the active one).
  Future<JourneyStore> _store() async {
    final cached = _resolvedStore;
    if (cached != null) return cached;
    final app = await JourneyStore.loadApp();
    for (final entry in app.cities.entries) {
      if (entry.value.tripLogs.any((log) => log.id == _log.id)) {
        return _resolvedStore = JourneyStore(entry.key);
      }
    }
    return _resolvedStore = JourneyStore();
  }

  /// Upload queued moments and pull server moments for this trip, so
  /// replay also shows moments captured on another phone. Local-first:
  /// failure leaves the local timeline untouched.
  Future<void> _syncMoments() async {
    if (_log.serverTripId.isEmpty) return;
    final TripLog updated;
    try {
      final store = await _store();
      updated = await TripMomentSync.syncTrip(_log, store);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    // Compare sync metadata too, not just ids: a successful upload
    // keeps the same moments but fills serverId/remoteUrl and clears
    // syncPending, and deleting from a stale copy would not queue
    // the server DELETE.
    String signature(TripLog log) => log.timeline
        .map(
          (item) =>
              '${item.id}|${item.serverId}|${item.remoteUrl}|'
              '${item.syncPending}',
        )
        .join(';');
    if (signature(updated) != signature(_log)) {
      setState(() => _log = updated);
    }
  }

  List<TripTrackPoint> get _track => _log.track;

  RangeValues get _range {
    if (_track.length < 2) return const RangeValues(0, 1);
    return _trim ?? RangeValues(0, (_track.length - 1).toDouble());
  }

  List<LatLng> get _visibleTrack {
    if (_track.isEmpty) return const [];
    if (_track.length == 1) return [_track.first.point];
    final range = _range;
    return [
      for (var i = range.start.round(); i <= range.end.round(); i++)
        _track[i].point,
    ];
  }

  /// Catalog places that could count as visited: the route's places
  /// when the route is known, otherwise the whole city catalog (the
  /// 500 m track test in TripSummary decides). No catalog (opened
  /// without data) falls back to the recorded start/end names.
  List<Pagoda> get _candidates {
    final places = widget.data?.places ?? const <Pagoda>[];
    if (widget.route.placeIds.isEmpty) return places;
    final ids = widget.route.placeIds.toSet();
    final onRoute = [
      for (final place in places)
        if (ids.contains(place.id)) place,
    ];
    return onRoute.isEmpty ? places : onRoute;
  }

  List<TripVisitedPlace> get _places =>
      TripSummary.visitedPlaces(_log, candidates: _candidates);

  Future<void> _applyTrim() async {
    if (_track.length < 2) return;
    final range = _range;
    final from = range.start.round();
    final to = range.end.round();
    if (from == 0 && to == _track.length - 1) return;
    final ok = await confirmAction(
      context,
      title: 'လမ်းကြောင်း trim လုပ်မည်လား',
      message: 'ရွေးထားသော အပိုင်းကိုသာ ကျန်စေမည်။',
      confirmLabel: 'Trim',
    );
    if (!ok || !mounted) return;
    var next = TripEngine.trimTrack(_log, from, to);
    final outside = [
      for (final item in next.media)
        if (item.capturedAt.isBefore(next.track.first.at) ||
            item.capturedAt.isAfter(next.track.last.at))
          item,
    ];
    if (outside.isNotEmpty) {
      if (!mounted) return;
      final drop = await confirmAction(
        context,
        title: 'ပြင်ပ ပုံ/ဗီဒီယို ဖျက်မည်လား',
        message: 'Trim အချိန်ပြင်ပ မီဒီယာ ${outside.length} ခု ရှိသည်။',
      );
      if (drop) {
        final store = await _store();
        for (final item in outside) {
          // Queues the server delete too when the moment was synced.
          next = await TripMomentSync.removeMoment(
            log: next,
            moment: item,
            store: store,
            persist: false,
          );
        }
      }
    }
    await (await _store()).upsertTripLog(next);
    if (!mounted) return;
    setState(() {
      _log = next;
      _trim = null;
    });
  }

  Future<void> _deleteMedia(TripMedia item) async {
    final ok = await confirmAction(
      context,
      title: 'ဤ${item.isVideo ? 'ဗီဒီယို' : 'ဓာတ်ပုံ'} ကို ဖျက်မည်လား',
    );
    if (!ok) return;
    final next = await TripMomentSync.removeMoment(
      log: _log,
      moment: item,
      store: await _store(),
    );
    if (!mounted) return;
    setState(() => _log = next);
  }

  void _openMoment(List<TripMedia> timeline, int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            TripMediaViewerPage(media: timeline, initialIndex: index),
      ),
    );
  }

  int get _photoCount => _log.timeline.where((m) => !m.isVideo).length;
  int get _videoCount => _log.timeline.where((m) => m.isVideo).length;

  bool get _overLimit => PremiumLimit.overLimit(
    isPremium: PremiumService.isPremium,
    config: PremiumService.config,
    photos: _photoCount,
    videos: _videoCount,
  );

  void _openCreateVideo() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreateVideoPage(
          source: TripVideoSource.fromLog(
            _log,
            authorId: AppSettings.instance.authUserId,
          ),
        ),
      ),
    );
  }

  void _openPost() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ComposePostPage(
          data: widget.data ?? BaganData(places: const [], routes: const []),
          log: _log,
          route: widget.route,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final timeline = _log.timeline;
    final places = _places;
    final ended = _log.endedAt ?? DateTime.now();
    final visible = _visibleTrack;
    final mapPoints = <LatLng>[
      ...visible,
      for (final place in places)
        if (place.point != null) place.point!,
      for (final item in timeline)
        if (item.point != null) item.point!,
    ];
    final canReplay = _track.length >= 2 || timeline.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(_log.routeName),
        actions: [
          if (!_log.isOpen)
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.ios_share),
              onPressed: () => showTripSharePreview(
                context,
                log: _log,
                places: places,
              ),
            ),
          if (!_log.isOpen)
            IconButton(
              tooltip: 'Video',
              icon: const Icon(Icons.movie_creation_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CreateVideoPage(
                      source: TripVideoSource.fromLog(
                        _log,
                        authorId: AppSettings.instance.authUserId,
                      ),
                    ),
                  ),
                );
              },
            ),
          if (!_log.isOpen)
            IconButton(
              tooltip: 'Post',
              icon: const Icon(Icons.post_add_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ComposePostPage(
                      data: widget.data ??
                          BaganData(places: const [], routes: const []),
                      log: _log,
                      route: widget.route,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (widget.justFinished && !_log.isOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Card(
                color: Brand.cream,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'ခရီးပြီးဆုံးပါပြီ 🎉',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Post မတင်သေးပါ။ အောက်က ဓာတ်ပုံ/video တွေ စစ်ပြီး '
                        'မလိုချင်တာတွေ ဖယ်ပါ။ ပြီးမှ video ဖန်တီးပြီး '
                        'မျှဝေနိုင်ပါတယ်။',
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _openCreateVideo,
                              style: FilledButton.styleFrom(
                                backgroundColor: Brand.terracotta,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.movie_creation_outlined),
                              label: const Text('ဗီဒီယို ဖန်တီးမည်'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _openPost,
                              icon: const Icon(Icons.post_add_outlined),
                              label: const Text('Post တင်မည်'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_overLimit && !_log.isOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Card(
                color: const Color(0xFFFFF3E0),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.workspace_premium_rounded,
                            color: Brand.gold,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              PremiumService.isPremium
                                  ? 'Premium ကန့်သတ်ချက် ကျော်နေပါသည်'
                                  : 'Free ကန့်သတ်ချက် ကျော်နေပါသည်',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'ဓာတ်ပုံ $_photoCount/${PremiumLimit.limitFor(isPremium: PremiumService.isPremium, config: PremiumService.config, video: false)} ပုံ၊ '
                        'video $_videoCount/${PremiumLimit.limitFor(isPremium: PremiumService.isPremium, config: PremiumService.config, video: true)} ခု။ '
                        '${PremiumService.isPremium ? '' : 'Premium ဝယ်ရင် ဓာတ်ပုံ ${PremiumService.config.premiumPhotosPerTrip} ပုံ၊ video ${PremiumService.config.premiumVideosPerTrip} ခုအထိ တင်နိုင်ပါတယ်။ '}'
                        'ကန့်သတ်ချက်အတွင်း ရောက်အောင် '
                        'မလိုချင်တဲ့ ပုံ/video တွေကို ကိုယ်တိုင် ဖယ်ပေးပါ။',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => showPremiumUpsell(
                          context,
                          reason:
                              'ဒီခရီးစဉ်မှာ ကန့်သတ်ချက်ထက် '
                              'ပုံ/video ပိုများနေပါသည်။',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: Brand.terracotta,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.workspace_premium_rounded),
                        label: const Text('Premium ကြည့်မည်'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (!_log.isOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: TripVideoJobCard(
                serverTripId: _log.serverTripId,
                localTripId: _log.id,
                title: _log.routeName,
                tripDate: _log.startedAt,
                distanceMeters: _log.distanceMeters,
                duration: _log.movingDurationAt(
                  _log.endedAt ?? DateTime.now(),
                ),
                path: [
                  for (final point in _log.track)
                    PostPathPoint(
                      latitude: point.latitude,
                      longitude: point.longitude,
                    ),
                ],
              ),
            ),
          if (mapPoints.isNotEmpty)
            SizedBox(
              height: 260,
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCameraFit: CameraFit.coordinates(
                        coordinates: mapPoints,
                        padding: const EdgeInsets.all(32),
                        maxZoom: 16,
                      ),
                      maxZoom: MapBasemap.maxZoomFor(_satellite),
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.pinchZoom |
                            InteractiveFlag.drag |
                            InteractiveFlag.rotate,
                      ),
                      onMapEvent: (event) {
                        final next = event.camera.rotation;
                        if ((next - _rotation).abs() > 0.2) {
                          setState(() => _rotation = next);
                        }
                      },
                    ),
                    children: [
                      MapBasemap.layer(satellite: _satellite),
                  if (visible.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: visible,
                          strokeWidth: 8,
                          color: Brand.gold.withValues(alpha: 0.55),
                        ),
                        Polyline(
                          points: visible,
                          strokeWidth: 4.5,
                          color: Brand.terracotta,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      for (final place in places)
                        if (place.point != null)
                          Marker(
                            point: place.point!,
                            width: 30,
                            height: 30,
                            child: const CircleAvatar(
                              radius: 14,
                              backgroundColor: Brand.gold,
                              child: Icon(
                                Icons.temple_buddhist,
                                size: 16,
                                color: Brand.terracotta,
                              ),
                            ),
                          ),
                      for (var i = 0; i < timeline.length; i++)
                        if (timeline[i].point != null)
                          Marker(
                            point: timeline[i].point!,
                            width: 30,
                            height: 30,
                            child: GestureDetector(
                              onTap: () => _openMoment(timeline, i),
                              child: CircleAvatar(
                                radius: 13,
                                backgroundColor: Brand.terracotta,
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Brand.cream,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      if (visible.isNotEmpty)
                        Marker(
                          point: visible.first,
                          width: 18,
                          height: 18,
                          child: const _RouteDot(color: Brand.gold),
                        ),
                      if (visible.length > 1)
                        Marker(
                          point: visible.last,
                          width: 18,
                          height: 18,
                          child: const _RouteDot(color: Brand.terracotta),
                        ),
                    ],
                      ),
                    ],
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: MapControlsColumn(
                      satellite: _satellite,
                      heroPrefix: 'trip-detail',
                      rotation: _rotation,
                      locating: _locating,
                      onSatelliteToggle: () {
                        final next = !_satellite;
                        setState(() => _satellite = next);
                        MapBasemap.clampZoom(
                          _mapController,
                          satellite: next,
                        );
                      },
                      onCompass: () {
                        _mapController.rotate(0);
                        setState(() => _rotation = 0);
                      },
                      onMyLocation: _goToMyLocation,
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: _SummaryCard(
              log: _log,
              places: places,
              momentCount: timeline.length,
              ended: ended,
              canReplay: canReplay,
              replayHint: !canReplay
                  ? l10n.replayEmpty
                  : timeline.isEmpty
                  ? l10n.replayNoMedia
                  : l10n.replayHint,
              onReplay: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TripReplayPage(log: _log),
                ),
              ),
              onShare: () =>
                  showTripSharePreview(context, log: _log, places: places),
            ),
          ),
          if (_track.length > 2) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Text(
                l10n.tripDetailRouteTrim,
                style: theme.textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: RangeSlider(
                values: _range,
                min: 0,
                max: (_track.length - 1).toDouble(),
                divisions: _track.length - 1,
                labels: RangeLabels(
                  '${_range.start.round() + 1}',
                  '${_range.end.round() + 1}',
                ),
                onChanged: (value) => setState(() => _trim = value),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  onPressed: _applyTrim,
                  // Command label stays in English.
                  child: const Text('Save Trim'),
                ),
              ),
            ),
          ],
          _SectionTitle(
            icon: Icons.place_rounded,
            title: l10n.tripDetailPlacesVisited,
            trailing: places.isEmpty ? null : '${places.length}',
          ),
          if (places.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(l10n.tripDetailNoPlaces),
            )
          else
            for (var i = 0; i < places.length; i++)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: Brand.gold,
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      color: Brand.terracotta,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
                title: Text(
                  places[i].nameFor(
                    Localizations.localeOf(context).languageCode,
                  ),
                ),
              ),
          _SectionTitle(
            icon: Icons.photo_library_rounded,
            title: l10n.tripDetailMoments,
            trailing: timeline.isEmpty ? null : '${timeline.length}',
          ),
          if (timeline.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(l10n.tripDetailNoMoments),
            )
          else ...[
            SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: timeline.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) => GestureDetector(
                  onTap: () => _openMoment(timeline, i),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: _MomentThumb(
                          item: timeline[i],
                          width: 104,
                          height: 104,
                        ),
                      ),
                      if (timeline[i].isVideo)
                        const Positioned.fill(
                          child: Center(
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: Colors.black54,
                              child: Icon(
                                Icons.play_arrow,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Material(
                          color: Colors.black54,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _deleteMedia(timeline[i]),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.remove,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < timeline.length; i++)
              _TimelineTile(
                item: timeline[i],
                index: i + 1,
                showSyncPending: _log.serverTripId.isNotEmpty,
                onOpen: () => _openMoment(timeline, i),
                onDelete: () => _deleteMedia(timeline[i]),
              ),
          ],
        ],
      ),
    );
  }
}

class _RouteDot extends StatelessWidget {
  const _RouteDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.white, width: 2.5),
      ),
    );
  }
}

/// Terracotta/gold/cream summary card matching the PR #18 start card
/// and the travel-stats card: date/mode, start → end, the four
/// headline stats, then Replay / Share commands.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.log,
    required this.places,
    required this.momentCount,
    required this.ended,
    required this.canReplay,
    required this.replayHint,
    required this.onReplay,
    required this.onShare,
  });

  final TripLog log;
  final List<TripVisitedPlace> places;
  final int momentCount;
  final DateTime ended;
  final bool canReplay;
  final String replayHint;
  final VoidCallback onReplay;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final startEnd = [
      if (log.startPlaceName.isNotEmpty) log.startPlaceName,
      if (log.endPlaceName.isNotEmpty &&
          log.endPlaceName != log.startPlaceName)
        log.endPlaceName,
    ].join('  →  ');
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
              right: -24,
              top: -24,
              child: Icon(
                Icons.temple_buddhist,
                size: 140,
                color: Brand.gold.withValues(alpha: 0.16),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Brand.gold,
                        ),
                        child: Icon(
                          log.mode.icon,
                          color: Brand.terracotta,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${log.mode.label}  •  ${TripSummary.dateLabel(log)}',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: Brand.cream,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            if (startEnd.isNotEmpty)
                              Text(
                                startEnd,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Brand.cream.withValues(alpha: 0.85),
                                ),
                              ),
                            if (log.isCancelled)
                              Text(
                                l10n.tripCancelledLabel,
                                style: const TextStyle(color: Brand.gold),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _Stat(
                        icon: Icons.route_rounded,
                        value: TripLog.formatKm(log.distanceMeters),
                        label: l10n.tripDetailDistance,
                      ),
                      _Stat(
                        icon: Icons.schedule_rounded,
                        value: TripLog.formatClock(
                          TripSummary.durationOf(log),
                        ),
                        label: l10n.tripDetailDuration,
                      ),
                      _Stat(
                        icon: Icons.place_rounded,
                        value: '${places.length}',
                        label: l10n.tripDetailPlacesVisited,
                      ),
                      _Stat(
                        icon: Icons.photo_library_rounded,
                        value: '$momentCount',
                        label: l10n.tripDetailMoments,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${l10n.tripDetailPaused} ${TripLog.formatClock(log.pausedDurationAt(ended))}',
                    style: TextStyle(
                      color: Brand.cream.withValues(alpha: 0.8),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    replayHint,
                    style: TextStyle(
                      color: Brand.cream.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: canReplay ? onReplay : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: Brand.gold,
                            foregroundColor: Brand.terracotta,
                          ),
                          icon: const Icon(Icons.play_arrow),
                          // Command label stays in English.
                          label: const Text('Replay'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: log.isOpen ? null : onShare,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Brand.cream,
                            side: const BorderSide(color: Brand.cream),
                          ),
                          icon: const Icon(Icons.ios_share),
                          // Command label stays in English.
                          label: const Text('Share'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Brand.gold),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Brand.cream,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Brand.cream.withValues(alpha: 0.8),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title, this.trailing});

  final IconData icon;
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
      child: Row(
        children: [
          Icon(icon, color: Brand.terracotta),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (trailing != null)
            Text(trailing!, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _MomentThumb extends StatelessWidget {
  const _MomentThumb({
    required this.item,
    required this.width,
    required this.height,
  });

  final TripMedia item;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: width,
      height: height,
      color: Brand.cream,
      child: Icon(
        item.isVideo ? Icons.videocam : Icons.photo_camera,
        color: Brand.terracotta,
      ),
    );
    if (item.isVideo) return fallback;
    return FutureBuilder<File>(
      future: TripMediaStore.resolve(item.relativePath),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file != null && file.existsSync()) {
          return Image.file(file, width: width, height: height, fit: BoxFit.cover);
        }
        if (item.remoteUrl.startsWith('http')) {
          return Image.network(
            item.remoteUrl,
            width: width,
            height: height,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          );
        }
        return fallback;
      },
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.item,
    required this.index,
    required this.onOpen,
    required this.onDelete,
    this.showSyncPending = false,
  });

  final TripMedia item;
  final int index;
  final bool showSyncPending;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final time =
        '${item.capturedAt.hour.toString().padLeft(2, '0')}:${item.capturedAt.minute.toString().padLeft(2, '0')}';
    final coord = item.hasLocation
        ? '${item.latitude!.toStringAsFixed(5)}, ${item.longitude!.toStringAsFixed(5)}'
        : null;
    final subtitle = [
      if (coord != null) coord,
      if (showSyncPending && item.syncPending && item.relativePath.isNotEmpty)
        item.syncError == 'tooLarge'
            ? context.l10n.mediaTooLarge
            : item.syncError == 'premiumRequired'
            ? context.l10n.premiumRequiredNotice
            : item.isSyncBlocked
            ? context.l10n.mediaSyncBlocked
            : context.l10n.tripSyncPending,
    ].join('  •  ');
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: _MomentThumb(item: item, width: 56, height: 56),
      ),
      title: Text(
        item.caption.trim().isNotEmpty
            ? '$index. ${item.caption.trim()}  •  $time'
            : '$index. ${item.isVideo ? context.l10n.replayVideo : context.l10n.replayPhoto}  •  $time',
      ),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: IconButton(
        tooltip: 'Delete',
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
      onTap: onOpen,
    );
  }
}
