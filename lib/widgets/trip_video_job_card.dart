import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/trip_video_job.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/post_route_map.dart';
import 'package:bagan_pilgrimage/widgets/premium_upsell_sheet.dart';

/// Small "Pending" chip for a queued offline create-video request.
/// Shown on the trip card and on the trip's post so the user can see
/// the request is saved on the phone, not lost.
class PendingVideoBadge extends StatelessWidget {
  const PendingVideoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Brand.gold.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Brand.gold),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.schedule_rounded,
            size: 13,
            color: Brand.terracotta,
          ),
          const SizedBox(width: 4),
          Text(
            context.l10n.videoJobPending,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Brand.terracotta,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Create Video" card for one finished trip: pick Standard (free,
/// 720p, watermark) or Premium (HD, no watermark, Premium effects),
/// the server renders the MP4, and this card polls the job while it
/// is open. Offline, the request is saved as Pending on the phone
/// (per-account local DB) and sent automatically for this same trip
/// when internet returns — see [VideoJobService].
///
/// Own TravelNote look (terracotta/cream/gold), not a copy of any
/// other app's create-video screen: portrait layout, a rounded
/// satellite route preview card on top (trip title / date /
/// distance / duration overlaid, play button once the render is
/// ready), the big share heading under it, then the existing
/// create / watch / share-file actions.
class TripVideoJobCard extends StatefulWidget {
  const TripVideoJobCard({
    super.key,
    required this.serverTripId,
    required this.localTripId,
    required this.title,
    this.tripDate,
    this.distanceMeters = 0,
    this.duration,
    this.path = const [],
    this.stops = const [],
    this.initialVideoUrl = '',
    this.autoCreate = false,
    this.onJobChanged,
  });

  /// Server trip id; empty when the trip has not synced yet.
  final String serverTripId;
  final String localTripId;
  final String title;

  /// Preview-card overlay metadata (all optional; shown when known).
  final DateTime? tripDate;
  final double distanceMeters;
  final Duration? duration;
  final List<PostPathPoint> path;
  final List<ItineraryStop> stops;

  /// Ready video already attached to the post/trip payload, so the
  /// preview can play before (or without) the owner job list loads.
  final String initialVideoUrl;

  /// Start rendering as soon as the card opens (portrait Create
  /// Video screen) so creation progress shows there immediately.
  final bool autoCreate;

  /// Lets the portrait share screen know the ready job, so its big
  /// Save button can store the actual MP4 in the gallery.
  final ValueChanged<TripVideoJob?>? onJobChanged;

  @override
  State<TripVideoJobCard> createState() => _TripVideoJobCardState();
}

class _TripVideoJobCardState extends State<TripVideoJobCard> {
  String _style = 'standard';
  TripVideoJob? _job;
  bool _busy = false;
  bool _sharing = false;
  bool _loadingJob = false;
  Timer? _poll;

  String get _readyVideoUrl {
    final job = _job;
    if (job != null && job.isReady) return job.videoUrl;
    return widget.initialVideoUrl;
  }

  void _setJob(TripVideoJob? job) {
    if (!mounted) return;
    setState(() => _job = job);
    widget.onJobChanged?.call(job);
  }

  PendingVideoRequest? get _pending => VideoJobService.instance.pendingFor(
    serverTripId: widget.serverTripId,
    localTripId: widget.localTripId,
  );

  @override
  void initState() {
    super.initState();
    VideoJobService.instance.addListener(_onQueueChanged);
    PremiumService.loadCached().then((_) {
      PremiumService.refreshInBackground();
      if (mounted) setState(() {});
    });
    unawaited(_boot());
  }

  @override
  void dispose() {
    VideoJobService.instance.removeListener(_onQueueChanged);
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _boot() async {
    await VideoJobService.instance.loadPending();
    if (!mounted) return;
    setState(() {});
    await _loadLatestJob();
    // A pending request from an earlier offline session: if we are
    // back online, send it now instead of waiting for the next
    // reconnect/resume sync.
    if (_pending != null && NetworkStatus.instance.online) {
      unawaited(_retryPending(silent: true));
    } else if (widget.autoCreate &&
        _pending == null &&
        _readyVideoUrl.isEmpty &&
        (_job == null || _job!.isFailed)) {
      unawaited(_create());
    }
  }

  void _onQueueChanged() {
    if (!mounted) return;
    setState(() {});
    // The queue cleared this trip (JourneySync sent it on
    // reconnect): pick the new job up and start polling it.
    if (_pending == null && (_job == null || _job!.isFailed)) {
      unawaited(_loadLatestJob());
    }
  }

  Future<void> _loadLatestJob() async {
    if (widget.serverTripId.isEmpty || _loadingJob) return;
    if (!AppSettings.instance.isLoggedIn) return;
    _loadingJob = true;
    try {
      final jobs = await ApiClient.instance.tripVideoJobs(
        widget.serverTripId,
      );
      if (!mounted || jobs.isEmpty) return;
      _setJob(jobs.first);
      _syncPolling();
    } catch (_) {
      // Old backend / offline: the create UI below still works and
      // an offline tap queues as Pending.
    } finally {
      _loadingJob = false;
    }
  }

  void _syncPolling() {
    _poll?.cancel();
    _poll = null;
    final job = _job;
    if (job == null || !job.isActive) return;
    _poll = Timer.periodic(const Duration(seconds: 4), (_) async {
      final current = _job;
      if (!mounted || current == null || !current.isActive) {
        _poll?.cancel();
        return;
      }
      try {
        final fresh = await ApiClient.instance.videoJob(current.id);
        if (!mounted) return;
        _setJob(fresh);
        if (!fresh.isActive) _poll?.cancel();
      } catch (_) {
        // Keep polling while the card is open; a dropped poll is
        // not a failed render.
      }
    });
  }

  PendingVideoRequest _request() => PendingVideoRequest(
    tripId: widget.serverTripId,
    localTripId: widget.localTripId,
    style: _style,
    title: widget.title,
    queuedAt: DateTime.now(),
  );

  Future<void> _savePending({required bool tellUser}) async {
    await VideoJobService.instance.savePending(_request());
    if (!mounted) return;
    setState(() {});
    if (tellUser) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.videoJobSavedPending)),
      );
    }
  }

  Future<void> _create() async {
    if (_busy) return;
    final l10n = context.l10n;
    if (!AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.videoJobLogin)));
      return;
    }
    if (_style == 'premium' && !PremiumService.isPremium) {
      await showPremiumUpsell(context, reason: l10n.videoJobPremiumRequired);
      return;
    }
    setState(() => _busy = true);
    try {
      final online =
          NetworkStatus.instance.online ||
          await NetworkStatus.instance.refresh();
      if (!online) {
        await _savePending(tellUser: true);
        return;
      }
      if (widget.serverTripId.isEmpty) {
        // Trip finished offline and never synced: queue the video,
        // sync the trip, then send the queued request for it.
        await _savePending(tellUser: false);
        await _retryPending(silent: false);
        return;
      }
      try {
        final job = await ApiClient.instance.createTripVideoJob(
          widget.serverTripId,
          style: _style,
        );
        // A fresh job supersedes any older queued request.
        await VideoJobService.instance.clearPending(
          serverTripId: widget.serverTripId,
          localTripId: widget.localTripId,
        );
        if (!mounted) return;
        _setJob(job);
        _syncPolling();
      } on ApiException catch (error) {
        if (!mounted) return;
        if (error.isOffline || error.statusCode == null) {
          // Died on the wire: keep it as Pending for this trip.
          await _savePending(tellUser: true);
        } else if (error.statusCode == 403) {
          await showPremiumUpsell(
            context,
            reason: l10n.videoJobPremiumRequired,
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                error.message.isEmpty
                    ? l10n.videoJobCreateFailed
                    : error.message,
              ),
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retryPending({required bool silent}) async {
    final pending = _pending;
    if (pending == null) return;
    if (!silent && mounted) setState(() => _busy = true);
    try {
      // The trip itself may still be unsynced; sync it first so the
      // queued video request can resolve its server trip id.
      await FreeTripService.retryPending();
      final accepted = await VideoJobService.instance.retryPending(
        onlyKey: pending.key,
      );
      if (!mounted) return;
      final job = accepted[pending.key];
      if (job != null) {
        _setJob(job);
        _syncPolling();
      } else {
        setState(() {});
        if (!silent && _pending != null) {
          final error = VideoJobService.instance.lastErrorFor(pending);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                error == null || error.isEmpty
                    ? context.l10n.videoJobPendingBody
                    : error,
              ),
            ),
          );
        }
      }
    } finally {
      if (!silent && mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelPending() async {
    await VideoJobService.instance.clearPending(
      serverTripId: widget.serverTripId,
      localTripId: widget.localTripId,
    );
    if (mounted) setState(() {});
  }

  void _watch(TripVideoJob job) => _watchUrl(job.videoUrl);

  void _watchUrl(String url) {
    if (url.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _VideoJobPlayerPage(
          url: url,
          title: widget.title,
          tripDate: widget.tripDate,
          distanceMeters: widget.distanceMeters,
          duration: widget.duration,
        ),
      ),
    );
  }

  /// Shares the rendered blog video as an actual MP4 file through
  /// the system share sheet, so Facebook/TikTok and other social
  /// apps receive the video itself — not a link. The file is
  /// downloaded first (streamed, see [BlogVideoShare]); the title
  /// rides along as the caption text where the receiving app keeps it.
  Future<void> _share(TripVideoJob job) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text(context.l10n.videoJobShareDownloading)),
    );
    try {
      final file = await BlogVideoShare.download(
        url: job.videoUrl,
        title: widget.title,
        jobId: job.id,
      );
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'video/mp4')],
          text: widget.title,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(context.l10n.shareCardFailed)),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final pending = _pending;
    final job = _job;
    final isPremium = PremiumService.isPremium;
    return Card(
      color: Brand.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Brand.gold.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _VideoPreviewCard(
              title: widget.title,
              tripDate: widget.tripDate,
              distanceMeters: widget.distanceMeters,
              duration: widget.duration,
              path: widget.path,
              stops: widget.stops,
              readyVideoUrl: _readyVideoUrl,
              onPlay: _readyVideoUrl.isEmpty
                  ? null
                  : () => _watchUrl(_readyVideoUrl),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    l10n.videoJobHeading,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Brand.terracotta,
                    ),
                  ),
                ),
                if (pending != null) const PendingVideoBadge(),
              ],
            ),
            const SizedBox(height: 6),
            Text(l10n.videoJobBody, style: theme.textTheme.bodyMedium),
            if (pending != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Brand.gold),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const PendingVideoBadge(),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            pending.style == 'premium'
                                ? l10n.videoJobPremium
                                : l10n.videoJobStandard,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(l10n.videoJobPendingBody),
                    if (VideoJobService.instance.lastErrorFor(pending)
                        case final error? when error.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        error,
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _retryPending(silent: false),
                            style: FilledButton.styleFrom(
                              backgroundColor: Brand.terracotta,
                              foregroundColor: Colors.white,
                            ),
                            icon: _busy
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.refresh_rounded),
                            label: Text(l10n.videoJobRetry),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: _busy ? null : _cancelPending,
                          child: Text(l10n.videoJobCancelPending),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (job != null) ...[
              const SizedBox(height: 12),
              _JobStatus(
                job: job,
                onWatch: job.isReady ? () => _watch(job) : null,
                onShare: job.isReady && !_sharing ? () => _share(job) : null,
                sharing: _sharing,
              ),
            ],
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _StyleChoice(
                    title: l10n.videoJobStandard,
                    body: l10n.videoJobStandardBody,
                    icon: Icons.hd_outlined,
                    selected: _style == 'standard',
                    locked: false,
                    onTap: () => setState(() => _style = 'standard'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StyleChoice(
                    title: l10n.videoJobPremium,
                    body: l10n.videoJobPremiumBody,
                    icon: Icons.workspace_premium_rounded,
                    selected: _style == 'premium',
                    locked: !isPremium,
                    onTap: () => setState(() => _style = 'premium'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy || (job?.isActive ?? false) ? null : _create,
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.movie_creation_outlined),
              label: Text(l10n.videoJobCreate),
            ),
          ],
        ),
      ),
    );
  }
}

