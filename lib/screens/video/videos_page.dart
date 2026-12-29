import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/social/comments_sheet.dart';
import 'package:bagan_pilgrimage/screens/social/post_detail_page.dart';
import 'package:bagan_pilgrimage/screens/video/create_video_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/clip_replay_opener.dart';
import 'package:bagan_pilgrimage/widgets/offline_notice.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';
import 'package:bagan_pilgrimage/widgets/post_time.dart';
import 'package:bagan_pilgrimage/widgets/trip_flyover.dart';

class VideosPage extends StatefulWidget {
  const VideosPage({super.key});

  @override
  State<VideosPage> createState() => _VideosPageState();
}

class _VideosPageState extends State<VideosPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  List<TravelPost> _forYou = const [];
  List<TravelPost> _following = const [];
  bool _loading = true;
  int _forYouIndex = 0;
  int _followingIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) setState(() {});
    });
    ClipsSignal.refresh.addListener(_onClipsChanged);
    _load();
  }

  @override
  void dispose() {
    ClipsSignal.refresh.removeListener(_onClipsChanged);
    _tabs.dispose();
    super.dispose();
  }

  void _onClipsChanged() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    final forYou = await SocialService.instance.videoPosts(following: false);
    List<TravelPost> following = const [];
    if (AppSettings.instance.isLoggedIn) {
      following = await SocialService.instance.videoPosts(following: true);
    }
    if (!mounted) return;
    setState(() {
      _forYou = forYou;
      _following = following;
      _loading = false;
    });
  }

  Future<void> _create() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const CreateVideoPage(),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _like(TravelPost post, bool following) async {
    if (post.fromServer && !AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Like ပေးရန် အကောင့်ဝင်ပါ။')),
      );
      return;
    }
    if (post.fromServer && !await ensureOnline(context)) return;
    final next = await SocialService.instance.react(post);
    if (!mounted) return;
    setState(() {
      if (following) {
        _following = [
          for (final item in _following)
            if (item.id == next.id ||
                item.engagementId == next.engagementId)
              next
            else
              item,
        ];
      } else {
        _forYou = [
          for (final item in _forYou)
            if (item.id == next.id ||
                item.engagementId == next.engagementId)
              next
            else
              item,
        ];
      }
    });
  }

  Future<void> _comment(TravelPost post) async {
    if (!post.fromServer) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Server ပို့စ်မှသာ မှတ်ချက် ရေးနိုင်သည်။')),
      );
      return;
    }
    await showCommentsSheet(context, post);
  }

  bool _isOwn(TravelPost post) =>
      post.ownedBy(
        AppSettings.instance.authUserId,
        name: AppSettings.instance.authName,
      ) ||
      (post.tripLogId != null && post.tripLogId!.isNotEmpty);

  Future<void> _deleteClip(TravelPost post) async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.clipDeleteConfirmTitle,
      message: l10n.clipDeleteConfirmMessage,
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await SocialService.instance.deleteClip(post);
      if (!mounted) return;
      setState(() {
        _forYou = [for (final item in _forYou) if (item.id != post.id) item];
        _following = [
          for (final item in _following)
            if (item.id != post.id) item,
        ];
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.clipDeleted)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.clipDeleteFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      child: Stack(
        children: [
          if (_loading)
            const Center(child: CircularProgressIndicator(color: Colors.white))
          else
            TabBarView(
              controller: _tabs,
              children: [
                _Feed(
                  active: _tabs.index == 0,
                  posts: _forYou,
                  index: _forYouIndex,
                  onIndex: (value) => setState(() => _forYouIndex = value),
                  onLike: (post) => _like(post, false),
                  onComment: _comment,
                  isOwn: _isOwn,
                  onDelete: _deleteClip,
                  empty: 'Clips မရှိသေးပါ။',
                ),
                AppSettings.instance.isLoggedIn
                    ? _Feed(
                        active: _tabs.index == 1,
                        posts: _following,
                        index: _followingIndex,
                        onIndex: (value) =>
                            setState(() => _followingIndex = value),
                        onLike: (post) => _like(post, true),
                        onComment: _comment,
                        isOwn: _isOwn,
                        onDelete: _deleteClip,
                        empty: 'သူငယ်ချင်း Clips မရှိသေးပါ။',
                      )
                    : Center(
                        child: TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SignupPage(),
                            ),
                          ),
                          child: const Text(
                            'သူငယ်ချင်း ကြည့်ရန် အကောင့်ဝင်ပါ',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
              ],
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TabBar(
                      controller: _tabs,
                      dividerColor: Colors.transparent,
                      indicatorColor: Colors.white,
                      labelColor: Colors.white,
                      unselectedLabelColor: Colors.white70,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                      tabs: const [
                        Tab(text: 'အားလုံး'),
                        Tab(text: 'သူငယ်ချင်း'),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'ခရီးပြန်ကြည့် ဖန်တီးမည်',
                    onPressed: _create,
                    icon: const Icon(Icons.add_box_outlined, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Feed extends StatelessWidget {
  const _Feed({
    required this.active,
    required this.posts,
    required this.index,
    required this.onIndex,
    required this.onLike,
    required this.onComment,
    required this.empty,
    required this.isOwn,
    required this.onDelete,
  });

  final bool active;
  final List<TravelPost> posts;
  final int index;
  final ValueChanged<int> onIndex;
  final ValueChanged<TravelPost> onLike;
  final ValueChanged<TravelPost> onComment;
  final String empty;
  final bool Function(TravelPost) isOwn;
  final ValueChanged<TravelPost> onDelete;

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            empty,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ),
      );
    }
    return PageView.builder(
      scrollDirection: Axis.vertical,
      onPageChanged: onIndex,
      itemCount: posts.length,
      itemBuilder: (context, itemIndex) {
        final post = posts[itemIndex];
        return _VideoSlide(
          post: post,
          playing: active && itemIndex == index,
          onLike: () => onLike(post),
          onComment: () => onComment(post),
          own: isOwn(post),
          onDelete: () => onDelete(post),
        );
      },
    );
  }
}

class _VideoSlide extends StatelessWidget {
  const _VideoSlide({
    required this.post,
    required this.playing,
    required this.onLike,
    required this.onComment,
    required this.own,
    required this.onDelete,
  });

  final TravelPost post;
  final bool playing;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final bool own;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final source = TripVideoSource.fromPost(post);
    // Local-first: owner's video file plays even when its server
    // copy is dead; resolved list also feeds the replay cover.
    return ResolvedMediaBuilder(
      post: post,
      builder: (context, media) => Stack(
      fit: StackFit.expand,
      children: [
        // User videos autoplay muted full-screen (TikTok/Reels
        // style) while this slide is the visible one and pause
        // off-screen. Trip-replay clips keep their Replay entry:
        // the video previews behind the route overlay and tapping
        // opens the replay player. Clips without video keep the
        // replay cover / route flyover.
        if (clipVideoUrlFrom(media) != null)
          _ClipVideoPreview(
            key: ValueKey('clip-video-${post.id}-${clipVideoUrlFrom(media)}'),
            url: clipVideoUrlFrom(media)!,
            posterUrl: clipPosterUrlFrom(media),
            playing: playing,
            onTap: post.isTripReplayClip
                ? () => openClipReplay(context, post)
                : null,
          )
        else if (post.isTripReplayClip)
          _ClipReplayCover(post: post)
        else
          TripFlyover(
            key: ValueKey(source.id),
            source: source,
            playing: playing,
            loop: true,
          ),
        if (post.isTripReplayClip && clipVideoUrlFrom(media) != null) ...[
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black54],
                ),
              ),
            ),
          ),
          if (post.displayPath.length >= 2)
            IgnorePointer(
              child: CustomPaint(painter: _RoutePainter(post.displayPath)),
            ),
        ],
        Positioned(
          right: 10,
          bottom: 24,
          child: Column(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: Colors.white24,
                backgroundImage: post.authorAvatar.startsWith('http')
                    ? NetworkImage(post.authorAvatar)
                    : null,
                child: post.authorAvatar.startsWith('http')
                    ? null
                    : Text(
                        (post.authorName.isEmpty
                                ? 'ခ'
                                : post.authorName.characters.first)
                            .toUpperCase(),
                        style: const TextStyle(color: Colors.white),
                      ),
              ),
              const SizedBox(height: 16),
              IconButton(
                onPressed: onLike,
                icon: Icon(
                  post.liked ? Icons.favorite : Icons.favorite_border,
                  color: post.liked ? const Color(0xFFFF2D55) : Colors.white,
                  size: 34,
                ),
              ),
              Text(
                '${post.likeCount}',
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 8),
              IconButton(
                onPressed: onComment,
                icon: const Icon(
                  Icons.mode_comment_outlined,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              Text(
                '${post.commentCount}',
                style: const TextStyle(color: Colors.white),
              ),
              if (own && post.isTripReplayClip && post.clipId.isNotEmpty) ...[
                const SizedBox(height: 8),
                IconButton(
                  tooltip: 'Delete',
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ],
            ],
          ),
        ),
        Positioned(
          left: 16,
          right: 88,
          bottom: 20,
          // Author name, time and caption all open the post detail
          // (previously only the author name was tappable).
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PostDetailPage(post: post),
              ),
            ),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.authorName.isEmpty ? 'ခရီးသည်' : post.authorName,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                ),
              ),
              PostTimeText(
                post.createdAt,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                post.caption.isNotEmpty ? post.caption : post.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                ),
              ),
              if (post.isTripReplayClip) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      post.effectiveVisibility.icon,
                      color: Brand.gold,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        post.effectiveVisibility == PostVisibility.private
                            ? context.l10n.clipPrivateNote
                            : context.l10n.clipReplayHint,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 8),
                          ],
                        ),
                      ),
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

