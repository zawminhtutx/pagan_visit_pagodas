import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_log_detail_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_media_viewer_page.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/gallery_moments_preview.dart';
import 'package:bagan_pilgrimage/widgets/premium_notice.dart';
import 'package:bagan_pilgrimage/screens/settings/premium_page.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/pagoda_map_pin.dart';

class TripTrackingPage extends StatefulWidget {
  const TripTrackingPage({
    super.key,
    required this.route,
    required this.places,
  });

  final TravelRoute route;
  final List<Pagoda> places;

  @override
  State<TripTrackingPage> createState() => _TripTrackingPageState();
}

class _TripTrackingPageState extends State<TripTrackingPage> {
  final _mapController = MapController();
  final _picker = ImagePicker();
  final _tracker = LiveTripTracker.instance;
  final _settings = AppSettings.instance;
  final _location = const LocationService();
  Timer? _clock;
  DateTime _now = DateTime.now();
  bool _satellite = false;
  bool _capturing = false;
  bool _mapReady = false;
  bool _locating = false;
  LatLng? _current;
  double _rotation = 0;

  /// Planned route to follow, drawn in blue from the start (road
  /// geometry once OSRM answers, straight line through the stops
  /// until then / offline). The travelled track stays terracotta.
  List<LatLng> _plannedRoute = const [];
  bool _rerouting = false;

  /// A GPS fix arrived while a route fetch was already in flight
  /// (that fetch started from the first stop, before the current
  /// position was known), so the route must be fetched again from
  /// here once it lands — otherwise the blue route stays
  /// disconnected from the traveller's marker.
  bool _pendingRouteConnect = false;
  bool _startConnectDone = false;
  int _offRouteStreak = 0;
  DateTime? _lastRerouteAt;
  bool _announcedStart = false;

  List<LatLng> get _stops => [
    for (final place in widget.places)
      if (place.hasLocation) place.point!,
  ];

