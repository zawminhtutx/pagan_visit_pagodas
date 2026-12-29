import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:photo_manager/photo_manager.dart' hide LatLng;

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';

class VideoSharePage extends StatefulWidget {
  const VideoSharePage({super.key, required this.source});

  final TripVideoSource source;

  @override
  State<VideoSharePage> createState() => _VideoSharePageState();
}

class _VideoSharePageState extends State<VideoSharePage> {
  bool _saving = false;
  final _previewKey = GlobalKey();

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

  /// Save the preview card as a PNG into the phone gallery.
  /// (No in-app posting from here anymore — posting happens from
  /// the trip detail screen, Relive-style.)
  Future<void> _saveToGallery() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final permission = await PhotoManager.requestPermissionExtend();
      if (permission != PermissionState.authorized &&
          permission != PermissionState.limited) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gallery ထဲ သိမ်းရန် ခွင့်ပြုချက် လိုအပ်ပါသည်'),
          ),
        );
        return;
      }
      final boundary =
          _previewKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw Exception('preview not ready');
      final image = await boundary.toImage(pixelRatio: 3);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('image encode failed');
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await PhotoManager.editor.saveImage(
        byteData.buffer.asUint8List(),
        filename: 'travel-note-trip-$stamp.png',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gallery ထဲ သိမ်းပြီးပါပြီ')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'သိမ်း၍ မရပါ: ${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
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
              child: RepaintBoundary(
                key: _previewKey,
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
                child: FilledButton.icon(
                  onPressed: _saving ? null : _saveToGallery,
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.terracotta,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.download_rounded),
                  label: const Text('Save'),
                ),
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
