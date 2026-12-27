import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/social/comments_sheet.dart';
import 'package:bagan_pilgrimage/screens/video/create_video_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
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
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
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
                  empty: 'Travel Clips မရှိသေးပါ။',
                ),
                AppSettings.instance.isLoggedIn
                    ? _Feed(
                        posts: _following,
                        index: _followingIndex,
                        onIndex: (value) =>
                            setState(() => _followingIndex = value),
                        onLike: (post) => _like(post, true),
                        onComment: _comment,
                        empty: 'သူငယ်ချင်း Travel Clips မရှိသေးပါ။',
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
  });

  final List<TravelPost> posts;
  final int index;
  final ValueChanged<int> onIndex;
  final ValueChanged<TravelPost> onLike;
  final ValueChanged<TravelPost> onComment;
  final String empty;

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
  });

  final TravelPost post;
  final bool playing;
  final VoidCallback onLike;
  final VoidCallback onComment;

  @override
  Widget build(BuildContext context) {
    final source = TripVideoSource.fromPost(post);
    return Stack(
      fit: StackFit.expand,
      children: [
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
            ],
          ),
        ),
        Positioned(
          left: 16,
          right: 88,
          bottom: 20,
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
            ],
          ),
        ),
      ],
    );
  }
}
