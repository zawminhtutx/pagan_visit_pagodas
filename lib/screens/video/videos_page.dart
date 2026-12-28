import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/social/comments_sheet.dart';
import 'package:bagan_pilgrimage/screens/social/post_detail_page.dart';
import 'package:bagan_pilgrimage/screens/video/create_video_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/clip_replay_opener.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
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
    required this.posts,
    required this.index,
    required this.onIndex,
    required this.onLike,
    required this.onComment,
    required this.empty,
    required this.isOwn,
    required this.onDelete,
  });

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
          playing: itemIndex == index,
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
    return Stack(
      fit: StackFit.expand,
      children: [
        // Trip-replay clips open the route replay player (route +
        // moments) instead of playing as a plain video/flyover.
        if (post.isTripReplayClip)
          _ClipReplayCover(post: post)
        else
          TripFlyover(
            key: ValueKey(source.id),
            source: source,
            playing: playing,
            loop: true,
          ),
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
    final coverUrl = () {
      for (final item in post.media) {
        if (!item.isVideo && item.url.startsWith('http')) return item.url;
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
          if (coverUrl.isNotEmpty)
            Image.network(
              coverUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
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
