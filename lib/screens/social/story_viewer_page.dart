import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';

class StoryViewerPage extends StatefulWidget {
  StoryViewerPage({
    super.key,
    List<StoryItem>? stories,
    List<List<StoryItem>>? rings,
    this.ringIndex = 0,
    this.start = 0,
  }) : rings = rings != null
           ? [for (final ring in rings) if (ring.isNotEmpty) ring]
           : (stories != null && stories.isNotEmpty
                 ? [stories]
                 : const <List<StoryItem>>[]);

  final List<List<StoryItem>> rings;
  final int ringIndex;
  final int start;

  @override
  State<StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<StoryViewerPage>
    with SingleTickerProviderStateMixin {
  late int _ring = widget.ringIndex.clamp(
    0,
    widget.rings.isEmpty ? 0 : widget.rings.length - 1,
  );
  late int _index = widget.start;
  late final AnimationController _progress;
  bool _paused = false;
  bool _advancing = false;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _next();
      });
    _startCurrent();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  List<StoryItem> get _ringStories =>
      widget.rings.isEmpty ? const [] : widget.rings[_ring];

  StoryItem get _current => _ringStories[_index];

  void _startCurrent() {
    _advancing = false;
    if (_ringStories.isEmpty) return;
    if (_index >= _ringStories.length) _index = 0;
    final story = _current;
    _markSeen(story);
    _prefetchNeighbours();
    _progress.stop();
    if (story.isVideo) {
      _progress
        ..duration = const Duration(seconds: 15)
        ..value = 0;
    } else {
      _progress
        ..duration = const Duration(seconds: 5)
        ..forward(from: 0);
    }
  }

  void _onVideoReady(Duration duration) {
    if (duration <= Duration.zero) return;
    _progress.duration = duration;
    if (!_paused && !_advancing) _progress.forward(from: 0);
  }

  /// Prefetch the next stories' images while this one shows, so
  /// advancing (and first opening, via the strip's prefetch) does
  /// not stall on a download.
  void _prefetchNeighbours() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final upcoming = <StoryItem>[
        if (_index + 1 < _ringStories.length) _ringStories[_index + 1],
        if (_index + 2 < _ringStories.length) _ringStories[_index + 2],
        if (_ring + 1 < widget.rings.length &&
            widget.rings[_ring + 1].isNotEmpty)
          widget.rings[_ring + 1].first,
      ];
      for (final item in upcoming) {
        if (item.isVideo) continue;
        final image = ProfilePhoto.provider(item.mediaUrl);
        if (image != null) precacheImage(image, context);
      }
    });
  }

  Future<void> _markSeen(StoryItem story) async {
    try {
      await ApiClient.instance.viewStory(story.id);
    } catch (_) {}
  }

  void _next() {
    if (!mounted || _advancing) return;
    _advancing = true;
    if (_index < _ringStories.length - 1) {
      setState(() => _index += 1);
      _startCurrent();
      return;
    }
    if (_ring < widget.rings.length - 1) {
      setState(() {
        _ring += 1;
        _index = 0;
      });
      _startCurrent();
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _prev() {
    if (_index > 0) {
      setState(() => _index -= 1);
      _startCurrent();
      return;
    }
    if (_ring > 0) {
      final previous = widget.rings[_ring - 1];
      setState(() {
        _ring -= 1;
        _index = previous.length - 1;
      });
      _startCurrent();
      return;
    }
    _progress.forward(from: 0);
  }

  void _pause() {
    if (_paused) return;
    setState(() => _paused = true);
    _progress.stop();
  }

  void _resume() {
    if (!_paused) return;
    setState(() => _paused = false);
    _progress.forward();
  }

  String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'ယခု';
    if (diff.inHours < 1) return '${diff.inMinutes} မိနစ်';
    if (diff.inHours < 24) return '${diff.inHours} နာရီ';
    return '${diff.inDays} ရက်';
  }

  @override
  Widget build(BuildContext context) {
    final stories = _ringStories;
    if (widget.rings.isEmpty || stories.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Text('Story မရှိပါ။', style: TextStyle(color: Colors.white)),
        ),
      );
    }
    final current = _current;
    final avatar = ProfilePhoto.provider(current.user.avatarUrl);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          onTapUp: (details) {
            final width = MediaQuery.sizeOf(context).width;
            if (details.globalPosition.dx < width * 0.3) {
              _prev();
            } else {
              _next();
            }
          },
          onLongPressStart: (_) => _pause(),
          onLongPressEnd: (_) => _resume(),
          child: Stack(
            fit: StackFit.expand,
            children: [
              MediaFill(
                key: ValueKey(current.id),
                url: current.mediaUrl,
                isVideo: current.isVideo,
                autoplay: true,
                paused: _paused,
                onReady: current.isVideo ? _onVideoReady : null,
                onEnded: current.isVideo ? _next : null,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x99000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0x99000000),
                    ],
                    stops: [0, 0.16, 0.7, 1],
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                      child: AnimatedBuilder(
                        animation: _progress,
                        builder: (context, _) {
                          return Row(
                            children: [
                              for (var i = 0; i < stories.length; i++)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 1.5,
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: i < _index
                                            ? 1
                                            : i > _index
                                            ? 0
                                            : _progress.value,
                                        minHeight: 2.4,
                                        backgroundColor: Colors.white24,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 4, 0),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: const Color(0xFF3A3B3C),
                            backgroundImage: avatar,
                            child: avatar == null
                                ? Text(
                                    current.user.initial,
                                    style: const TextStyle(color: Colors.white),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  current.user.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  _timeAgo(current.createdAt),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            color: Colors.white,
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (current.caption.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                        child: Text(
                          current.caption,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 8),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