/// "12/5/2026 · 8.4 km · 1:02:03" overlay line for the preview card;
/// parts the caller does not know are simply left out.
String videoPreviewMeta({
  DateTime? tripDate,
  double distanceMeters = 0,
  Duration? duration,
}) {
  final parts = <String>[
    if (tripDate != null)
      '${tripDate.day}/${tripDate.month}/${tripDate.year}',
    if (distanceMeters > 0) TripLog.formatKm(distanceMeters),
    if (duration != null && duration.inSeconds > 0)
      TripLog.formatClock(duration),
  ];
  return parts.join(' · ');
}

/// Rounded satellite route preview with the trip title and
/// date/distance/duration overlaid at the bottom and, once a ready
/// render exists, a terracotta play button in the middle. This is
/// the top card of the portrait Create Video screen (and of the
/// same card embedded on trip/post detail), replacing the old
/// black landscape replay look.
class _VideoPreviewCard extends StatelessWidget {
  const _VideoPreviewCard({
    required this.title,
    this.tripDate,
    this.distanceMeters = 0,
    this.duration,
    this.path = const [],
    this.stops = const [],
    this.readyVideoUrl = '',
    this.onPlay,
  });

  final String title;
  final DateTime? tripDate;
  final double distanceMeters;
  final Duration? duration;
  final List<PostPathPoint> path;
  final List<ItineraryStop> stops;
  final String readyVideoUrl;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final meta = videoPreviewMeta(
      tripDate: tripDate,
      distanceMeters: distanceMeters,
      duration: duration,
    );
    final hasRoute =
        path.any((point) => point.isValid) ||
        stops.any((stop) => stop.hasLocation);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasRoute)
              PostRouteMap(
                path: path,
                stops: stops,
                height: 220,
                satellite: true,
              )
            else
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Brand.terracotta, Color(0xFF5C2413)],
                  ),
                ),
                child: Center(
                  child: Icon(
                    Icons.movie_creation_outlined,
                    color: Brand.cream,
                    size: 44,
                  ),
                ),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black26,
                    Colors.transparent,
                    Colors.black54,
                  ],
                ),
              ),
            ),
            if (onPlay != null)
              Center(
                child: Material(
                  color: Brand.terracotta,
                  shape: const CircleBorder(),
                  elevation: 4,
                  child: IconButton(
                    tooltip: context.l10n.videoJobWatch,
                    onPressed: onPlay,
                    iconSize: 34,
                    color: Colors.white,
                    icon: const Icon(Icons.play_arrow_rounded),
                  ),
                ),
              ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      shadows: [
                        Shadow(color: Colors.black54, blurRadius: 6),
                      ],
                    ),
                  ),
                  if (meta.isNotEmpty)
                    Text(
                      meta,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        shadows: [
                          Shadow(color: Colors.black54, blurRadius: 6),
                        ],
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
}

