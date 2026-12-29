import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/year_recap.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/premium_service.dart';
import 'package:bagan_pilgrimage/services/profile_photo.dart';
import 'package:bagan_pilgrimage/services/social_share_export.dart';
import 'package:bagan_pilgrimage/services/year_recap_export.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';

/// Yearly Recap Trip: a short vertical film of the user's own trips
/// in the selected year, in the style of the example Zaw shared —
/// cover title card over the user's own cover photo, animated
/// satellite-map routes between the year's places (vehicle icon by
/// transport, city/country labels, `+km` counter), then a final
/// stats card (places / trips / countries / total km). Export
/// captures the stage frame by frame and encodes a real MP4 that
/// can be shared or saved to the gallery.
class YearRecapPage extends StatefulWidget {
  const YearRecapPage({super.key});

  @override
  State<YearRecapPage> createState() => _YearRecapPageState();
}

class _YearRecapPageState extends State<YearRecapPage> {
  final _stageKey = GlobalKey();
  final _mapController = MapController();
  Timer? _clock;

  bool _loading = true;
  bool _playing = false;
  bool _exporting = false;
  double _exportProgress = 0;
  Duration _elapsed = Duration.zero;
  List<int> _years = const [];
  int _year = DateTime.now().year;
  YearRecap? _recap;
  Map<String, List<TripLog>> _logsByCity = const {};
  String _coverUrl = '';
  String _avatarUrl = '';
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!_playing || _recap == null || _exporting) return;
      final next = _elapsed + const Duration(milliseconds: 50);
      if (next >= _recap!.duration) {
        setState(() {
          _elapsed = _recap!.duration;
          _playing = false;
        });
      } else {
        setState(() => _elapsed = next);
      }
      _moveCamera();
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final app = await JourneyStore.loadApp();
    if (!mounted) return;
    final logsByCity = {
      for (final entry in app.cities.entries) entry.key: entry.value.tripLogs,
    };
    final years = YearRecap.yearsIn(logsByCity);
    setState(() {
      _logsByCity = logsByCity;
      _years = years;
      _year = years.isEmpty ? DateTime.now().year : years.first;
      _coverUrl = app.profile.coverUrl;
      _avatarUrl = app.profile.avatarUrl;
      _loading = false;
    });
    _rebuild();
  }

  void _rebuild() {
    final recap = YearRecap.fromLogs(
      year: _year,
      logsByCity: _logsByCity,
      coverPhotoUrl: _coverUrl,
      avatarUrl: _avatarUrl,
    );
    setState(() {
      _recap = recap;
      _elapsed = Duration.zero;
      _playing = !recap.isEmpty;
    });
    _moveCamera();
  }

  RecapScene get _scene =>
      _recap?.sceneAt(_elapsed) ??
      const RecapScene(RecapSceneKind.cover, -1, 0);

  /// Camera follows the current leg (midpoint, zoomed to fit it);
  /// cover/stats show every place at once.
  void _moveCamera() {
    final recap = _recap;
    if (!_mapReady || recap == null || recap.places.isEmpty) return;
    final scene = _scene;
    if (scene.kind == RecapSceneKind.leg) {
      final leg = recap.legs[scene.legIndex];
      final head = leg.pointAt(scene.t);
      final center = LatLng(
        (leg.from.point.latitude + head.latitude) / 2,
        (leg.from.point.longitude + head.longitude) / 2,
      );
      _mapController.move(center, _zoomFor(leg.from.point, leg.to.point));
    } else {
      var minLat = 90.0, maxLat = -90.0, minLng = 180.0, maxLng = -180.0;
      for (final place in recap.places) {
        minLat = math.min(minLat, place.point.latitude);
        maxLat = math.max(maxLat, place.point.latitude);
        minLng = math.min(minLng, place.point.longitude);
        maxLng = math.max(maxLng, place.point.longitude);
      }
      _mapController.move(
        LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2),
        _zoomFor(LatLng(minLat, minLng), LatLng(maxLat, maxLng)),
      );
    }
  }

  double _zoomFor(LatLng a, LatLng b) {
    final span = math.max(
      (a.latitude - b.latitude).abs(),
      (a.longitude - b.longitude).abs(),
    );
    if (span <= 0.05) return 11;
    if (span <= 0.3) return 9;
    if (span <= 1) return 7.5;
    if (span <= 3) return 6;
    if (span <= 8) return 5;
    if (span <= 20) return 4;
    if (span <= 45) return 3;
    return 2;
  }

  void _togglePlay() {
    final recap = _recap;
    if (recap == null || recap.isEmpty) return;
    setState(() {
      if (_elapsed >= recap.duration) _elapsed = Duration.zero;
      _playing = !_playing;
    });
    _moveCamera();
  }

  Future<void> _export({required bool share}) async {
    final recap = _recap;
    if (recap == null || recap.isEmpty || _exporting) return;
    setState(() {
      _exporting = true;
      _playing = false;
      _exportProgress = 0;
    });
    try {
      final dir = await YearRecapExport.framesDir(recap.year);
      final totalFrames =
          (recap.duration.inMilliseconds / 1000 * YearRecapExport.fps)
              .ceil();
      for (var frame = 0; frame < totalFrames; frame++) {
        if (!mounted) return;
        setState(() {
          _elapsed = Duration(
            milliseconds: (frame * 1000 / YearRecapExport.fps).round(),
          );
          _exportProgress = frame / totalFrames;
        });
        _moveCamera();
        // Let the map tiles for this camera settle before capture.
        await Future<void>.delayed(const Duration(milliseconds: 90));
        await WidgetsBinding.instance.endOfFrame;
        final boundary =
            _stageKey.currentContext?.findRenderObject()
                as RenderRepaintBoundary?;
        if (boundary == null) throw StateError('stage not laid out');
        final image = await boundary.toImage(
          pixelRatio: YearRecapExport.width / boundary.size.width,
        );
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        if (bytes == null) throw StateError('frame capture failed');
        await File(
          YearRecapExport.framePath(dir, frame),
        ).writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      }
      final video = await YearRecapExport.encode(year: recap.year, frames: dir);
      if (!mounted) return;
      if (share) {
        await YearRecapExport.share(
          video,
          text:
              '${recap.title} • ${recap.placeCount} places • '
              '${recap.totalKm.round()} km\n— ${SocialShareExport.appName}',
        );
      } else {
        final saved = await YearRecapExport.saveToGallery(video);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved
                  ? 'Recap video ကို Gallery ထဲ သိမ်းပြီးပါပြီ'
                  : 'Gallery ထဲ သိမ်းရန် ခွင့်ပြုချက် လိုအပ်ပါသည်',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recap video ထုတ်မရပါ၊ ထပ်ကြိုးစားပါ')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _exporting = false;
          _exportProgress = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final recap = _recap;
    return Scaffold(
      backgroundColor: const Color(0xFF1D120C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1D120C),
        foregroundColor: Brand.cream,
        title: const Text('Recap Trip'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_years.length > 1)
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (final year in _years)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('$year'),
                              selected: year == _year,
                              onSelected: _exporting
                                  ? null
                                  : (_) {
                                      _year = year;
                                      _rebuild();
                                    },
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 9 / 16,
                      child: RepaintBoundary(
                        key: _stageKey,
                        child: recap == null || recap.isEmpty
                            ? _EmptyStage(year: _year)
                            : _Stage(
                                recap: recap,
                                scene: _scene,
                                mapController: _mapController,
                                onMapReady: () {
                                  _mapReady = true;
                                  _moveCamera();
                                },
                              ),
                      ),
                    ),
                  ),
                ),
                if (recap != null && !recap.isEmpty) ...[
                  LinearProgressIndicator(
                    value: recap.duration.inMilliseconds == 0
                        ? 0
                        : _elapsed.inMilliseconds /
                              recap.duration.inMilliseconds,
                    color: Brand.gold,
                    backgroundColor: Colors.white24,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                    child: Row(
                      children: [
                        IconButton.filled(
                          tooltip: _playing ? 'Pause' : 'Play',
                          onPressed: _exporting ? null : _togglePlay,
                          icon: Icon(
                            _playing ? Icons.pause : Icons.play_arrow,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Restart',
                          onPressed: _exporting
                              ? null
                              : () => setState(() {
                                  _elapsed = Duration.zero;
                                  _playing = true;
                                  _moveCamera();
                                }),
                          icon: const Icon(Icons.replay),
                        ),
                        const Spacer(),
                        if (_exporting)
                          Text(
                            'Exporting ${(_exportProgress * 100).round()}%',
                            style: const TextStyle(color: Brand.cream),
                          )
                        else ...[
                          OutlinedButton.icon(
                            onPressed: () => _export(share: false),
                            icon: const Icon(Icons.download),
                            label: const Text('Save'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: () => _export(share: true),
                            icon: const Icon(Icons.share),
                            label: const Text('Share'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _EmptyStage extends StatelessWidget {
  const _EmptyStage({required this.year});

  final int year;

  @override
  Widget build(BuildContext context) => Container(
    color: Brand.cream,
    padding: const EdgeInsets.all(28),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.flight_takeoff, size: 56, color: Brand.terracotta),
        const SizedBox(height: 16),
        Text(
          'My $year Recap Trip',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: Color(0xFF5C2E1E),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'ဒီနှစ်မှာ ပြီးဆုံးတဲ့ ခရီးစဉ် မရှိသေးပါ။ '
          'ခရီးစဉ်တစ်ခု ပြီးရင် Recap video လုပ်လို့ရပါပြီ။',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF5C2E1E), height: 1.45),
        ),
      ],
    ),
  );
}

class _Stage extends StatelessWidget {
  const _Stage({
    required this.recap,
    required this.scene,
    required this.mapController,
    required this.onMapReady,
  });

  final YearRecap recap;
  final RecapScene scene;
  final MapController mapController;
  final VoidCallback onMapReady;

  @override
  Widget build(BuildContext context) {
    final leg = scene.kind == RecapSceneKind.leg
        ? recap.legs[scene.legIndex]
        : null;
    final doneLegs = scene.kind == RecapSceneKind.stats
        ? recap.legs
        : scene.kind == RecapSceneKind.leg
        ? recap.legs.take(scene.legIndex).toList()
        : const <RecapLeg>[];
    final cumulative = leg == null
        ? (scene.kind == RecapSceneKind.stats ? recap.totalKm : 0.0)
        : leg.cumulativeKm - leg.km * (1 - scene.t);

    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: mapController,
          options: MapOptions(
            initialCenter: recap.places.first.point,
            initialZoom: 5,
            maxZoom: MapBasemap.satelliteMaxZoom,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
            onMapReady: onMapReady,
          ),
          children: [
            MapBasemap.layer(satellite: true),
            PolylineLayer(
              polylines: [
                for (final done in doneLegs) ...[
                  Polyline(
                    points: done.path,
                    strokeWidth: 7,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                  Polyline(
                    points: done.path,
                    strokeWidth: 4,
                    color: const Color(0xFF1E88E5),
                  ),
                ],
                if (leg != null) ...[
                  Polyline(
                    points: leg.pathUpTo(scene.t),
                    strokeWidth: 8,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                  Polyline(
                    points: leg.pathUpTo(scene.t),
                    strokeWidth: 4.5,
                    color: const Color(0xFF1E88E5),
                  ),
                ],
              ],
            ),
            MarkerLayer(
              markers: [
                for (final place in recap.places)
                  Marker(
                    point: place.point,
                    width: 150,
                    height: 44,
                    child: _PlaceLabel(place: place),
                  ),
                if (leg != null)
                  Marker(
                    point: leg.pointAt(scene.t),
                    width: 46,
                    height: 46,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF1E88E5),
                          width: 3,
                        ),
                        boxShadow: const [
                          BoxShadow(blurRadius: 8, color: Colors.black45),
                        ],
                      ),
                      child: Icon(
                        leg.mode.icon,
                        color: const Color(0xFF1565C0),
                        size: 24,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (scene.kind == RecapSceneKind.cover) _Cover(recap: recap),
        if (scene.kind != RecapSceneKind.cover)
          Positioned(
            top: 18,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '+${cumulative.round()} km',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        if (scene.kind == RecapSceneKind.stats) _StatsOverlay(recap: recap),
        Positioned(
          right: 10,
          bottom: 8,
          child: Text(
            SocialShareExport.showWatermark(
                  isPremium: PremiumService.isPremium,
                )
                ? SocialShareExport.appName
                : '',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontWeight: FontWeight.w700,
              shadows: const [Shadow(blurRadius: 6, color: Colors.black)],
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaceLabel extends StatelessWidget {
  const _PlaceLabel({required this.place});

  final RecapPlace place;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          place.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF263238),
          ),
        ),
      ),
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          color: const Color(0xFF1E88E5),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
      ),
    ],
  );
}

/// Opening title card over the user's own cover photo, like the
/// example's cover frame.
class _Cover extends StatelessWidget {
  const _Cover({required this.recap});

  final YearRecap recap;

  @override
  Widget build(BuildContext context) {
    final photo = ProfilePhoto.provider(recap.coverPhotoUrl);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (photo != null)
          Image(image: photo, fit: BoxFit.cover)
        else
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF7FB2D9), Color(0xFFF6F1EA)],
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.18),
                Colors.transparent,
                Colors.black.withValues(alpha: 0.35),
              ],
            ),
          ),
        ),
        Align(
          alignment: const Alignment(0, -0.55),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Text(
              'My ${recap.year} 💞 ✈️\nRecap Trip',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 34,
                height: 1.2,
                fontWeight: FontWeight.w900,
                color: Color(0xFF263238),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatsOverlay extends StatelessWidget {
  const _StatsOverlay({required this.recap});

  final YearRecap recap;

  @override
  Widget build(BuildContext context) {
    Widget stat(IconData icon, String value, String label) => Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Brand.gold, size: 26),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 34),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              recap.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                stat(Icons.place, '${recap.placeCount}', 'Places'),
                stat(Icons.route, '${recap.tripCount}', 'Trips'),
                stat(Icons.public, '${recap.countryCount}', 'Countries'),
                stat(
                  Icons.straighten,
                  '${recap.totalKm.round()}',
                  'Total km',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
