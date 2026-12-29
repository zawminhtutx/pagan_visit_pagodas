import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/services/media_repair.dart';
import 'package:bagan_pilgrimage/services/profile_photo.dart';
import 'package:bagan_pilgrimage/services/trip_moment_sync.dart';

/// Renders [builder] with [post]'s media resolved local-first:
/// the owner's on-device moment files replace (possibly dead)
/// server URLs, and this trip's local moments the feed payload did
/// not embed are included. Starts from the payload media so there
/// is no layout flash, then swaps in the resolved list. Used by
/// the post card (strip + map pins); detail/profile resolve the
/// same way through [LocalMediaIndex].
class ResolvedMediaBuilder extends StatefulWidget {
  const ResolvedMediaBuilder({
    super.key,
    required this.post,
    required this.builder,
  });

  final TravelPost post;
  final Widget Function(BuildContext context, List<PostMedia> media) builder;

  @override
  State<ResolvedMediaBuilder> createState() => _ResolvedMediaBuilderState();
}

class _ResolvedMediaBuilderState extends State<ResolvedMediaBuilder> {
  late List<PostMedia> _media = widget.post.media;

  @override
  void initState() {
    super.initState();
    // Backend flagged the server file missing: kick the owner
    // re-upload heal now, not only after a tile fails to load.
    _noteBroken(widget.post);
    _resolve();
  }

  @override
  void didUpdateWidget(ResolvedMediaBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.id != widget.post.id ||
        oldWidget.post.media != widget.post.media) {
      _media = widget.post.media;
      _noteBroken(widget.post);
      _resolve();
    }
  }

  void _noteBroken(TravelPost post) {
    for (final item in post.media) {
      if (!item.needsRepair) continue;
      TripMomentSync.noteBrokenUrl(
        item.url,
        clientId: item.clientId,
        serverId: item.id,
        serverTripId: post.clipTripId.isNotEmpty
            ? post.clipTripId
            : (post.serverTripId ?? ''),
        sizeBytes: item.sizeBytes,
        isVideo: item.isVideo,
        capturedAt: item.capturedAt,
        durationSec: item.durationSec,
      );
    }
  }

  Future<void> _resolve() async {
    try {
      final index = await LocalMediaIndex.load();
      if (!mounted) return;
      final resolved = index.resolvePost(widget.post);
      if (resolved.length != _media.length ||
          resolved.any((item) => item.isLocalFile)) {
        setState(() => _media = resolved);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _media);
}

/// Clear broken-media placeholder: a dead server file (or offline
/// load) must never look like the photo/video was never posted.
/// Retry re-attempts the load and, for the owner's own moment,
/// kicks the dead-file repair re-upload.
class BrokenMediaPlaceholder extends StatelessWidget {
  const BrokenMediaPlaceholder({
    super.key,
    required this.isVideo,
    this.onRetry,
  });

  final bool isVideo;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF1A1A1A),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isVideo
                  ? Icons.videocam_off_outlined
                  : Icons.image_not_supported_outlined,
              color: Colors.white54,
              size: 44,
            ),
            const SizedBox(height: 8),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'ပုံ/ဗီဒီယို ဖွင့်မရသေးပါ',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
            if (onRetry != null)
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('ပြန်ကြိုးစားမည်'),
              ),
          ],
        ),
      ),
    );
  }
}

class PostMediaStrip extends StatelessWidget {
  const PostMediaStrip({
    super.key,
    required this.media,
    this.height = 220,
    this.onTap,
  });

  final List<PostMedia> media;
  final double height;

  /// Tap on the photo/video (swiping still pages through media).
  /// Post cards pass this to open the post detail: without it the
  /// PageView/video gesture detectors swallow the card's tap over
  /// the largest area of the card, so tapping a post did nothing.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: PageView.builder(
        itemCount: media.length,
        itemBuilder: (context, index) {
          final item = media[index];
          return Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: Colors.black,
                child: MediaFill(
                  url: item.url,
                  isVideo: item.isVideo,
                  onTap: onTap,
                ),
              ),
              if (media.length > 1)
                Positioned(
                  right: 8,
                  top: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: Text(
                        '${index + 1}/${media.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
        ),
      ),
    );
  }
}

class MediaFill extends StatelessWidget {
  const MediaFill({
    super.key,
    required this.url,
    required this.isVideo,
    this.autoplay = false,
    this.paused = false,
    this.onEnded,
    this.onReady,
    this.onTap,
    this.muted = false,
    this.loop = false,
  });

  final String url;
  final bool isVideo;
  final bool autoplay;
  final bool paused;

  /// Loop in place (story-strip previews) instead of firing
  /// [onEnded] and being rebuilt from scratch by the parent, which
  /// re-initialized the player and left a static/black cover.
  final bool loop;
  final VoidCallback? onEnded;
  final ValueChanged<Duration>? onReady;

  /// When set, tapping the video calls this instead of play/pause
  /// (post cards open the post detail).
  final VoidCallback? onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    if (isVideo) {
      return _VideoFill(
        url: url,
        autoplay: autoplay,
        paused: paused,
        onEnded: onEnded,
        onReady: onReady,
        onTap: onTap,
        muted: muted,
        loop: loop,
      );
    }
    return _ImageFill(url: url);
  }
}

