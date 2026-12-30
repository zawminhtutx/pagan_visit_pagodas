import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:photo_manager/photo_manager.dart' hide LatLng;
import 'package:share_plus/share_plus.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/trip_video_job_card.dart';

/// Portrait Create Video / share screen (Zaw, 2026-12-30): rounded
/// satellite preview card at the top with the trip title, date,
/// distance and duration overlaid, the big
/// 'ခရီးပြန်ကြည့် မျှဝေမည်' heading, a prominent terracotta Save
/// button, then the server create / watch / share-file card.
/// Replaces the old black landscape replay (Replay / Next) step:
/// Create Video now opens this screen directly. TravelNote's own
/// look (terracotta/cream/gold), not a copy of another app.
///
/// Save stores the actual rendered MP4 in the gallery once the job
/// is ready; before that it explains to create the video first.
/// Saving the preview card as a PNG stays as a secondary action.
class VideoSharePage extends StatefulWidget {
  const VideoSharePage({super.key, required this.source, this.autoCreate = false});

  final TripVideoSource source;

  /// Begin rendering on open and show progress on this portrait screen.
  final bool autoCreate;

  @override
  State<VideoSharePage> createState() => _VideoSharePageState();
}

class _VideoSharePageState extends State<VideoSharePage> {
  bool _saving = false;
  TripVideoJob? _job;
  final _previewKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _loadLatestJob();
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  TripVideoSource get source => widget.source;

  String get _readyVideoUrl {
    final job = _job;
    if (job != null && job.isReady) return job.videoUrl;
    return source.post?.blogVideoUrl ?? '';
  }

  String get _meta {
    final distance = TripLog.formatKm(source.distanceMeters);
    final clock = TripLog.formatClock(Duration(seconds: source.durationSec));
    final date = source.when;
    return '${date.day}/${date.month}/${date.year} · $distance · $clock';
  }

  /// The embedded card reports its job too; loading it here as well
  /// means Save works even before the card below has polled.
  Future<void> _loadLatestJob() async {
    final serverTripId = source.log?.serverTripId ?? '';
    if (serverTripId.isEmpty || !AppSettings.instance.isLoggedIn) return;
    try {
      final jobs = await ApiClient.instance.tripVideoJobs(serverTripId);
      if (!mounted || jobs.isEmpty) return;
      setState(() => _job = jobs.first);
    } catch (_) {
      // Offline / old backend: the card below still queues Pending.
    }
  }

  Future<bool> _ensureGalleryPermission() async {
    final permission = await PhotoManager.requestPermissionExtend();
    if (permission == PermissionState.authorized ||
        permission == PermissionState.limited) {
      return true;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gallery ထဲ သိမ်းရန် ခွင့်ပြုချက် လိုအပ်ပါသည်'),
        ),
      );
    }
    return false;
  }

  /// Save the rendered MP4 itself into the phone gallery.
  Future<void> _saveVideo() async {
    if (_saving) return;
    final url = _readyVideoUrl;
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.videoJobSaveFirst)),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      if (!await _ensureGalleryPermission()) return;
      final file = await BlogVideoShare.download(
        url: url,
        title: source.title,
        jobId: _job?.id ?? '',
      );
      await PhotoManager.editor.saveVideo(
        file,
        title: file.path.split('/').last,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.videoJobSavedToGallery)),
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

  /// Share the rendered MP4 file itself to other social apps.
  Future<void> _shareVideo() async {
    if (_saving) return;
    final url = _readyVideoUrl;
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.videoJobSaveFirst)),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final file = await BlogVideoShare.download(
        url: url,
        title: source.title,
        jobId: _job?.id ?? '',
      );
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'video/mp4')],
          text: source.title,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.shareCardFailed)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Secondary: save the preview card as a PNG into the gallery.
  Future<void> _savePreviewImage() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (!await _ensureGalleryPermission()) return;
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
    final l10n = context.l10n;
    final points = source.points;
    final log = source.log;
    final path = [
      for (final point in points)
        PostPathPoint(latitude: point.latitude, longitude: point.longitude),
    ];
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            if (_readyVideoUrl.isNotEmpty)
              AttachedTripVideoCard(
                url: _readyVideoUrl,
                title: source.title,
                tripDate: source.when,
                distanceMeters: source.distanceMeters,
                duration: Duration(seconds: source.durationSec),
                path: path,
              )
            else
              RepaintBoundary(
                key: _previewKey,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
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
                              Colors.black54,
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
                        left: 14,
                        right: 14,
                        bottom: 12,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              source.title.isEmpty
                                  ? dayPartTitle(source.when)
                                  : source.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                shadows: [
                                  Shadow(
                                    color: Colors.black54,
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _meta,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                shadows: [
                                  Shadow(
                                    color: Colors.black54,
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ),
            const SizedBox(height: 28),
            Text(
              l10n.videoJobHeading,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FilledButton.icon(
                onPressed: _saving ? null : _saveVideo,
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.terracotta,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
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
                label: Text(
                  l10n.videoJobSave,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _shareVideo,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.share_rounded),
                label: const Text(
                  'ဗီဒီယို file မျှဝေမည်',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (log != null)
              TripVideoJobCard(
                serverTripId: log.serverTripId,
                localTripId: log.id,
                title: source.title,
                tripDate: source.when,
                distanceMeters: source.distanceMeters,
                duration: Duration(seconds: source.durationSec),
                path: path,
                initialVideoUrl: source.post?.blogVideoUrl ?? '',
                autoCreate: widget.autoCreate,
                onJobChanged: (job) {
                  if (mounted && job != null) {
                    setState(() => _job = job);
                  }
                },
              )
            else if (_readyVideoUrl.isNotEmpty)
              AttachedTripVideoCard(
                url: _readyVideoUrl,
                title: source.title,
                tripDate: source.when,
                distanceMeters: source.distanceMeters,
                duration: Duration(seconds: source.durationSec),
                path: path,
              ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _saving ? null : _savePreviewImage,
              style: TextButton.styleFrom(foregroundColor: Colors.white70),
              icon: const Icon(Icons.image_outlined),
              label: Text(l10n.videoJobSavePreview),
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
