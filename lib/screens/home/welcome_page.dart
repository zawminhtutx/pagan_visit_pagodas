import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/social/comments_sheet.dart';
import 'package:bagan_pilgrimage/screens/social/compose_post_page.dart';
import 'package:bagan_pilgrimage/screens/social/compose_story_page.dart';
import 'package:bagan_pilgrimage/screens/video/create_video_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/friend_search_section.dart';
import 'package:bagan_pilgrimage/widgets/offline_notice.dart';
import 'package:bagan_pilgrimage/widgets/story_publish_banner.dart';
import 'package:bagan_pilgrimage/widgets/story_strip.dart';
import 'package:bagan_pilgrimage/widgets/travel_post_card.dart';

class WelcomeHomePage extends StatefulWidget {
  const WelcomeHomePage({super.key, required this.data});

  final BaganData data;

  @override
  State<WelcomeHomePage> createState() => _WelcomeHomePageState();
}

class _WelcomeHomePageState extends State<WelcomeHomePage> {
  List<TravelPost> _posts = const [];
  List<StoryItem> _stories = const [];
  String _avatarUrl = '';
  String _name = l10n.traveler;
  bool _loading = true;
  bool _wasOnline = JourneySync.online;
  String? _shownPublishMessage;

  /// Account the current feed was loaded for ('' = guest). The home
  /// tab stays mounted across sign-in / account switch / session
  /// expiry, so without watching this the feed kept the guest (or
  /// previous account's) posts — empty after a dead token was
  /// cleared, even once the user signed back in.
  String _accountKey = AppSettings.instance.accountKey;

  @override
  void initState() {
    super.initState();
    JourneySync.instance.addListener(_onSync);
    StoryPublishQueue.instance.addListener(_onPublish);
    AppSettings.instance.addListener(_onAccountChanged);
    _loadProfile();
    _loadStories();
    _loadPosts();
  }

  @override
  void dispose() {
    JourneySync.instance.removeListener(_onSync);
    StoryPublishQueue.instance.removeListener(_onPublish);
    AppSettings.instance.removeListener(_onAccountChanged);
    super.dispose();
  }

  void _onAccountChanged() {
    if (!mounted) return;
    final key = AppSettings.instance.accountKey;
    if (key == _accountKey) return;
    _accountKey = key;
    // Drop the previous account's feed/stories at once, then load
    // this account's. Token refresh keeps the same key, so it
    // never triggers a reload.
    setState(() {
      _posts = const [];
      _stories = const [];
      _loading = true;
    });
    _refresh();
  }

  void _onSync() {
    if (!mounted) return;
    final online = JourneySync.online;
    if (online == _wasOnline) return;
    _wasOnline = online;
    if (online) {
      unawaited(StoryPublishQueue.instance.pump());
      _refresh();
    } else {
      setState(() {});
    }
  }

  void _onPublish() {
    if (!mounted) return;
    // Rebuild so the optimistic pending story appears/disappears
    // in the strip immediately.
    setState(() {});
    final queue = StoryPublishQueue.instance;
    final message = queue.lastMessage;
    if (message == null || message == _shownPublishMessage) return;
    _shownPublishMessage = message;
    if (!queue.isBusy && !queue.lastFailed) _loadStories();
  }

  /// Optimistic UI: a story being uploaded shows in the strip
  /// right away from its local file, instead of only appearing
  /// after the upload + refetch finish.
  List<StoryItem> _storiesWithPending() {
    final pending = [
      for (final job in StoryPublishQueue.instance.jobs)
        if (job.isActive)
          StoryItem(
            id: 'pending-${job.id}',
            user: SocialUser(
              id: AppSettings.instance.authUserId.isEmpty
                  ? 'me'
                  : AppSettings.instance.authUserId,
              name: _name,
              avatarUrl: _avatarUrl,
            ),
            mediaUrl: 'file:${job.filePath}',
            caption: job.caption,
            isVideo: job.isVideo,
            seen: true,
            mine: true,
            createdAt: job.createdAt,
            expiresAt: job.createdAt.add(const Duration(hours: 24)),
          ),
    ];
    if (pending.isEmpty) return _stories;
    return [...pending, ..._stories];
  }

  Future<void> _loadPosts() async {
    final key = AppSettings.instance.accountKey;
    final posts = await SocialService.instance.allPosts();
    // Account changed while loading: this feed belongs to the
    // previous account; _onAccountChanged already queued a reload.
    if (!mounted || AppSettings.instance.accountKey != key) return;
    setState(() {
      _posts = posts;
      _loading = false;
    });
  }