  @override
  void initState() {
    super.initState();
    _tracker.addListener(_onTracker);
    _settings.addListener(_onTracker);
    // Planned-route geometry for offline voice turn guidance:
    // the ordered route stops. Re-registering the same route is
    // a no-op in the engine, so reopening this screen does not
    // repeat announced turns.
    _tracker.setPlannedRoute(_stops);
    // Draw the planned route in its own colour right away (straight
    // line through the stops), then replace it with the road route.
    if (_stops.length > 1) _plannedRoute = _stops;
    unawaited(_loadPlannedRoute());
    unawaited(_announceStart());
    // Warm the Premium cache for the media guard / photo quality;
    // offline this is just the last known status, and recording is
    // never blocked on it.
    PremiumService.loadCached().then((_) {
      PremiumService.refreshInBackground();
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _goToMyLocation();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _tracker.removeListener(_onTracker);
    _settings.removeListener(_onTracker);
    _mapController.dispose();
    super.dispose();
  }

  void _onTracker() {
    if (mounted) setState(() {});
    // Once tracking starts, connect the road route from the first
    // real GPS point if it still starts at the first stop instead
    // of here. One-shot; later wrong turns are the off-route
    // re-route's job, and the drawn connector bridges any gap.
    final log = _tracker.log;
    final here = log?.lastPoint;
    if (!_startConnectDone &&
        log != null &&
        log.hasStarted &&
        here != null &&
        _plannedRoute.length > 1 &&
        TripRouteGuidance.isOffRoute(here, _plannedRoute)) {
      _startConnectDone = true;
      _requestRouteConnect();
    }
    _checkOffRoute();
  }

  /// Voice confirmation that guidance is on — previously a free
  /// trip stayed silent until the first kilometre, so it looked
  /// like voice guidance was not there at all.
  Future<void> _announceStart() async {
    final log = _tracker.log;
    if (_announcedStart || log == null || !log.hasStarted) return;
    if (log.distanceMeters > 50) return;
    _announcedStart = true;
    if (!_settings.voiceGuidanceEnabled) return;
    await TripVoiceGuidance.instance.speakAnnouncement(
      const VoiceAnnouncement.simple(VoiceAnnouncementKind.tripStarted),
      _settings.localeCode,
    );
  }

  Future<void> _speak(VoiceAnnouncementKind kind) async {
    if (!_settings.voiceGuidanceEnabled) return;
    await TripVoiceGuidance.instance.speakAnnouncement(
      VoiceAnnouncement.simple(kind),
      _settings.localeCode,
    );
  }

  /// Fetches the road route from here through the remaining stops
  /// and draws it (blue) + registers it for voice turn guidance.
  /// Offline/router failure keeps the straight-line route.
  Future<void> _loadPlannedRoute({bool reroute = false}) async {
    final stops = _stops;
    if (stops.isEmpty || _rerouting) return;
    final here = _tracker.log?.lastPoint ?? _current ?? stops.first;
    final remaining = TripRouteGuidance.remainingStops(stops, here);
    _rerouting = true;
    if (mounted) setState(() {});
    try {
      final points = await TripRouteGuidance.fetchRoadRoute(here, remaining);
      if (!mounted || points.length < 2) return;
      setState(() => _plannedRoute = points);
      _tracker.setPlannedRoute(points);
      _offRouteStreak = 0;
      if (reroute) unawaited(_speak(VoiceAnnouncementKind.routeUpdated));
    } catch (_) {
      // Keep the straight-line planned route; the next off-route
      // check retries when connectivity is back.
      if (_plannedRoute.length < 2 && remaining.length > 1) {
        setState(() => _plannedRoute = [here, ...remaining]);
      }
    } finally {
      _rerouting = false;
      if (mounted) setState(() {});
      if (_pendingRouteConnect) {
        _pendingRouteConnect = false;
        unawaited(_loadPlannedRoute());
      }
    }
  }

  /// Connect the planned route to where the traveller actually is:
  /// fetch the road route from the current GPS position through the
  /// remaining stops. Queued when a fetch is already in flight.
  void _requestRouteConnect() {
    if (_stops.isEmpty) return;
    if (_rerouting) {
      _pendingRouteConnect = true;
      return;
    }
    unawaited(_loadPlannedRoute());
  }

  /// Wrong turn: once the traveller is clearly off the planned
  /// route (two GPS updates in a row beyond the threshold), find a
  /// new route from the current position automatically and say so.
  void _checkOffRoute() {
    final log = _tracker.log;
    final here = log?.lastPoint;
    if (log == null || !log.hasStarted || log.isPaused || here == null) {
      return;
    }
    if (_stops.isEmpty || _plannedRoute.length < 2 || _rerouting) return;
    if (!TripRouteGuidance.isOffRoute(here, _plannedRoute)) {
      _offRouteStreak = 0;
      return;
    }
    _offRouteStreak++;
    final last = _lastRerouteAt;
    if (_offRouteStreak < 2 ||
        (last != null &&
            DateTime.now().difference(last) <
                TripRouteGuidance.rerouteCooldown)) {
      return;
    }
    _lastRerouteAt = DateTime.now();
    _offRouteStreak = 0;
    unawaited(_speak(VoiceAnnouncementKind.offRouteRerouting));
    unawaited(_loadPlannedRoute(reroute: true));
  }

  void _moveToCurrent() {
    final point = _tracker.log?.lastPoint ?? _current;
    if (!_mapReady || point == null) return;
    _mapController.move(point, 15);
  }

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
      _moveToCurrent();
      // The first route fetch ran before this GPS fix existed, so
      // it started at the first stop. Re-fetch from here so the
      // blue route connects to the current-location marker; until
      // it lands (or offline) the straight connector drawn in
      // build bridges the gap.
      _requestRouteConnect();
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

  void _toggleSatellite() {
    final next = !_satellite;
    setState(() => _satellite = next);
    MapBasemap.clampZoom(_mapController, satellite: next);
  }

  ({int photos, int videos}) _momentCounts(TripLog log) => (
    photos: log.media.where((item) => !item.isVideo).length,
    videos: log.media.where((item) => item.isVideo).length,
  );

  /// Per-trip photo/video limit guard (Free 10/1, Premium 50/10 by
  /// default). Returns false (after showing the limit notice) when
  /// this moment would pass the current plan's limit; trip recording/GPS itself
  /// is never blocked, and offline the cached status decides.
  Future<bool> _guardMoment({required bool video}) async {
    final log = _tracker.log;
    if (log == null) return false;
    final counts = _momentCounts(log);
    final allowed = await PremiumService.canAddTripMoment(
      currentPhotos: counts.photos,
      currentVideos: counts.videos,
      addingVideo: video,
    );
    if (allowed) return true;
    if (mounted) await showPremiumLimitNotice(context, video: video);
    return false;
  }

  Future<void> _capture({required bool video}) async {
    if (_capturing) return;
    final log = _tracker.log;
    if (log == null || !log.hasStarted) return;
    if (!await _guardMoment(video: video)) return;
    if (!mounted) return;
    setState(() => _capturing = true);
    try {
      final picked = video
          ? await _picker.pickVideo(
              source: ImageSource.camera,
              // Moments replay capped at ~20 s and upload over
              // mobile data; 60 s keeps files well under the
              // server's 40 MiB cap on most phones.
              maxDuration: const Duration(seconds: 60),
            )
          : await _picker.pickImage(
              source: ImageSource.camera,
              // Premium: no downscale / full quality. Free keeps
              // the existing 1920px / quality-85 compression.
              imageQuality: PremiumService.isPremium ? 100 : 85,
              maxWidth: PremiumService.isPremium ? null : 1920,
            );
      if (picked == null) return;
      await _saveMoment(picked, video: video);
    } catch (error) {
      _showCaptureError(error);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  /// Attaches an existing photo/video from the gallery as a moment of
  /// the ongoing trip. It is stamped with the attach time and current
  /// location (gallery EXIF time/place is not read), so attaching
  /// during the trip puts it at the right point in the replay.
  Future<void> _attachFromGallery() async {
    if (_capturing) return;
    final log = _tracker.log;
    if (log == null || !log.hasStarted) return;
    setState(() => _capturing = true);
    try {
      final picked = await _picker.pickMedia(
        imageQuality: PremiumService.isPremium ? 100 : 85,
        maxWidth: PremiumService.isPremium ? null : 1920,
      );
      if (picked == null) return;
      final video = _looksLikeVideo(picked);
      if (!await _guardMoment(video: video)) return;
      await _saveMoment(picked, video: video);
    } catch (error) {
      _showCaptureError(error);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  /// Relive-style auto-add: scans the gallery for photos/videos
  /// taken during this trip and shows the preview where unwanted
  /// ones are removed with "-". Kept items are imported as moments
  /// (original capture time, queued for upload); removed ones are
  /// persisted as exclusions so they never reach replay/post/Clip.
  /// Denied permission falls back to the manual picker; at finish
  /// a dismissed denial is not shown again.
  Future<void> _autoAddFromGallery({required bool atFinish}) async {
    if (_autoAdding) return;
    _autoAdding = true;
    try {
      await _autoAddFromGalleryInner(atFinish: atFinish);
    } finally {
      _autoAdding = false;
    }
  }

  Future<void> _autoAddFromGalleryInner({required bool atFinish}) async {
    final log = _tracker.log;
    if (log == null || !log.hasStarted) return;
    final scan = await GalleryMoments.scan(log, endedAt: DateTime.now());
    if (!mounted) return;
    if (scan.status == GalleryScanStatus.denied &&
        atFinish &&
        await GalleryMoments.deniedDismissed()) {
      return;
    }
    if (!mounted) return;
    if (scan.status != GalleryScanStatus.denied && scan.candidates.isEmpty) {
      if (!atFinish) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.replayNoMedia)));
      }
      return;
    }
    final choice = await showGalleryMomentsPreview(context, scan: scan);
    if (!mounted || choice == null) return;
    if (choice.action == GalleryPreviewAction.manual) {
      await _attachFromGallery();
      return;
    }
    if (choice.action == GalleryPreviewAction.skip &&
        scan.status == GalleryScanStatus.denied &&
        atFinish) {
      await GalleryMoments.markDeniedDismissed();
    }
    if (choice.removedAssetIds.isNotEmpty) {
      await _persistGalleryExclusions(choice.removedAssetIds);
    }
    if (choice.action != GalleryPreviewAction.add) return;
    await PremiumService.loadCached();
    PremiumService.refreshInBackground();
    var added = 0;
    var skippedForPremium = 0;
    var skippedVideo = false;
    for (final candidate in choice.included) {
      final asset = scan.assetsById[candidate.assetId];
      final current = _tracker.log;
      if (asset == null || current == null) continue;
      // A re-scan/retry must not duplicate an imported asset.
      if (current.media.any(
        (item) => item.sourceAssetId == candidate.assetId,
      )) {
        continue;
      }
      // Free per-trip limit: import up to the limit, skip the rest
      // and tell the user (below) instead of silently dropping or
      // uploading moments the server would reject.
      final counts = _momentCounts(current);
      if (!PremiumLimit.canAdd(
        isPremium: PremiumService.isPremium,
        config: PremiumService.config,
        currentPhotos: counts.photos,
        currentVideos: counts.videos,
        addingVideo: candidate.isVideo,
      )) {
        skippedForPremium++;
        skippedVideo = candidate.isVideo;
        continue;
      }
      final moment = await GalleryMoments.importCandidate(
        log: current,
        candidate: candidate,
        asset: asset,
      );
      if (moment == null) continue;
      await _tracker.addMedia(moment);
      added++;
    }
    final updated = _tracker.log;
    if (updated != null) {
      TripMomentSync.syncTripInBackground(
        updated,
        JourneyStore(_tracker.cityId),
      );
    }
    if (!mounted) return;
    if (added > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.galleryAutoAdded(added))),
      );
    }
    if (skippedForPremium > 0) {
      await showPremiumLimitNotice(context, video: skippedVideo);
    }
  }

  Future<void> _persistGalleryExclusions(List<String> assetIds) async {
    final log = _tracker.log;
    if (log == null || assetIds.isEmpty) return;
    final merged = {...log.excludedGalleryAssetIds, ...assetIds}.toList();
    // JourneyStore unions exclusions on every upsert, so the
    // tracker's next persist cannot resurrect removed items.
    await JourneyStore(
      _tracker.cityId,
    ).upsertTripLog(log.copyWith(excludedGalleryAssetIds: merged));
  }

  static bool _looksLikeVideo(XFile picked) {
    final mime = (picked.mimeType ?? '').toLowerCase();
    if (mime.startsWith('video/')) return true;
    if (mime.startsWith('image/')) return false;
    final name = picked.name.toLowerCase();
    return const [
      '.mp4',
      '.mov',
      '.m4v',
      '.webm',
      '.avi',
      '.3gp',
      '.mkv',
    ].any(name.endsWith);
  }

  static String _extensionFor(XFile picked, {required bool video}) {
    final name = picked.name.toLowerCase();
    final dot = name.lastIndexOf('.');
    if (dot >= 0 && dot < name.length - 1) {
      final ext = name.substring(dot + 1);
      if (RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext)) return ext;
    }
    return video ? 'mp4' : 'jpg';
  }

  /// Copies the picked file into trip media storage, records the
  /// moment on the ongoing trip (local-first) and kicks off the
  /// server upload queue when logged in.
  Future<void> _saveMoment(XFile picked, {required bool video}) async {
    final log = _tracker.log;
    if (log == null) return;
    final relative = await TripMediaStore.import(
      File(picked.path),
      tripId: log.id,
      extension: _extensionFor(picked, video: video),
    );
    final here = log.lastPoint;
    var sizeBytes = 0;
    try {
      sizeBytes = await File(picked.path).length();
    } catch (_) {}
    final tooLarge = sizeBytes > TripMomentSync.maxUploadBytes;
    await _tracker.addMedia(
      TripMedia(
        id: 'media-${DateTime.now().microsecondsSinceEpoch}',
        kind: video ? TripMediaKind.video : TripMediaKind.photo,
        relativePath: relative,
        capturedAt: DateTime.now(),
        latitude: here?.latitude,
        longitude: here?.longitude,
        durationSec: video ? await _probeDurationSec(picked.path) : null,
        sizeBytes: sizeBytes > 0 ? sizeBytes : null,
        // Over the server cap: kept for local replay, flagged now
        // instead of failing after a long upload attempt.
        syncError: tooLarge ? 'tooLarge' : '',
      ),
    );
    final updated = _tracker.log;
    if (updated != null) {
      TripMomentSync.syncTripInBackground(
        updated,
        JourneyStore(_tracker.cityId),
      );
    }
    if (!mounted) return;
    final queued =
        updated != null &&
        updated.serverTripId.isNotEmpty &&
        ApiClient.instance.isLoggedIn;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tooLarge
              ? context.l10n.mediaTooLarge
              : queued
              ? '${context.l10n.momentAdded} ${context.l10n.mediaQueuedNote}'
              : context.l10n.momentAdded,
        ),
      ),
    );
  }

  /// Video length for the replay cap / server field; null when the
  /// clip cannot be probed (replay then uses its 20s cap).
  Future<int?> _probeDurationSec(String path) async {
    final controller = VideoPlayerController.file(File(path));
    try {
      await controller.initialize().timeout(const Duration(seconds: 10));
      final seconds = controller.value.duration.inSeconds;
      return seconds > 0 ? seconds : null;
    } catch (_) {
      return null;
    } finally {
      await controller.dispose();
    }
  }

  void _showCaptureError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
    );
  }

  bool _finishing = false;
  bool _autoAdding = false;

  Future<void> _finish() async {
    if (_finishing) return;
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.finishTripConfirmTitle,
      message: l10n.finishTripConfirmMessage,
      confirmLabel: l10n.finishTrip,
      destructive: false,
    );
    if (!ok || !mounted) return;
    // Auto-add gallery moments first, so the caption count, the
    // post and the auto-Clip all include the kept photos/videos —
    // and only those (removed ones are excluded before posting).
    await _autoAddFromGallery(atFinish: true);
    if (!mounted) return;
    final log = _tracker.log;
    // Auto blog caption from the local trip data (offline/guest
    // safe): start/end, distance, duration, transport, places the
    // track passed and photo/video moments. Saved on the trip;
    // editable later when posting from the detail screen.
    final generatedCaption = log == null
        ? ''
        : TripBlogCaption.generate(
            log.copyWith(endedAt: DateTime.now()),
            visited: TripSummary.visitedPlaces(
              log,
              candidates: widget.places,
            ),
            languageCode: Localizations.localeOf(context).languageCode,
          );
    // Relive-style finish: do NOT post yet. The trip finishes
    // private (Only me); the user reviews/removes media on the
    // trip detail screen first, then creates the video / posts
    // from there with a visibility they choose at that point.
    const shareVisibility = 'PRIVATE';
    final shareCaption = generatedCaption;
    setState(() => _finishing = true);
    // Free trips finish through FreeTripService so the end place is
    // recorded and the server finish sync is queued; route trips keep
    // the existing behaviour, with the chosen visibility stored on
    // the finished log.
    var done = log != null && log.isFromHere
        ? await FreeTripService.finishHere(
            log: log,
            store: JourneyStore(_tracker.cityId),
            visibility: shareVisibility,
            caption: shareCaption,
          )
        : await _tracker.complete();
    if (done != null &&
        !done.isFromHere &&
        (done.visibility != shareVisibility || done.caption != shareCaption)) {
      done = done.copyWith(
        visibility: shareVisibility,
        caption: shareCaption,
      );
      await JourneyStore(_tracker.cityId).upsertTripLog(done);
      // Route trips with a server post: sync caption + visibility so
      // the post / replay Clip carry the confirmed blog text.
      if (done.serverTripId.isNotEmpty && ApiClient.instance.isLoggedIn) {
        try {
          await ApiClient.instance.updatePost(
            tripId: done.serverTripId,
            visibility: shareVisibility,
            caption: shareCaption,
          );
        } catch (_) {
          // Local caption is saved; a later sync can retry.
        }
      }
    }
    if (done != null) {
      // Upload any queued moments (captured/attached/auto-added)
      // right away so the posted trip/Clip replays with them.
      TripMomentSync.syncTripInBackground(
        done,
        JourneyStore(_tracker.cityId),
      );
    }
    if (!mounted) return;
    setState(() => _finishing = false);
    if (done == null) return;
    // Capture as non-null: `done` is a var, so type promotion is lost
    // across the await below and inside the route builder closure.
    final finishedLog = done;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${l10n.tripFinished}  •  ${TripLog.formatClock(finishedLog.elapsedDurationAt(DateTime.now()))}  •  ${TripLog.formatKm(finishedLog.distanceMeters)}',
        ),
      ),
    );
    // Straight to the trip detail screen (not posted yet): review
    // the photo/video row, remove unwanted media, then create
    // video / post from there. Free trips have no route places,
    // so fall back to the cached city catalog for places-visited.
    var candidates = widget.places;
    if (candidates.isEmpty) {
      final catalogs = await CatalogStore.load();
      final sameCity = [
        for (final catalog in catalogs)
          if (catalog.city.id == _tracker.cityId) ...catalog.places,
      ];
      candidates = sameCity.isNotEmpty
          ? sameCity
          : [for (final catalog in catalogs) ...catalog.places];
      if (!mounted) return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => TripLogDetailPage(
          log: finishedLog,
          route: widget.route,
          data: BaganData(places: candidates, routes: [widget.route]),
          justFinished: true,
        ),
      ),
    );
  }

  Future<void> _cancelTrip() async {
    if (_finishing) return;
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.cancelTripConfirmTitle,
      message: l10n.cancelTripConfirmMessage,
      confirmLabel: l10n.cancelTrip,
    );
    if (!ok || !mounted) return;
    final log = _tracker.log;
    if (log == null) return;
    setState(() => _finishing = true);
    final cancelled = await FreeTripService.cancelHere(
      log: log,
      store: JourneyStore(_tracker.cityId),
    );
    if (!mounted) return;
    setState(() => _finishing = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.tripCancelled)));
    Navigator.of(context).pop(cancelled);
  }

  Future<void> _toggleLive(PostVisibility? visibility) async {
    final live = LiveShare.instance;
    if (visibility == null) {
      await live.stop();
      return;
    }
    if (!AppSettings.instance.isLoggedIn) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Live မျှဝေရန် အကောင့်ဝင်ပါ။')),
      );
      return;
    }
    final log = _tracker.log;
    if (log == null || !log.hasStarted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ခရီးစဉ် Start ပြီးမှ Live ပြနိုင်သည်။')),
      );
      return;
    }
    try {
      await live.start(
        title: log.routeName,
        mode: TravelPost(
          id: log.id,
          title: log.routeName,
          visibility: visibility,
          createdAt: DateTime.now(),
          mode: log.mode,
        ).apiMode,
        visibility: visibility,
        here: log.lastPoint,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openSettings() async {
    final log = _tracker.log;
    if (log == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([
          _tracker,
          _settings,
          LiveShare.instance,
        ]),
        builder: (context, _) {
          final current = _tracker.log ?? log;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ခရီးစဉ် ဆက်တင်', style: Theme.of(context).textTheme.titleLarge),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto pause'),
                  subtitle: const Text('ရပ်နားရင် ခရီးစဉ် ခဏရပ်မည်'),
                  value: _settings.autoPause,
                  onChanged: (value) async {
                    await _settings.setAutoPause(value);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Keep screen awake'),
                  subtitle: const Text('သွားနေစဉ် စခရင် လင်းထားမည်'),
                  value: _settings.keepAwake,
                  onChanged: (value) async {
                    await _settings.setKeepAwake(value);
                    await _tracker.applySettings();
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    _settings.voiceGuidanceEnabled
                        ? Icons.volume_up_outlined
                        : Icons.volume_off_outlined,
                  ),
                  title: Text(context.l10n.voiceGuidanceTitle),
                  subtitle: Text(context.l10n.voiceGuidanceSubtitle),
                  value: _settings.voiceGuidanceEnabled,
                  onChanged: (value) async {
                    await _settings.setVoiceGuidanceEnabled(value);
                    await _tracker.applySettings();
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.public),
                  title: const Text('Public Live'),
                  subtitle: const Text('လမ်းကြောင်းကို လူထုသို့ တိုက်ရိုက်ပြမည်'),
                  value:
                      LiveShare.instance.isSharing &&
                      LiveShare.instance.visibility == PostVisibility.public,
                  onChanged: (value) => _toggleLive(
                    value ? PostVisibility.public : null,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.group),
                  title: const Text('Friends Live'),
                  subtitle: const Text('သူငယ်ချင်းများနှင့် ခရီးစဉ် မျှဝေမည်'),
                  value:
                      LiveShare.instance.isSharing &&
                      LiveShare.instance.visibility == PostVisibility.friends,
                  onChanged: (value) => _toggleLive(
                    value ? PostVisibility.friends : null,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Activity', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final mode in TransportMode.values)
                      ChoiceChip(
                        avatar: Icon(mode.icon, size: 18),
                        label: Text(mode.label),
                        selected: current.mode == mode,
                        onSelected: (_) => _tracker.setMode(mode),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _controls(TripLog log) {
    if (!log.hasStarted) {
      return _TripControlButton(
        kind: _TripControlKind.start,
        onPressed: _tracker.begin,
      );
    }
    return Row(
      children: [
        Expanded(
          child: _TripControlButton(
            kind: log.isPaused
                ? _TripControlKind.resume
                : _TripControlKind.pause,
            onPressed: log.isPaused
                ? _tracker.resumeManual
                : _tracker.pauseManual,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _TripControlButton(
            kind: _TripControlKind.finish,
            onPressed: _finish,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final log = _tracker.log;
    final theme = Theme.of(context);
    if (log == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final mapped = widget.places.where((place) => place.hasLocation).toList();
    final track = [for (final point in log.track) point.point];
    final here = log.lastPoint ?? _current;
    // Connector from the current GPS position onto the planned
    // route (nearest route point). Recomputed every build, so it
    // follows the traveller as they move and vanishes once they
    // are on the route or a re-route starts from here.
    final connector = here == null
        ? const <LatLng>[]
        : TripRouteGuidance.connectorRoute(here, _plannedRoute);
    final center =
        here ?? mapped.firstOrNull?.point ?? TripSession.city.point;
    final paused = log.isPaused;
    final statusLabel = log.isReady
        ? 'စတင်ရန်'
        : paused
        ? 'ရပ်နား'
        : 'သွားနေသည်';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.route.name),
        actions: [
          IconButton(
            tooltip: context.l10n.voiceGuidanceTitle,
            onPressed: () async {
              await _settings.setVoiceGuidanceEnabled(
                !_settings.voiceGuidanceEnabled,
              );
              await _tracker.applySettings();
              if (_settings.voiceGuidanceEnabled) {
                unawaited(_speak(VoiceAnnouncementKind.tripStarted));
              }
            },
            icon: Icon(
              _settings.voiceGuidanceEnabled
                  ? Icons.volume_up_outlined
                  : Icons.volume_off_outlined,
            ),
          ),
          IconButton(
            tooltip: 'ဆက်တင်',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          if (paused)
            MaterialBanner(
              content: Text(
                log.autoPaused
                    ? 'ရပ်နားနေသည် — ခရီးစဉ်ကို အလိုအလျောက် ခဏရပ်ထားပါသည်။'
                    : 'ခရီးစဉ် ခဏရပ်ထားပါသည်။',
              ),
              leading: Icon(log.mode.icon),
              actions: [
                TextButton(
                  onPressed: _tracker.resumeManual,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.primary,
                  ),
                  child: const Text('Start'),
                ),
              ],
            ),
          if (_tracker.error != null)
            Material(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_tracker.error!),
              ),
            ),
          // Degraded background tracking: recording continues, but
          // without Always it may not survive closing the app.
          if (log.hasStarted &&
              _tracker.backgroundAccess ==
                  BackgroundLocationAccess.whileInUse)
            MaterialBanner(
              content: Text(context.l10n.backgroundTrackingNote),
              leading: const Icon(Icons.location_on_outlined),
              actions: [
                TextButton(
                  onPressed: () => _tracker.requestBackgroundAccess(),
                  child: const Text('Allow'),
                ),
              ],
            ),
          // Offline media queue state for this trip.
          if (log.pendingMediaCount > 0)
            Material(
              color: theme.colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                child: Row(
                  children: [
                    Icon(
                      log.blockedMediaCount > 0
                          ? Icons.cloud_off_outlined
                          : Icons.cloud_upload_outlined,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        log.media.any(
                              (item) => item.syncError == 'premiumRequired',
                            )
                            ? context.l10n.premiumRequiredNotice
                            : log.blockedMediaCount > 0
                            ? context.l10n.mediaSyncBlocked
                            : context.l10n.mediaPendingCount(
                                log.pendingMediaCount,
                              ),
                      ),
                    ),
                    if (log.media.any(
                      (item) => item.syncError == 'premiumRequired',
                    ))
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PremiumPage(),
                          ),
                        ),
                        child: Text(context.l10n.premiumTitle),
                      )
                    else
                      TextButton(
                        onPressed: () => TripMomentSync.retryNow(),
                        child: const Text('Retry'),
                      ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                CircleAvatar(child: Icon(log.mode.icon)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${log.mode.label}  •  $statusLabel',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                _Stat(
                  label: 'အကွာအဝေး',
                  value: TripLog.formatKm(log.distanceMeters),
                  align: TextAlign.left,
                ),
                _Stat(
                  label: 'ကြာချိန်',
                  value: TripLog.formatClock(log.movingDurationAt(_now)),
                  align: TextAlign.center,
                ),
                _Stat(
                  label: 'အရှိန်',
                  value: !log.hasStarted || paused
                      ? '0 km/h'
                      : TripLog.formatKmh(_tracker.currentSpeedMps),
                  align: TextAlign.right,
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 15,
                    maxZoom: MapBasemap.maxZoomFor(_satellite),
                    onMapReady: () {
                      _mapReady = true;
                      _moveToCurrent();
                    },
                    onMapEvent: (event) {
                      final next = event.camera.rotation;
                      if ((next - _rotation).abs() > 0.2) {
                        setState(() => _rotation = next);
                      }
                    },
                  ),
                  children: [
                    MapBasemap.layer(satellite: _satellite),
                    // Connector from the current GPS position to
                    // the nearest point on the planned route, in
                    // the same blue so it reads as one route to
                    // follow from here. Slightly thinner than the
                    // route itself; drawn first so the route joins
                    // over it.
                    if (connector.length > 1)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: connector,
                            strokeWidth: 8,
                            color: Colors.white,
                          ),
                          Polyline(
                            points: connector,
                            strokeWidth: 5,
                            color: const Color(0xFF1A73E8),
                          ),
                        ],
                      ),
                    // Planned route to follow: blue with a white
                    // casing, drawn from the start. Travelled track
                    // on top in terracotta, so the two never merge
                    // into one colour.
                    if (_plannedRoute.length > 1)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: _plannedRoute,
                            strokeWidth: 9,
                            color: Colors.white,
                          ),
                          Polyline(
                            points: _plannedRoute,
                            strokeWidth: 6,
                            color: const Color(0xFF1A73E8),
                          ),
                        ],
                      ),
                    if (track.length > 1)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: track,
                            strokeWidth: 5,
                            color: Brand.terracotta,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        for (final (index, place) in mapped.indexed)
                          Marker(
                            point: place.point!,
                            width: 128,
                            height: 24,
                            alignment: Alignment.center,
                            rotate: true,
                            child: PagodaMapPin(
                              // Priority number: 1 is the first
                              // planned stop (nearest-first order).
                              // Guidance only — the traveller may
                              // visit in any order they like.
                              order: index + 1,
                              name: place.mmName,
                              icon: place.kind.icon,
                              color: place.kind.color,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PlaceDetailPage(place: place),
                                ),
                              ),
                            ),
                          ),
                        for (final item in log.timeline)
                          if (item.point != null)
                            Marker(
                              point: item.point!,
                              width: 28,
                              height: 28,
                              child: Icon(
                                item.isVideo
                                    ? Icons.videocam
                                    : Icons.photo_camera,
                                color: theme.colorScheme.tertiary,
                                size: 20,
                              ),
                            ),
                        if (here != null)
                          Marker(
                            point: here,
                            width: 40,
                            height: 40,
                            child: Icon(
                              log.hasStarted ? log.mode.icon : Icons.my_location,
                              color: Brand.terracotta,
                              size: 32,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                if (_plannedRoute.length > 1 || connector.length > 1)
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 18,
                              height: 5,
                              color: const Color(0xFF1A73E8),
                            ),
                            const SizedBox(width: 6),
                            const Text('သွားမည့်လမ်း'),
                            const SizedBox(width: 10),
                            Container(
                              width: 18,
                              height: 5,
                              color: Brand.terracotta,
                            ),
                            const SizedBox(width: 6),
                            const Text('သွားပြီးလမ်း'),
                            if (_rerouting) ...[
                              const SizedBox(width: 10),
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text('လမ်းကြောင်း ပြန်ရှာနေသည်'),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 12,
                  bottom: 16,
                  child: Column(
                    children: [
                      SatelliteToggleButton(
                        satellite: _satellite,
                        heroTag: 'trip-satellite',
                        onPressed: _toggleSatellite,
                      ),
                      const SizedBox(height: 12),
                      CompassButton(
                        rotation: _rotation,
                        onPressed: _resetNorth,
                      ),
                      const SizedBox(height: 12),
                      FloatingActionButton.small(
                        heroTag: 'trip-gps',
                        tooltip: 'လက်ရှိတည်နေရာ',
                        onPressed: _locating ? null : _goToMyLocation,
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
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (log.timeline.isNotEmpty)
                    SizedBox(
                      height: 72,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: log.timeline.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final item = log.timeline[index];
                          return _MediaChip(
                            item: item,
                            index: index + 1,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => TripMediaViewerPage(
                                  media: log.timeline,
                                  initialIndex: index,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 8),
                  _controls(log),
                  if (log.isFromHere && log.isOpen)
                    TextButton.icon(
                      onPressed: _finishing ? null : _cancelTrip,
                      icon: const Icon(Icons.close),
                      label: Text(context.l10n.cancelTrip),
                    ),
                  if (log.hasStarted) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        IconButton.filledTonal(
                          tooltip: 'ဓာတ်ပုံ',
                          onPressed: _capturing
                              ? null
                              : () => _capture(video: false),
                          icon: const Icon(Icons.photo_camera),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'ဗီဒီယို',
                          onPressed: _capturing
                              ? null
                              : () => _capture(video: true),
                          icon: const Icon(Icons.videocam),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: context.l10n.attachFromGallery,
                          onPressed: _capturing ? null : _attachFromGallery,
                          icon: const Icon(Icons.photo_library_outlined),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Auto-add from gallery',
                          onPressed: _capturing
                              ? null
                              : () => _autoAddFromGallery(atFinish: false),
                          icon: const Icon(Icons.auto_awesome_outlined),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _TripControlKind { start, pause, resume, finish }

class _TripControlButton extends StatelessWidget {
  const _TripControlButton({required this.kind, required this.onPressed});

  final _TripControlKind kind;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Command labels stay in English in both language modes
    // (Zaw's preference); descriptive text is localized elsewhere.
    final (label, icon, background, foreground, border) = switch (kind) {
      _TripControlKind.start => (
        context.l10n.startTripNow,
        Icons.play_arrow_rounded,
        Brand.terracotta,
        Brand.cream,
        null,
      ),
      _TripControlKind.resume => (
        'Resume',
        Icons.play_arrow_rounded,
        Brand.terracotta,
        Brand.cream,
        null,
      ),
      _TripControlKind.pause => (
        'Pause',
        Icons.pause_rounded,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
        null,
      ),
      _TripControlKind.finish => (
        'Finish',
        Icons.stop_rounded,
        colors.surfaceContainerHighest,
        colors.primary,
        colors.outlineVariant,
      ),
    };
    final prominent =
        kind == _TripControlKind.start || kind == _TripControlKind.resume;
    return SizedBox(
      height: prominent ? 56 : 52,
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: prominent ? 26 : 22),
        label: Text(
          label,
          style: TextStyle(
            fontSize: prominent ? 18 : 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: colors.surfaceContainerHighest,
          elevation: prominent ? 3 : 0,
          shadowColor: prominent
              ? Brand.terracotta.withValues(alpha: 0.45)
              : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: border == null
                ? BorderSide.none
                : BorderSide(color: border),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.align = TextAlign.center,
  });
  final String label;
  final String value;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final cross = switch (align) {
      TextAlign.left || TextAlign.start => CrossAxisAlignment.start,
      TextAlign.right || TextAlign.end => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.center,
    };
    return Expanded(
      child: Column(
        crossAxisAlignment: cross,
        children: [
          Text(
            value,
            textAlign: align,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            label,
            textAlign: align,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}

class _MediaChip extends StatelessWidget {
  const _MediaChip({
    required this.item,
    required this.index,
    required this.onTap,
  });
  final TripMedia item;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File>(
      future: TripMediaStore.resolve(item.relativePath),
      builder: (context, snapshot) {
        final file = snapshot.data;
        return InkWell(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 96,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!item.isVideo && file != null && file.existsSync())
                    Image.file(file, fit: BoxFit.cover)
                  else
                    ColoredBox(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      child: Icon(item.isVideo ? Icons.videocam : Icons.image),
                    ),
                  Positioned(
                    left: 4,
                    bottom: 4,
                    child: Text(
                      '$index',
                      style: const TextStyle(
                        color: Colors.white,
                        shadows: [Shadow(blurRadius: 4)],
                      ),
                    ),
                  ),
                  if (item.syncPending && item.relativePath.isNotEmpty)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: Icon(
                        item.isSyncBlocked
                            ? Icons.cloud_off
                            : Icons.cloud_upload_outlined,
                        color: Colors.white,
                        size: 16,
                        shadows: const [Shadow(blurRadius: 4)],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