class _ImageFill extends StatefulWidget {
  const _ImageFill({required this.url});
  final String url;

  @override
  State<_ImageFill> createState() => _ImageFillState();
}

class _ImageFillState extends State<_ImageFill> {
  int _attempt = 0;

  @override
  void didUpdateWidget(_ImageFill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _attempt = 0;
  }

  void _retry() {
    TripMomentSync.noteBrokenUrl(widget.url);
    ProfilePhoto.evict(widget.url);
    setState(() => _attempt += 1);
  }

  @override
  Widget build(BuildContext context) {
    final image = ProfilePhoto.provider(widget.url);
    if (image == null) {
      return BrokenMediaPlaceholder(isVideo: false, onRetry: _retry);
    }
    return Image(
      key: ValueKey('${widget.url}#$_attempt'),
      image: image,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      // Progressive: fade in over the placeholder instead of
      // popping in when the download finishes.
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) {
          return AnimatedOpacity(
            opacity: 1,
            duration: const Duration(milliseconds: 250),
            child: child,
          );
        }
        return const Center(
          child: CircularProgressIndicator(color: Colors.white54),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        // Dead server file: tell the repair queue (owner re-uploads
        // from the local copy) and show a clear placeholder with
        // retry instead of a silent broken tile.
        TripMomentSync.noteBrokenUrl(widget.url);
        return BrokenMediaPlaceholder(isVideo: false, onRetry: _retry);
      },
    );
  }
}

class _VideoFill extends StatefulWidget {
  const _VideoFill({
    required this.url,
    required this.autoplay,
    required this.paused,
    this.onEnded,
    this.onReady,
    this.onTap,
    this.muted = false,
    this.loop = false,
  });

  final String url;
  final bool autoplay;
  final bool paused;
  final VoidCallback? onEnded;
  final ValueChanged<Duration>? onReady;
  final VoidCallback? onTap;
  final bool muted;
  final bool loop;

  @override
  State<_VideoFill> createState() => _VideoFillState();
}

class _VideoFillState extends State<_VideoFill> {
  VideoPlayerController? _controller;
  bool _ended = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void didUpdateWidget(_VideoFill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller?.removeListener(_onTick);
      _controller?.dispose();
      _ended = false;
      _failed = false;
      _retries = 0;
      unawaited(_open());
      return;
    }
    _ensurePlaying();
  }

  int _retries = 0;

  Future<void> _open() async {
    final url = widget.url;
    final controller = url.startsWith('http')
        ? VideoPlayerController.networkUrl(Uri.parse(url))
        : VideoPlayerController.file(
            File(url.startsWith('file:') ? url.substring(5) : url),
          );
    _controller = controller;
    controller.addListener(_onTick);
    try {
      await controller.initialize();
    } catch (_) {
      // A failed initialize (cold server, transient network) used to
      // leave the cover static forever with an unhandled error.
      // Retry a couple of times before giving up.
      if (!mounted || _controller != controller) return;
      if (_retries < 2) {
        _retries += 1;
        controller.removeListener(_onTick);
        await controller.dispose();
        await Future<void>.delayed(const Duration(seconds: 2));
        if (mounted && _controller == controller) await _open();
      } else if (mounted && _controller == controller) {
        // Give up visibly: placeholder + retry (and dead-file
        // repair for the owner's copy), not a static icon forever.
        TripMomentSync.noteBrokenUrl(widget.url);
        setState(() => _failed = true);
      }
      return;
    }
    if (!mounted || _controller != controller) return;
    if (widget.muted) await controller.setVolume(0);
    if (widget.loop) await controller.setLooping(true);
    widget.onReady?.call(controller.value.duration);
    if (widget.autoplay && !widget.paused) {
      await controller.play();
    }
    if (mounted && _controller == controller) setState(() {});
  }

  void _ensurePlaying() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (widget.paused) {
      if (controller.value.isPlaying) controller.pause();
    } else if (widget.autoplay && !controller.value.isPlaying) {
      controller.play();
    }
  }

  void _onTick() {
    if (widget.loop) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final duration = controller.value.duration;
    if (duration == Duration.zero) return;
    if (!_ended &&
        controller.value.position >= duration - const Duration(milliseconds: 200)) {
      _ended = true;
      widget.onEnded?.call();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Self-heal: if autoplay should be running but the player is
    // paused (tab switch, rebuild, lifecycle), restart it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ensurePlaying();
    });
    final controller = _controller;
    if (_failed) {
      return BrokenMediaPlaceholder(
        isVideo: true,
        onRetry: () {
          TripMomentSync.noteBrokenUrl(widget.url);
          setState(() {
            _failed = false;
            _retries = 0;
          });
          unawaited(_open());
        },
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white54),
      );
    }
    return GestureDetector(
      onTap: widget.onTap ??
          (widget.autoplay
              ? null
              : () {
                if (controller.value.isPlaying) {
                  controller.pause();
                } else {
                  controller.play();
                }
                setState(() {});
              }),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: controller.value.size.width,
              height: controller.value.size.height,
              child: VideoPlayer(controller),
            ),
          ),
          if (!widget.autoplay && !controller.value.isPlaying)
            const Center(
              child: Icon(Icons.play_circle, color: Colors.white, size: 56),
            ),
        ],
      ),
    );
  }
}
