import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/premium_upsell_sheet.dart';

/// Full-screen route replay for a finished (or ongoing) trip.
///
/// The marker travels the recorded polyline interpolated by timestamp.
/// When playback reaches a photo/video moment, the route hides and the
/// moment takes the whole screen — photo for a few seconds, video
/// until it ends (capped at 20s) — then fades back and the route
/// resumes where it paused. Tap a moment, or Skip, to continue early.
///
/// Command labels (Play/Pause/Skip/Restart/Follow) stay in English in
/// both language modes, per Zaw's preference; descriptive text is
/// localized. Speed multiplies route travel only, never moment time.
class TripReplayPage extends StatefulWidget {
  const TripReplayPage({super.key, required this.log});

  final TripLog log;

  @override
  State<TripReplayPage> createState() => _TripReplayPageState();
}

class _TripReplayPageState extends State<TripReplayPage> {
  static const _tick = Duration(milliseconds: 50);

  late final TripReplayTimeline _timeline = TripReplayTimeline(
    log: widget.log,
  );
  final _mapController = MapController();
  Timer? _clock;

  double _progress = 0;

  /// Moments at or before this progress will not trigger. Starts at
  /// -1 so a moment at the very start of the trip still shows.
  double _armedFrom = -1;
  bool _playing = false;
  bool _finished = false;
  bool _follow = true;
  bool _mapReady = false;
  double _speed = 1;

  /// Hook opening scene: best cover photo + title + short caption
  /// for the first seconds, so the blog opens like a travel film.
  /// Tap to skip straight to the route.
  bool _showHook = true;
  Timer? _hookTimer;

  /// Background music (synthesized on-device, offline). Played
  /// through a file-backed player at low volume; paused with the
  /// replay and ducked out while a video moment plays.
  TripBlogMusicTrack _music = TripBlogMusicTrack.fromId(
    AppSettings.instance.blogMusicId,
  );
  VideoPlayerController? _musicPlayer;

  TripMedia? _activeMoment;
  final List<TripMedia> _momentQueue = [];