/// First user video attached to a clip post, if any. Empty URLs
/// (still uploading / local placeholder) never autoplay.
String? clipVideoUrl(TravelPost post) => clipVideoUrlFrom(post.media);

String? clipVideoUrlFrom(List<PostMedia> media) {
  for (final item in media) {
    if (item.isVideo && item.url.trim().isNotEmpty) return item.url;
  }
  return null;
}

/// First photo attached to a clip post, shown as the poster while
/// its video buffers.
String clipPosterUrl(TravelPost post) => clipPosterUrlFrom(post.media);

String clipPosterUrlFrom(List<PostMedia> media) {
  for (final item in media) {
    if (!item.isVideo && item.url.isNotEmpty) return item.url;
  }
  return '';
}

/// Full-screen muted autoplay preview for a user video in Clips,
/// TikTok/Reels style: plays (looping) only while its slide is the
/// visible one, pauses off-screen, on other tabs, behind pushed
/// routes and when the app backgrounds. Tap toggles play/pause
/// (or runs [onTap], e.g. opening trip replay); the speaker button
/// unmutes. Neighbouring slides initialise paused, so swiping to
/// them starts playback without a black flash.
class _ClipVideoPreview extends StatefulWidget {
  const _ClipVideoPreview({
    super.key,
    required this.url,
    required this.posterUrl,
    required this.playing,
    this.onTap,
  });