  void _refresh() {
    _loadProfile();
    _loadPosts();
    _loadStories();
  }

  Future<void> _loadProfile() async {
    final app = await JourneyStore.loadApp();
    if (!mounted) return;
    setState(() {
      _avatarUrl = app.profile.avatarUrl;
      _name = app.profile.shortName;
    });
  }

  Future<void> _loadStories() async {
    if (!AppSettings.instance.isLoggedIn || !JourneySync.online) {
      if (mounted) setState(() => _stories = const []);
      return;
    }
    try {
      final stories = await ApiClient.instance.stories();
      if (mounted) setState(() => _stories = stories);
    } catch (_) {
      if (mounted) setState(() => _stories = const []);
    }
  }

  void _replace(TravelPost next) {
    setState(() {
      _posts = [
        for (final post in _posts)
          if (post.id == next.id ||
              (post.engagementId.isNotEmpty &&
                  post.engagementId == next.engagementId))
            next
          else
            post,
      ];
    });
  }

  Future<void> _like(TravelPost post, [String? reaction]) async {
    if (post.fromServer && !AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.likeSignInPrompt)),
      );
      return;
    }
    // Server like needs internet; don't fake it offline.
    if (post.fromServer && !await ensureOnline(context)) return;
    final next = await SocialService.instance.react(post, reaction: reaction);
    if (mounted) _replace(next);
  }

  Future<void> _comment(TravelPost post) async {
    // Place post comments live on the place detail page (card navigates).
    if (post.isPlaceReview) return;
    if (!await ensureOnline(context)) return;
    if (!post.fromServer) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commentServerOnly)),
      );
      return;
    }
    await showCommentsSheet(context, post);
    _refresh();
  }

  Future<void> _edit(TravelPost post) async {
    final saved = await Navigator.of(context).push<TravelPost>(
      MaterialPageRoute(
        builder: (_) => ComposePostPage(data: widget.data, existing: post),
      ),
    );
    if (saved != null && mounted) _refresh();
  }

  Future<void> _delete(TravelPost post) async {
    final ok = await confirmAction(
      context,
      title: context.l10n.deletePostTitle,
      message: post.title,
    );
    if (!ok) return;
    try {
      await SocialService.instance.deletePost(post);
      if (!mounted) return;
      setState(() {
        _posts = [
          for (final item in _posts)
            if (item.id != post.id && item.engagementId != post.engagementId)
              item,
        ];
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = JourneySync.online;
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await _loadProfile();
                await _loadPosts();
                await _loadStories();
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (!online)
                    SliverToBoxAdapter(
                      child: Material(
                        color: Color(0xFFFFF3E0),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Text(context.l10n.offlineSavedPosts),
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: StoryPublishBanner()),
                  SliverToBoxAdapter(
                    child: StoryStrip(
                      stories: _storiesWithPending(),
                      onChanged: _loadStories,
                    ),
                  ),
                  // Not const: a const child is never rebuilt, so
                  // the card kept its first-build sign-in prompt
                  // after the user signed in.
                  SliverToBoxAdapter(child: FriendSearchSection()),
                  SliverToBoxAdapter(child: _createBar()),
                  if (_posts.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            context.l10n.emptyFeed,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 88),
                      sliver: SliverList.builder(
                        itemCount: _posts.length,
                        itemBuilder: (context, index) {
                          final post = _posts[index];
                          return TravelPostCard(
                            key: ValueKey(
                              post.engagementId.isNotEmpty
                                  ? post.engagementId
                                  : post.id,
                            ),
                            post: post,
                            // Place posts open the place page from the card
                            // itself; no trip edit/delete/react for them.
                            onEdit: post.isPlaceReview
                                ? null
                                : () => _edit(post),
                            onDelete: post.isPlaceReview
                                ? null
                                : () => _delete(post),
                            onLike: () => _like(post),
                            onReact: (reaction) => _like(post, reaction),
                            onComment: () => _comment(post),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  /// Posts only come from a finished trip, so there is no standalone
  /// post / share-a-place entry here. Video and Story stay reachable.
  Widget _createBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const CreateVideoPage()),
              ),
              icon: const Icon(Icons.videocam_outlined),
              label: const Text('Video'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => const ComposeStoryPage(),
                  ),
                );
                if (created == true && mounted) _loadStories();
              },
              icon: const Icon(Icons.auto_stories_outlined),
              label: const Text('Story'),
            ),
          ),
        ],
      ),
    );
  }
}
