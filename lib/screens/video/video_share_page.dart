import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';

class VideoSharePage extends StatefulWidget {
  const VideoSharePage({super.key, required this.source});

  final TripVideoSource source;

  @override
  State<VideoSharePage> createState() => _VideoSharePageState();
}

class _VideoSharePageState extends State<VideoSharePage> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  TripVideoSource get source => widget.source;

  String get _summary {
    final distance = TripLog.formatKm(source.distanceMeters);
    final clock = TripLog.formatClock(Duration(seconds: source.durationSec));
    return '${dayPartTitle(source.when)} · $distance · $clock';
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _summary));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('ကူးပြီး · $_summary')));
  }

  Future<void> _post() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final tagged = source.tagged.isEmpty
          ? ''
          : 'အတူသွားသူ ${source.tagged.join(', ')}';
      final post = source.toPost(
        caption: tagged,
        visibility: PostVisibility.public,
      );
      if (post.fromServer && post.engagementId.isNotEmpty) {
        await SocialService.instance.updatePost(post);
      } else {
        await SocialService.instance.publish(post);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = source.points;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _PreviewMap(points: points),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black38,
                              Colors.transparent,
                              Colors.black26,
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 4,
                        top: 0,
                        child: IconButton(
                          tooltip: 'နောက်သို့',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.chevron_left,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 10,
                        child: Text(
                          _summary,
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
            ),
            const SizedBox(height: 28),
            const Text(
              'ခရီးပြန်ကြည့် မျှဝေမည်',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _post,
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.terracotta,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Travel Note တွင် တင်မည်'),
                ),
              ),
            ),
            const SizedBox(height: 18),
            TextButton.icon(
              onPressed: _copy,
              icon: const Icon(Icons.content_copy, color: Colors.white),
              label: const Text(
                'ကူးယူမည်',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewMap extends StatelessWidget {
  const _PreviewMap({required this.points});

  final List<LatLng> points;

  @override
  Widget build(BuildContext context) {
    final options = points.length < 2
        ? MapOptions(
            initialCenter: points.isEmpty
                ? const LatLng(21.1719, 94.8606)
                : points.first,
            initialZoom: 12,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          )
        : MapOptions(
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(points),
              padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
              maxZoom: 14,
            ),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          );
    return FlutterMap(
      options: options,
      children: [
        MapBasemap.layer(satellite: true),
        if (points.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: points,
                strokeWidth: 4,
                color: const Color(0xFFFFE14A),
                borderStrokeWidth: 1,
                borderColor: const Color(0xFF8A6A00),
              ),
            ],
          ),
      ],
    );
  }
}