  final String url;
  final String posterUrl;
  final bool playing;
  final VoidCallback? onTap;

  @override
  State<_ClipVideoPreview> createState() => _ClipVideoPreviewState();
}

class _ClipVideoPreviewState extends State<_ClipVideoPreview>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;
  bool _muted = true;
  bool _userPaused = false;
  bool _appActive = true;
  bool _routeCurrent = true;

  bool get _shouldPlay =>
      widget.playing && !_userPaused && _appActive && _routeCurrent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current != _routeCurrent) {
      _routeCurrent = current;
      _syncPlayback();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant _ClipVideoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller?.dispose();
      _controller = null;
      _ready = false;
      _failed = false;
      _userPaused = false;
      _open();
      return;
    }
    if (oldWidget.playing != widget.playing) {
      // A fresh slide starts playing even if the user paused a
      // previous visit to it.
      if (widget.playing) _userPaused = false;
      _syncPlayback();
    }
  }

  Future<void> _open() async {
    final url = widget.url;
    final controller = url.startsWith('http')
        ? VideoPlayerController.networkUrl(Uri.parse(url))
        : VideoPlayerController.file(
            File(url.startsWith('file:') ? Uri.parse(url).toFilePath() : url),
          );
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || _controller != controller) return;
      await controller.setLooping(true);
      await controller.setVolume(_muted ? 0 : 1);
      setState(() => _ready = true);
      _syncPlayback();
    } catch (_) {
      if (mounted && _controller == controller) {
        setState(() => _failed = true);
      }
    }
  }

  void _syncPlayback() {
    final controller = _controller;
    if (controller == null || !_ready) return;
    if (_shouldPlay) {
      if (!controller.value.isPlaying) controller.play();
    } else if (controller.value.isPlaying) {
      controller.pause();
    }
    if (mounted) setState(() {});
  }

  void _tap() {
    if (widget.onTap != null) {
      widget.onTap!();
      return;
    }
    _userPaused = !_userPaused;
    _syncPlayback();
  }

  Future<void> _toggleMute() async {
    _muted = !_muted;
    await _controller?.setVolume(_muted ? 0 : 1);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          if (widget.posterUrl.isNotEmpty &&
              !_ready &&
              ProfilePhoto.provider(widget.posterUrl) != null)
            Image(
              image: ProfilePhoto.provider(widget.posterUrl)!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) {
                TripMomentSync.noteBrokenUrl(widget.posterUrl);
                return const SizedBox.shrink();
              },
            ),
          if (_ready && controller != null)
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: controller.value.size.width,
                height: controller.value.size.height,
                child: VideoPlayer(controller),
              ),
            ),
          if (!_ready && !_failed)
            const Center(
              child: CircularProgressIndicator(color: Colors.white70),
            ),
          if (_failed)
            const Center(
              child: Icon(
                Icons.videocam_off_outlined,
                color: Colors.white54,
                size: 52,
              ),
            ),
          if (_ready && _userPaused && widget.onTap == null)
            const Center(
              child: Icon(
                Icons.play_circle_fill,
                color: Colors.white70,
                size: 76,
              ),
            ),
          Positioned(
            top: 104,
            right: 12,
            child: Material(
              color: Colors.black45,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: _muted ? 'Sound on' : 'Mute',
                onPressed: _toggleMute,
                icon: Icon(
                  _muted ? Icons.volume_off : Icons.volume_up,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ),
          if (_ready && controller != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  final total = value.duration.inMilliseconds;
                  final progress = total <= 0
                      ? 0.0
                      : (value.position.inMilliseconds / total).clamp(
                          0.0,
                          1.0,
                        );
                  return LinearProgressIndicator(
                    value: progress,
                    minHeight: 3,
                    color: Brand.gold,
                    backgroundColor: Colors.white24,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Cover for a trip-replay clip in the feed: the route drawn over a
/// heritage gradient (first moment photo behind it when available),
/// with an English Replay command. Tapping anywhere opens the
/// replay player; the clip never plays as a plain video here.
class _ClipReplayCover extends StatelessWidget {
  const _ClipReplayCover({required this.post});

  final TravelPost post;

  @override
  Widget build(BuildContext context) {
    return ResolvedMediaBuilder(
      post: post,
      builder: (context, media) {
        final coverUrl = () {
          for (final item in media) {
            if (!item.isVideo && item.url.isNotEmpty) return item.url;
          }
          return '';
        }();
        return GestureDetector(
      onTap: () => openClipReplay(context, post),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF7A2E18), Brand.terracotta, Colors.black],
              ),
            ),
          ),
          if (coverUrl.isNotEmpty && ProfilePhoto.provider(coverUrl) != null)
            Image(
              image: ProfilePhoto.provider(coverUrl)!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) {
                TripMomentSync.noteBrokenUrl(coverUrl);
                return const SizedBox.shrink();
              },
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black54],
              ),
            ),
          ),
          if (post.displayPath.length >= 2)
            CustomPaint(painter: _RoutePainter(post.displayPath)),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Brand.cream.withValues(alpha: 0.92),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Brand.terracotta,
                    size: 44,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Brand.gold.withValues(alpha: 0.7),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.route_rounded, color: Brand.gold, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Replay',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
        );
      },
    );
  }
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter(this.path);

  final List<PostPathPoint> path;

  @override
  void paint(Canvas canvas, Size size) {
    if (path.length < 2) return;
    var minLat = path.first.latitude;
    var maxLat = minLat;
    var minLng = path.first.longitude;
    var maxLng = minLng;
    for (final point in path) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }
    final latSpan = math.max(maxLat - minLat, 0.0001);
    final lngSpan = math.max(maxLng - minLng, 0.0001);
    final scale = math.min(
      (size.width * 0.72) / lngSpan,
      (size.height * 0.5) / latSpan,
    );
    Offset project(PostPathPoint point) => Offset(
      size.width / 2 + (point.longitude - (minLng + maxLng) / 2) * scale,
      size.height * 0.42 - (point.latitude - (minLat + maxLat) / 2) * scale,
    );
    final route = Path()..moveTo(project(path.first).dx, project(path.first).dy);
    for (final point in path.skip(1)) {
      final offset = project(point);
      route.lineTo(offset.dx, offset.dy);
    }
    canvas.drawPath(
      route,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      route,
      Paint()
        ..color = Brand.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final point in [path.first, path.last]) {
      canvas.drawCircle(
        project(point),
        6,
        Paint()..color = Brand.cream,
      );
      canvas.drawCircle(
        project(point),
        3.5,
        Paint()..color = Brand.terracotta,
      );
    }
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) => oldDelegate.path != path;
}