  /// Route position to resume from after the active/queued moments.
  /// When one tick crosses several moments the route pauses at the
  /// first, but must resume past the furthest queued one (the tick's
  /// end), or the queued moments would be crossed and shown again.
  double _resumeProgress = 0;
  Duration _momentRemaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(_tick, (_) => _onTick());
    // Start playing straight away when there is something to replay;
    // the user came here to watch it.
    _playing = !_timeline.isEmpty;
    if (_music.premium) _music = TripBlogMusicTrack.calm;
    _hookTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) setState(() => _showHook = false);
    });
    _startMusic();
  }

  Future<void> _startMusic() async {
    await _musicPlayer?.dispose();
    _musicPlayer = null;
    if (_music == TripBlogMusicTrack.none) return;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/trip-blog-${_music.id}.wav');
      if (!await file.exists()) {
        await file.writeAsBytes(
          TripBlogMusic.synthesizeWav(_music),
          flush: true,
        );
      }
      final player = VideoPlayerController.file(file);
      await player.initialize();
      await player.setLooping(true);
      await player.setVolume(0.35);
      if (!mounted) {
        await player.dispose();
        return;
      }
      _musicPlayer = player;
      if (_playing) await player.play();
    } catch (_) {
      // Music is decoration; replay must never fail because of it.
    }
  }

  void _syncMusic() {
    final player = _musicPlayer;
    if (player == null) return;
    final videoMoment = _activeMoment?.isVideo ?? false;
    if (_playing && !videoMoment) {
      player.play();
    } else {
      player.pause();
    }
  }

  Future<void> _pickMusic() async {
    final en = AppSettings.instance.localeCode == 'en';
    final picked = await showModalBottomSheet<TripBlogMusicTrack>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                en ? 'Background music' : 'နောက်ခံဂီတ',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            for (final track in TripBlogMusicTrack.values)
              ListTile(
                leading: Icon(
                  track == TripBlogMusicTrack.none
                      ? Icons.music_off_rounded
                      : Icons.music_note_rounded,
                ),
                title: Text(track.nameFor(en ? 'en' : 'my')),
                trailing: track.premium
                    ? const Icon(Icons.lock_rounded, size: 18)
                    : _music == track
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(context).pop(track),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked.premium) {
      await showPremiumUpsell(context);
      return;
    }
    setState(() => _music = picked);
    await AppSettings.instance.setBlogMusicId(picked.id);
    await _startMusic();
  }

  @override
  void dispose() {
    _hookTimer?.cancel();
    _musicPlayer?.dispose();
    _clock?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _onTick() {
    if (!mounted || !_playing) return;
    if (_activeMoment != null) {
      _momentRemaining -= _tick;
      if (_momentRemaining <= Duration.zero) _endMoment();
      return;
    }
    final routeMs = _timeline.routeReplayDuration.inMilliseconds;
    final step = _tick.inMilliseconds * _speed / routeMs;
    final next = (_progress + step).clamp(0.0, 1.0);
    final crossed = _timeline.momentsCrossed(_armedFrom, next);
    if (crossed.isNotEmpty) {
      // Pause the route exactly at the first crossed moment; any
      // others crossed in the same tick queue behind it.
      setState(() {
        _progress = _timeline.progressForMoment(crossed.first);
        _resumeProgress = next;
        _armedFrom = next;
        _momentQueue.addAll(crossed.skip(1));
      });
      _showMoment(crossed.first);
      _moveCameraToMarker();
      return;
    }
    setState(() {
      _progress = next;
      _armedFrom = next;
      if (next >= 1) {
        _playing = false;
        _finished = true;
      }
    });
    _moveCameraToMarker();
  }

  void _showMoment(TripMedia moment) {
    _syncMusicSoon();
    setState(() {
      _activeMoment = moment;
      _momentRemaining = TripReplayTimeline.displayDurationFor(moment);
    });
  }

  void _syncMusicSoon() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncMusic());

  void _endMoment() {
    if (!mounted) return;
    _syncMusicSoon();
    if (_momentQueue.isNotEmpty) {
      _showMoment(_momentQueue.removeAt(0));
      return;
    }
    setState(() {
      _activeMoment = null;
      _momentRemaining = Duration.zero;
      if (_resumeProgress > _progress) _progress = _resumeProgress;
      if (_progress >= 1) {
        _playing = false;
        _finished = true;
      }
    });
    _moveCameraToMarker();
  }

  void _togglePlay() {
    if (_finished) {
      _restart();
      return;
    }
    setState(() => _playing = !_playing);
    _syncMusic();
  }

  void _restart() {
    _hookTimer?.cancel();
    _hookTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) setState(() => _showHook = false);
    });
    setState(() {
      _showHook = true;
      _progress = 0;
      _resumeProgress = 0;
      _armedFrom = -1;
      _activeMoment = null;
      _momentQueue.clear();
      _finished = false;
      _playing = true;
    });
    _moveCameraToMarker();
  }

  void _seek(double progress) {
    setState(() {
      _progress = progress.clamp(0.0, 1.0);
      // Moments at/before the scrub point stay quiet; moments after
      // it are re-armed, so scrubbing back and playing shows them
      // again.
      _armedFrom = _progress;
      _resumeProgress = _progress;
      _activeMoment = null;
      _momentQueue.clear();
      _finished = false;
    });
    _moveCameraToMarker();
  }

  void _cycleSpeed() {
    final speeds = TripReplayTimeline.speeds;
    final index = speeds.indexOf(_speed);
    setState(() => _speed = speeds[(index + 1) % speeds.length]);
  }

  void _moveCameraToMarker() {
    if (!_mapReady || !_follow) return;
    final marker = _timeline.positionAt(_progress);
    if (marker == null) return;
    try {
      _mapController.move(marker, _mapController.camera.zoom);
    } catch (_) {
      // Map not laid out yet; the initial fit covers it.
    }
  }

  void _fitRoute() {
    final points = _timeline.framingPoints;
    if (!_mapReady || points.isEmpty) return;
    if (points.length == 1) {
      _mapController.move(points.first, 15);
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.fromLTRB(40, 80, 40, 160),
        maxZoom: 16,
      ),
    );
  }

  String _clockLabel(DateTime at) =>
      '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    if (_timeline.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.replayTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.route_outlined,
                  size: 48,
                  color: theme.colorScheme.outline,
                ),
                const SizedBox(height: 12),
                Text(l10n.replayEmpty, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      );
    }

    final marker = _timeline.positionAt(_progress);
    final framing = _timeline.framingPoints;
    final center = marker ?? framing.firstOrNull ?? const LatLng(21.17, 94.86);
    final travelled = _timeline.travelledPoints(_progress);

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: center,
                initialZoom: 14,
                maxZoom: MapBasemap.streetMaxZoom,
                onMapReady: () {
                  _mapReady = true;
                  _fitRoute();
                },
                onMapEvent: (event) {
                  // A user drag/zoom takes over from follow mode.
                  if (event.source == MapEventSource.dragStart && _follow) {
                    setState(() => _follow = false);
                  }
                },
              ),
              children: [
                MapBasemap.layer(satellite: false),
                if (_timeline.routePoints.length > 1)
                  PolylineLayer(
                    polylines: [
                      // Full route, faint: where the trip went.
                      Polyline(
                        points: _timeline.routePoints,
                        strokeWidth: 4,
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.3,
                        ),
                      ),
                      // Travelled part, solid terracotta.
                      if (travelled.length > 1) ...[
                        // Glow underlay so the travelled route reads
                        // as a lit path, not a plain line.
                        Polyline(
                          points: travelled,
                          strokeWidth: 11,
                          color: Brand.gold.withValues(alpha: 0.45),
                        ),
                        Polyline(
                          points: travelled,
                          strokeWidth: 5,
                          color: Brand.terracotta,
                        ),
                      ],
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    for (final moment in _timeline.moments)
                      if (moment.point != null)
                        Marker(
                          point: moment.point!,
                          width: 30,
                          height: 30,
                          child: _MomentPin(
                            moment: moment,
                            active: moment.id == _activeMoment?.id,
                            passed:
                                _timeline.progressForMoment(moment) <=
                                _progress,
                          ),
                        ),
                    if (marker != null)
                      Marker(
                        point: marker,
                        width: 44,
                        height: 44,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Brand.terracotta,
                            shape: BoxShape.circle,
                            border: Border.all(color: Brand.cream, width: 3),
                            boxShadow: const [
                              BoxShadow(blurRadius: 8, color: Colors.black38),
                            ],
                          ),
                          child: Icon(
                            widget.log.mode.icon,
                            color: Brand.cream,
                            size: 22,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          // Top bar: back, title, follow toggle.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.log.routeName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                _timeline.hasMoments
                                    ? l10n.replayMomentCount(
                                        _timeline.moments.length,
                                      )
                                    : l10n.replayNoMedia,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                              if (!_timeline.hasRoute)
                                Text(
                                  l10n.replayNoRoute,
                                  style: theme.textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Music',
                      onPressed: _pickMusic,
                      icon: Icon(
                        _music == TripBlogMusicTrack.none
                            ? Icons.music_off_rounded
                            : Icons.music_note_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Follow'),
                      selected: _follow,
                      onSelected: (value) {
                        setState(() => _follow = value);
                        if (value) _moveCameraToMarker();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Moment takes the whole screen; route hides behind it.
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 450),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: _activeMoment == null
                  ? const SizedBox.shrink(key: ValueKey('route'))
                  : _MomentFullscreen(
                      key: ValueKey('moment-${_activeMoment!.id}'),
                      moment: _activeMoment!,
                      playing: _playing,
                      onTap: _endMoment,
                      onVideoEnded: _endMoment,
                    ),
            ),
          ),
          // Hook opening scene over the route; tap to skip.
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              child: _showHook
                  ? _HookScene(
                      key: const ValueKey('hook'),
                      log: widget.log,
                      onTap: () {
                        _hookTimer?.cancel();
                        setState(() => _showHook = false);
                      },
                    )
                  : const SizedBox.shrink(key: ValueKey('no-hook')),
            ),
          ),
          // Controls stay above the moment so Pause/Skip always work.
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Scrubber(
                        progress: _progress,
                        momentProgresses: [
                          for (final moment in _timeline.moments)
                            _timeline.progressForMoment(moment),
                        ],
                        onSeek: _seek,
                      ),
                      Row(
                        children: [
                          Text(
                            _clockLabel(_timeline.timeAtProgress(_progress)),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '/ ${_clockLabel(_timeline.end)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.outline,
                            ),
                          ),
                          if (_finished) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                l10n.replayFinished,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                          const Spacer(),
                          TextButton(
                            onPressed: _cycleSpeed,
                            child: Text(
                              '${_speed == _speed.roundToDouble() ? _speed.toInt() : _speed}x',
                            ),
                          ),
                          IconButton(
                            tooltip: 'Restart',
                            onPressed: _restart,
                            icon: const Icon(Icons.replay),
                          ),
                          if (_activeMoment != null)
                            TextButton.icon(
                              onPressed: _endMoment,
                              icon: const Icon(Icons.skip_next),
                              label: const Text('Skip'),
                            ),
                          FilledButton.icon(
                            onPressed: _togglePlay,
                            icon: Icon(
                              _finished
                                  ? Icons.replay
                                  : _playing
                                  ? Icons.pause
                                  : Icons.play_arrow,
                            ),
                            label: Text(
                              _finished
                                  ? 'Replay'
                                  : _playing
                                  ? 'Pause'
                                  : 'Play',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MomentPin extends StatelessWidget {
  const _MomentPin({
    required this.moment,
    required this.active,
    required this.passed,
  });

  final TripMedia moment;
  final bool active;
  final bool passed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: active
            ? Brand.gold
            : passed
            ? Brand.terracotta
            : colors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: Brand.terracotta, width: 2),
      ),
      child: Icon(
        moment.isVideo ? Icons.videocam : Icons.photo_camera,
        size: 16,
        color: active || passed ? Brand.cream : Brand.terracotta,
      ),
    );
  }
}

