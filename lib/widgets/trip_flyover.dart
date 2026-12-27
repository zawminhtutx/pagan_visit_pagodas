import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';

enum _Shot { intro, fly, outro }

class TripFlyover extends StatefulWidget {
  const TripFlyover({
    super.key,
    required this.source,
    this.playing = true,
    this.loop = false,
    this.onFinished,
    this.showChrome = true,
  });

  final TripVideoSource source;
  final bool playing;
  final bool loop;
  final VoidCallback? onFinished;
  final bool showChrome;

  @override
  State<TripFlyover> createState() => _TripFlyoverState();
}

class _TripFlyoverState extends State<TripFlyover>
    with SingleTickerProviderStateMixin {
  final mapController = MapController();
  late final AnimationController play;
  bool mapReady = false;
  bool started = false;
  _Shot shot = _Shot.intro;

  TripVideoSource get source => widget.source;
  List<LatLng> get points => source.points;

  @override
  void initState() {
    super.initState();
    play = AnimationController(
      vsync: this,
      duration: Duration(seconds: source.flyoverSeconds),
    )..addListener(_onTick)
      ..addStatusListener(_onStatus);
  }

  @override
  void didUpdateWidget(covariant TripFlyover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source.id != source.id) {
      play.duration = Duration(seconds: source.flyoverSeconds);
      shot = _Shot.intro;
      started = false;
      play.reset();
      _fit();
      if (widget.playing) _tryPlay();
      return;
    }
    if (oldWidget.playing == widget.playing) return;
    if (widget.playing) {
      _tryPlay();
    } else if (play.isAnimating) {
      play.stop();
    }
  }

  @override
  void dispose() {
    play.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    if (widget.loop) {
      shot = _Shot.intro;
      play.forward(from: 0);
      return;
    }
    widget.onFinished?.call();
  }

  void _tryPlay() {
    if (!mapReady || !widget.playing || points.length < 2) return;
    if (play.isCompleted) {
      shot = _Shot.intro;
      play.forward(from: 0);
    } else if (!play.isAnimating) {
      play.forward();
    }
    started = true;
  }

  bool get _landscape {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return false;
    final size = views.first.physicalSize / views.first.devicePixelRatio;
    return size.width > size.height;
  }

  double get _viewMeters {
    final kilometers = source.distanceMeters / 1000;
    if (kilometers < 0.6) return 800;
    if (kilometers < 2) return 1400;
    if (kilometers < 6) return 2200;
    if (kilometers < 15) return 3400;
    if (kilometers < 40) return 5600;
    return 8500;
  }

  double _zoomForView(LatLng at) {
    Size size;
    try {
      size = mapController.camera.nonRotatedSize;
    } catch (_) {
      size = _landscape ? const Size(800, 360) : const Size(360, 720);
    }
    final span = (size.shortestSide * 0.9).clamp(240.0, 1100.0);
    final cosLat =
        math.cos(at.latitude * math.pi / 180).abs().clamp(0.25, 1.0);
    final zoom =
        math.log(156543.03392 * cosLat * span / _viewMeters) / math.ln2;
    return zoom.clamp(11.2, 14.8);
  }

  double get _momentWindow {
    final flySec = source.flyoverSeconds * 0.68;
    return (2.6 / flySec).clamp(0.07, 0.2);
  }

  TripVideoMoment? get _activeMoment {
    if (!showTrail || play.value >= 0.9) return null;
    final here = routeProgress;
    TripVideoMoment? best;
    var closest = _momentWindow;
    for (final item in source.moments) {
      final delta = (item.progress - here).abs();
      if (delta <= closest) {
        closest = delta;
        best = item;
      }
    }
    return best;
  }

  double get routeProgress {
    final t = play.value;
    if (t < 0.22 || t >= 0.9) return 1;
    return ((t - 0.22) / 0.68).clamp(0.0, 1.0);
  }

  bool get showTrail => play.value >= 0.22;

  void _fit() {
    if (!mapReady || points.length < 2) return;
    mapController.rotate(0);
    mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: _landscape
            ? const EdgeInsets.fromLTRB(100, 52, 100, 64)
            : const EdgeInsets.fromLTRB(52, 96, 52, 80),
        maxZoom: 14.0,
        minZoom: 11.2,
      ),
    );
  }

  void _onTick() {
    if (!mounted || !mapReady || points.length < 2) return;
    final t = play.value;
    final next = t < 0.22 ? _Shot.intro : (t < 0.9 ? _Shot.fly : _Shot.outro);
    if (next != shot) {
      shot = next;
      if (next != _Shot.fly) _fit();
    }
    if (next == _Shot.fly) {
      final progress = routeProgress;
      final here = pointAlong(points, progress);
      final total = pathLength(points);
      final look = total <= 0 ? 0.0 : (_viewMeters * 0.3) / total;
      final cameraAt = pointAlong(
        points,
        (progress + look).clamp(0.0, 1.0),
      );
      final headingTo = pointAlong(
        points,
        (progress + look + 0.012).clamp(0.0, 1.0),
      );
      mapController.move(cameraAt, _zoomForView(here));
      if (here.latitude != headingTo.latitude ||
          here.longitude != headingTo.longitude) {
        mapController.rotate(-bearingDegrees(here, headingTo));
      }
    }
    setState(() {});
  }

  void _toggle() {
    if (points.length < 2) return;
    if (play.isAnimating) {
      play.stop();
    } else {
      _tryPlay();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final traveled = showTrail && play.value < 0.9
        ? pathUntil(points, routeProgress)
        : points;
    final head = traveled.isEmpty ? null : traveled.last;
    return GestureDetector(
      onTap: _toggle,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: points.isEmpty
                  ? const LatLng(21.1719, 94.8606)
                  : points.first,
              initialZoom: 13,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.none,
              ),
              onMapReady: () {
                mapReady = true;
                _fit();
                if (widget.playing) _tryPlay();
              },
            ),
            children: [
              MapBasemap.layer(satellite: true),
              if (points.length > 1)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: points,
                      strokeWidth: 1.5,
                      color: const Color(0xFFFFE14A).withValues(alpha: 0.28),
                    ),
                    if (showTrail && traveled.length > 1)
                      Polyline(
                        points: traveled,
                        strokeWidth: 2.2,
                        color: const Color(0xFFFFE14A),
                        borderStrokeWidth: 0.6,
                        borderColor: const Color(0xFF8A6A00),
                      ),
                  ],
                ),
              if (showTrail)
                MarkerLayer(
                  markers: [
                    for (final item in source.moments)
                      if (item.point != null && item.progress <= routeProgress)
                        Marker(
                          point: item.point!,
                          width: 36,
                          height: 36,
                          alignment: Alignment.bottomCenter,
                          child: _PinThumb(moment: item, active: false),
                        ),
                    if (head != null)
                      Marker(
                        point: head,
                        width: 14,
                        height: 14,
                        alignment: Alignment.center,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Brand.gold,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
          if (widget.showChrome && play.value < 0.22)
            _IntroOverlay(source: source, points: points),
          if (widget.showChrome && play.value >= 0.22)
            _FlyOverlay(
              source: source,
              progress: play.value >= 0.9 ? 1 : routeProgress,
            ),
          if (widget.showChrome)
            const Positioned(top: 14, right: 14, child: _Brand()),
          if (_activeMoment != null)
            Positioned(
              left: _landscape ? 28 : 16,
              bottom: _landscape ? 28 : 52,
              child: _MomentCard(
                key: ValueKey(_activeMoment!.uri),
                moment: _activeMoment!,
                landscape: _landscape,
              ),
            ),
          if (started && !play.isAnimating && !play.isCompleted)
            const Center(
              child: Icon(
                Icons.play_circle_fill,
                color: Colors.white70,
                size: 72,
              ),
            ),
          if (points.length < 2)
            const Center(
              child: Text(
                'လမ်းကြောင်း မရှိသေးပါ',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LinearProgressIndicator(
              value: play.value,
              minHeight: 4,
              color: Brand.gold,
              backgroundColor: Colors.white24,
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroOverlay extends StatelessWidget {
  const _IntroOverlay({required this.source, required this.points});

  final TripVideoSource source;
  final List<LatLng> points;

  @override
  Widget build(BuildContext context) {
    final meters = source.distanceMeters;
    final seconds = source.durationSec;
    final hours = seconds / 3600;
    final speed = hours <= 0 ? 0.0 : (meters / 1000) / hours;
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 56, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InsetMap(points: points),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      _StatChip(
                        icon: Icons.straighten,
                        text: TripLog.formatKm(meters),
                      ),
                      _StatChip(
                        icon: Icons.timer_outlined,
                        text: _videoClock(seconds),
                      ),
                      _StatChip(
                        icon: Icons.terrain,
                        text: '${source.elevationM.round()} m',
                      ),
                      _StatChip(
                        icon: Icons.speed,
                        text: '${speed.toStringAsFixed(1)} km/h',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              _headline(source.when),
              style: TextStyle(
                color: Colors.white,
                fontSize: MediaQuery.orientationOf(context) ==
                        Orientation.landscape
                    ? 26
                    : 34,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                height: 1,
                shadows: const [Shadow(color: Colors.black54, blurRadius: 12)],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              color: Brand.gold,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                _banner(source),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}

class _FlyOverlay extends StatelessWidget {
  const _FlyOverlay({required this.source, required this.progress});

  final TripVideoSource source;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final meters = source.distanceMeters * progress;
    final seconds = (source.durationSec * progress).round();
    final gained = _climbed(source.altitudes, progress, source.elevationM);
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(56, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Initial(name: source.authorName, url: source.authorAvatar),
                const SizedBox(width: 8),
                Expanded(
                  child: _Spark(
                    altitudes: source.altitudes,
                    progress: progress,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _StatChip(
                  icon: Icons.straighten,
                  text: TripLog.formatKm(meters),
                ),
                const SizedBox(width: 8),
                _StatChip(
                  icon: Icons.timer_outlined,
                  text: _videoClock(seconds),
                ),
                const SizedBox(width: 8),
                _StatChip(
                  icon: Icons.terrain,
                  text: '${gained.round()} m',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InsetMap extends StatelessWidget {
  const _InsetMap({required this.points});

  final List<LatLng> points;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return const SizedBox(width: 92, height: 92);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 92,
        height: 92,
        child: FlutterMap(
          options: MapOptions(
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(points),
              padding: const EdgeInsets.all(12),
              maxZoom: 15,
            ),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          ),
          children: [
            MapBasemap.layer(satellite: false),
            PolylineLayer(
              polylines: [
                Polyline(
                  points: points,
                  strokeWidth: 3,
                  color: const Color(0xFF1B8EF2),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Spark extends StatelessWidget {
  const _Spark({required this.altitudes, required this.progress});

  final List<double?> altitudes;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: CustomPaint(
        painter: _SparkPainter(altitudes, progress),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.altitudes, this.progress);

  final List<double?> altitudes;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [
      for (final altitude in altitudes) ?altitude,
    ];
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.88);
    if (values.length < 2) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, size.height * 0.45, size.width, 4),
          const Radius.circular(2),
        ),
        paint,
      );
      return;
    }
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    final span = (high - low).abs() < 1 ? 1.0 : high - low;
    final path = ui.Path();
    for (var index = 0; index < values.length; index++) {
      final x = size.width * index / (values.length - 1);
      final y =
          size.height - ((values[index] - low) / span) * (size.height - 6) - 2;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, 0, size.width * progress.clamp(0.0, 1.0), size.height),
    );
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SparkPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.altitudes != altitudes;
  }
}

class _PinThumb extends StatelessWidget {
  const _PinThumb({required this.moment, required this.active});

  final TripVideoMoment moment;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: active ? 34 : 28,
      height: active ? 34 : 28,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Brand.gold, width: 1.4),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: moment.isVideo
          ? const ColoredBox(
              color: Color(0xFF111111),
              child: Icon(Icons.play_arrow, color: Colors.white, size: 16),
            )
          : _Still(uri: moment.uri, fit: BoxFit.cover),
    );
  }
}

class _MomentCard extends StatefulWidget {
  const _MomentCard({super.key, required this.moment, required this.landscape});

  final TripVideoMoment moment;
  final bool landscape;

  @override
  State<_MomentCard> createState() => _MomentCardState();
}

class _MomentCardState extends State<_MomentCard> {
  VideoPlayerController? _video;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(covariant _MomentCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moment.uri != widget.moment.uri) {
      _video?.dispose();
      _video = null;
      _ready = false;
      _open();
    }
  }

  Future<void> _open() async {
    if (!widget.moment.isVideo) return;
    final uri = widget.moment.uri;
    final controller = uri.startsWith('http')
        ? VideoPlayerController.networkUrl(Uri.parse(uri))
        : VideoPlayerController.file(
            File(uri.startsWith('file:') ? Uri.parse(uri).toFilePath() : uri),
          );
    _video = controller;
    try {
      await controller.initialize();
      await controller.setVolume(0);
      await controller.setLooping(true);
      await controller.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (mounted) setState(() => _ready = false);
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = widget.landscape;
    final width = wide ? 240.0 : 148.0;
    return Transform.rotate(
      angle: -0.035,
      child: Container(
        width: width,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: AspectRatio(
          aspectRatio: wide ? 16 / 10 : 4 / 3,
          child: ColoredBox(
            color: const Color(0xFF111111),
            child: widget.moment.isVideo
                ? (_ready && _video != null
                      ? FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: _video!.value.size.width,
                            height: _video!.value.size.height,
                            child: VideoPlayer(_video!),
                          ),
                        )
                      : const Center(
                          child: Icon(
                            Icons.play_circle,
                            color: Colors.white70,
                            size: 36,
                          ),
                        ))
                : _Still(uri: widget.moment.uri, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }
}

class _Still extends StatelessWidget {
  const _Still({required this.uri, this.fit = BoxFit.cover});

  final String uri;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    ImageProvider? image;
    if (uri.startsWith('http')) {
      image = NetworkImage(uri);
    } else {
      final path = uri.startsWith('file:') ? Uri.parse(uri).toFilePath() : uri;
      final file = File(path);
      if (file.existsSync()) image = FileImage(file);
    }
    if (image == null) return const ColoredBox(color: Color(0xFF222222));
    return Image(image: image, fit: fit);
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Brand.gold, size: 16),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
          ),
        ),
      ],
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _BrandMark(),
        SizedBox(width: 6),
        Text(
          'Travel Note',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 16,
            shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
          ),
        ),
      ],
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Brand.terracotta,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.route, size: 18, color: Brand.gold),
    );
  }
}

class _Initial extends StatelessWidget {
  const _Initial({required this.name, this.url = ''});

  final String name;
  final String url;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    if (url.startsWith('http')) {
      return CircleAvatar(radius: 16, backgroundImage: NetworkImage(url));
    }
    return CircleAvatar(
      radius: 16,
      backgroundColor: Colors.white,
      child: Text(
        initial,
        style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black),
      ),
    );
  }
}

double _climbed(List<double?> altitudes, double progress, double fallback) {
  final known = altitudes.whereType<double>().length;
  if (known < 2) return fallback * progress;
  final last = ((altitudes.length - 1) * progress)
      .round()
      .clamp(0, altitudes.length - 1);
  double gain = 0;
  double? previous;
  for (var index = 0; index <= last; index++) {
    final value = altitudes[index];
    if (value == null) continue;
    if (previous != null && value > previous + 1) gain += value - previous;
    previous = value;
  }
  return gain;
}

String _videoClock(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  if (hours > 0) return '${hours}h ${minutes}m';
  if (minutes > 0) return '${minutes}m';
  return '${seconds}s';
}

String _headline(DateTime when) {
  final hour = when.hour;
  final part = hour < 5 || hour >= 21
      ? 'ညခင်း'
      : hour < 12
      ? 'နံနက်'
      : hour < 17
      ? 'နေ့လည်'
      : 'ညနေ';
  return '$part ${_monthName(when.month)} ${when.day}';
}

String _banner(TripVideoSource source) {
  final place = source.cityName.isEmpty ? source.title : source.cityName;
  return 'ခရီးပြန်ကြည့်  •  $place';
}

String _monthName(int month) {
  const names = [
    'ဇန်နဝါရီ',
    'ဖေဖော်ဝါရီ',
    'မတ်',
    'ဧပြီ',
    'မေ',
    'ဇွန်',
    'ဇူလိုင်',
    'ဩဂုတ်',
    'စက်တင်ဘာ',
    'အောက်တိုဘာ',
    'နိုဝင်ဘာ',
    'ဒီဇင်ဘာ',
  ];
  return names[month - 1];
}