/// The ready blog video attached to a post, playable in place.
/// Shown to viewers (friends/public) on post detail when the post
/// payload carries an attached video URL or the video-jobs list is
/// readable for them; the owner additionally gets the create /
/// share card below it. Inline tap plays/pauses; Watch opens the
/// portrait player; Share sends the actual MP4 file.
class AttachedTripVideoCard extends StatefulWidget {
  const AttachedTripVideoCard({
    super.key,
    required this.url,
    required this.title,
    this.tripDate,
    this.distanceMeters = 0,
    this.duration,
    this.path = const [],
    this.stops = const [],
  });

  final String url;
  final String title;
  final DateTime? tripDate;
  final double distanceMeters;
  final Duration? duration;
  final List<PostPathPoint> path;
  final List<ItineraryStop> stops;

  @override
  State<AttachedTripVideoCard> createState() => _AttachedTripVideoCardState();
}

class _AttachedTripVideoCardState extends State<AttachedTripVideoCard> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.url),
    );
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _toggle() {
    final controller = _controller;
    if (controller == null || !_ready) return;
    setState(() {
      if (controller.value.isPlaying) {
        controller.pause();
      } else {
        controller.play();
      }
    });
  }

  Future<void> _shareFile() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text(context.l10n.videoJobShareDownloading)),
    );
    try {
      final file = await BlogVideoShare.download(
        url: widget.url,
        title: widget.title,
        jobId: '',
      );
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'video/mp4')],
          text: widget.title,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(context.l10n.shareCardFailed)),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final controller = _controller;
    final playing = controller?.value.isPlaying ?? false;
    return Card(
      color: Brand.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Brand.gold.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: Brand.terracotta,
                  foregroundColor: Brand.cream,
                  child: Icon(Icons.movie_creation_outlined, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.videoJobAttachedTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Brand.terracotta,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_ready && controller != null)
                      GestureDetector(
                        onTap: _toggle,
                        child: VideoPlayer(controller),
                      )
                    else
                      _VideoPreviewCard(
                        title: widget.title,
                        tripDate: widget.tripDate,
                        distanceMeters: widget.distanceMeters,
                        duration: widget.duration,
                        path: widget.path,
                        stops: widget.stops,
                        readyVideoUrl: widget.url,
                        onPlay: _failed ? null : _toggle,
                      ),
                    if (_ready && !playing)
                      Center(
                        child: Material(
                          color: Brand.terracotta,
                          shape: const CircleBorder(),
                          elevation: 4,
                          child: IconButton(
                            tooltip: l10n.videoJobWatch,
                            onPressed: _toggle,
                            iconSize: 34,
                            color: Colors.white,
                            icon: const Icon(Icons.play_arrow_rounded),
                          ),
                        ),
                      ),
                    if (_failed)
                      Positioned(
                        left: 14,
                        right: 14,
                        bottom: 12,
                        child: Text(
                          l10n.videoJobFailed,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 6),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => _VideoJobPlayerPage(
                            url: widget.url,
                            title: widget.title,
                            tripDate: widget.tripDate,
                            distanceMeters: widget.distanceMeters,
                            duration: widget.duration,
                          ),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: Brand.terracotta,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10n.videoJobWatch),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _sharing ? null : _shareFile,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Brand.terracotta,
                      side: const BorderSide(color: Brand.terracotta),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    icon: _sharing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.ios_share),
                    label: Text(
                      _sharing
                          ? l10n.videoJobShareDownloading
                          : l10n.videoJobShare,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StyleChoice extends StatelessWidget {
  const _StyleChoice({
    required this.title,
    required this.body,
    required this.icon,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final String title;
  final String body;
  final IconData icon;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? Brand.terracotta.withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? Brand.terracotta : Brand.gold,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? Brand.terracotta : Brand.gold,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                if (locked)
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: Brand.terracotta,
                  )
                else if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: Brand.terracotta,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(body, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _JobStatus extends StatelessWidget {
  const _JobStatus({
    required this.job,
    this.onWatch,
    this.onShare,
    this.sharing = false,
  });

  final TripVideoJob job;
  final VoidCallback? onWatch;
  final VoidCallback? onShare;
  final bool sharing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final (icon, text) = switch (job.status) {
      'ready' => (Icons.check_circle_rounded, l10n.videoJobReady),
      'failed' => (
        Icons.error_outline_rounded,
        job.error.isEmpty ? l10n.videoJobFailed : job.error,
      ),
      'rendering' => (Icons.movie_outlined, l10n.videoJobRendering),
      _ => (Icons.schedule_rounded, l10n.videoJobQueued),
    };
    final meta = [
      job.style == 'premium' ? l10n.videoJobPremium : l10n.videoJobStandard,
      if (job.quality.isNotEmpty) job.quality,
      job.watermark ? l10n.videoJobWatermark : l10n.videoJobNoWatermark,
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.gold.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (job.isActive)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Brand.terracotta,
                  ),
                )
              else
                Icon(
                  icon,
                  size: 20,
                  color: job.isFailed
                      ? theme.colorScheme.error
                      : Brand.terracotta,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(meta, style: theme.textTheme.bodySmall),
          if (job.isReady) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onWatch,
                    style: FilledButton.styleFrom(
                      backgroundColor: Brand.terracotta,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10n.videoJobWatch),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onShare,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Brand.terracotta,
                      side: const BorderSide(color: Brand.terracotta),
                    ),
                    icon: sharing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.ios_share),
                    label: Text(
                      sharing
                          ? l10n.videoJobShareDownloading
                          : l10n.videoJobShare,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Portrait watch screen for the rendered MP4: rounded video card
/// on top, big share heading and trip title/meta underneath —
/// TravelNote cream/terracotta, not the old black landscape replay
/// screen. The MP4 itself stays landscape (backend render); only
/// the screen around it is portrait.
class _VideoJobPlayerPage extends StatefulWidget {
  const _VideoJobPlayerPage({
    required this.url,
    required this.title,
    this.tripDate,
    this.distanceMeters = 0,
    this.duration,
  });

  final String url;
  final String title;
  final DateTime? tripDate;
  final double distanceMeters;
  final Duration? duration;

  @override
  State<_VideoJobPlayerPage> createState() => _VideoJobPlayerPageState();
}

class _VideoJobPlayerPageState extends State<_VideoJobPlayerPage> {
  late final VideoPlayerController _controller =
      VideoPlayerController.networkUrl(Uri.parse(widget.url));
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _init();
  }

  Future<void> _init() async {
    try {
      await _controller.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      await _controller.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    if (!_ready) return;
    setState(() {
      if (_controller.value.isPlaying) {
        _controller.pause();
      } else {
        _controller.play();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final meta = videoPreviewMeta(
      tripDate: widget.tripDate,
      distanceMeters: widget.distanceMeters,
      duration: widget.duration,
    );
    return Scaffold(
      backgroundColor: Brand.cream,
      appBar: AppBar(
        backgroundColor: Brand.cream,
        surfaceTintColor: Brand.cream,
        title: Text(l10n.videoJobAttachedTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: ColoredBox(
                color: Colors.black,
                child: _failed
                    ? Center(
                        child: Text(
                          l10n.videoJobFailed,
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                    : !_ready
                    ? const Center(
                        child: CircularProgressIndicator(color: Brand.gold),
                      )
                    : GestureDetector(
                        onTap: _toggle,
                        child: Stack(
                          fit: StackFit.expand,
                          alignment: Alignment.center,
                          children: [
                            VideoPlayer(_controller),
                            if (!_controller.value.isPlaying)
                              const Center(
                                child: CircleAvatar(
                                  radius: 30,
                                  backgroundColor: Brand.terracotta,
                                  foregroundColor: Colors.white,
                                  child: Icon(
                                    Icons.play_arrow_rounded,
                                    size: 34,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.videoJobHeading,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: Brand.terracotta,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(meta, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}