/// Progress slider with a dot for every moment on the timeline.
class _Scrubber extends StatelessWidget {
  const _Scrubber({
    required this.progress,
    required this.momentProgresses,
    required this.onSeek,
  });

  final double progress;
  final List<double> momentProgresses;
  final ValueChanged<double> onSeek;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Slider thumb travel is inset by roughly half its width.
        const inset = 12.0;
        final trackWidth = (constraints.maxWidth - inset * 2).clamp(
          0.0,
          double.infinity,
        );
        return Stack(
          alignment: Alignment.center,
          children: [
            Slider(value: progress, onChanged: onSeek),
            for (final momentProgress in momentProgresses)
              Positioned(
                left: inset + trackWidth * momentProgress - 4,
                child: IgnorePointer(
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Brand.gold,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 1),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One moment full-screen over the hidden route. Tap anywhere (or the
/// Skip button in the controls) to return to the route early.
class _MomentFullscreen extends StatelessWidget {
  const _MomentFullscreen({
    super.key,
    required this.moment,
    required this.playing,
    required this.onTap,
    required this.onVideoEnded,
  });

  final TripMedia moment;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback onVideoEnded;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final time =
        '${moment.capturedAt.hour.toString().padLeft(2, '0')}:${moment.capturedAt.minute.toString().padLeft(2, '0')}';
    final caption = moment.caption.trim();
    return GestureDetector(
      onTap: onTap,
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (moment.isVideo)
              _MomentVideo(
                moment: moment,
                playing: playing,
                onEnded: onVideoEnded,
              )
            else
              _MomentPhoto(moment: moment),
            Positioned(
              left: 16,
              right: 16,
              bottom: 110,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (caption.isNotEmpty)
                    Text(
                      caption,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        shadows: [Shadow(blurRadius: 6, color: Colors.black)],
                      ),
                    ),
                  Text(
                    '${moment.isVideo ? l10n.replayVideo : l10n.replayPhoto}  •  $time',
                    style: const TextStyle(
                      color: Colors.white70,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black)],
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

class _MomentPhoto extends StatelessWidget {
  const _MomentPhoto({required this.moment, this.fit = BoxFit.contain});

  final TripMedia moment;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (moment.relativePath.isNotEmpty) {
      return FutureBuilder<File>(
        future: TripMediaStore.resolve(moment.relativePath),
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file != null && file.existsSync()) {
            return Image.file(file, fit: fit);
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          return _networkOrPlaceholder();
        },
      );
    }
    return _networkOrPlaceholder();
  }

  Widget _networkOrPlaceholder() {
    if (moment.remoteUrl.startsWith('http')) {
      return Image.network(
        moment.remoteUrl,
        fit: fit,
        errorBuilder: (_, _, _) {
          TripMomentSync.noteBrokenUrl(moment.remoteUrl);
          return const _MomentPlaceholder(isVideo: false);
        },
      );
    }
    return const _MomentPlaceholder(isVideo: false);
  }
}

class _MomentVideo extends StatefulWidget {
  const _MomentVideo({
    required this.moment,
    required this.playing,
    required this.onEnded,
  });

  final TripMedia moment;
  final bool playing;
  final VoidCallback onEnded;

  @override
  State<_MomentVideo> createState() => _MomentVideoState();
}

class _MomentVideoState extends State<_MomentVideo> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    VideoPlayerController? controller;
    if (widget.moment.relativePath.isNotEmpty) {
      final file = await TripMediaStore.resolve(widget.moment.relativePath);
      if (await file.exists()) {
        controller = VideoPlayerController.file(file);
      }
    }
    if (controller == null && widget.moment.remoteUrl.startsWith('http')) {
      controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.moment.remoteUrl),
      );
    }
    if (controller == null) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    _controller = controller;
    controller.addListener(_onVideoTick);
    try {
      await controller.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      if (widget.playing) await controller.play();
    } catch (_) {
      // Dead server file: queue the owner's re-upload repair; the
      // placeholder below keeps the moment visible meanwhile.
      TripMomentSync.noteBrokenUrl(widget.moment.remoteUrl);
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onVideoTick() {
    final controller = _controller;
    if (controller == null || _ended) return;
    final value = controller.value;
    if (value.isInitialized &&
        value.duration > Duration.zero &&
        value.position >= value.duration) {
      _ended = true;
      widget.onEnded();
    }
  }

  @override
  void didUpdateWidget(covariant _MomentVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controller = _controller;
    if (controller == null || !_ready) return;
    if (widget.playing && !controller.value.isPlaying) {
      controller.play();
    } else if (!widget.playing && controller.value.isPlaying) {
      controller.pause();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const _MomentPlaceholder(isVideo: true);
    final controller = _controller;
    if (!_ready || controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: AspectRatio(
        aspectRatio: controller.value.aspectRatio == 0
            ? 16 / 9
            : controller.value.aspectRatio,
        child: VideoPlayer(controller),
      ),
    );
  }
}

class _MomentPlaceholder extends StatelessWidget {
  const _MomentPlaceholder({required this.isVideo});

  final bool isVideo;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isVideo
                ? Icons.videocam_off_outlined
                : Icons.image_not_supported_outlined,
            color: Colors.white54,
            size: 64,
          ),
          const SizedBox(height: 8),
          const Text(
            'ပုံ/ဗီဒီယို ဖွင့်မရသေးပါ',
            style: TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}


/// Opening hook: best cover photo with a slow Ken Burns zoom,
/// trip title and one short caption line. This is the first thing
/// a viewer sees, so it sells the trip before the route starts.
class _HookScene extends StatelessWidget {
  const _HookScene({super.key, required this.log, required this.onTap});

  final TripLog log;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cover = TripBlogStyle.bestCover(log);
    final en = AppSettings.instance.localeCode == 'en';
    return GestureDetector(
      onTap: onTap,
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover != null)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 1.0, end: 1.12),
                duration: const Duration(milliseconds: 3400),
                curve: Curves.easeOut,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: _MomentPhoto(moment: cover, fit: BoxFit.cover),
              )
            else
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFB8542F), Color(0xFF7A2E18)],
                  ),
                ),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                  stops: [0.45, 1],
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 130,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    log.routeName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                      shadows: [Shadow(blurRadius: 10, color: Colors.black)],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    TripBlogStyle.hookCaption(
                      log,
                      languageCode: en ? 'en' : 'my',
                    ),
                    style: const TextStyle(
                      color: Brand.gold,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      shadows: [Shadow(blurRadius: 8, color: Colors.black)],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    en ? 'Tap to watch the route' : 'လမ်းကြောင်း ကြည့်ရန် နှိပ်ပါ',
                    style: const TextStyle(color: Colors.white70),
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
