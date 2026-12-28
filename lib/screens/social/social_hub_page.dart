import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/social/comments_sheet.dart';
import 'package:bagan_pilgrimage/screens/social/compose_post_page.dart';
import 'package:bagan_pilgrimage/screens/social/friends_page.dart';
import 'package:bagan_pilgrimage/screens/social/live_map_page.dart';
import 'package:bagan_pilgrimage/screens/social/notifications_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/travel_post_card.dart';

class SocialHubPage extends StatefulWidget {
  const SocialHubPage({super.key, required this.data});

  final BaganData data;

  @override
  State<SocialHubPage> createState() => _SocialHubPageState();
}

class _SocialHubPageState extends State<SocialHubPage> {
  List<TravelPost> _posts = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    final posts = await SocialService.instance.allPosts();
    if (!mounted) return;
    setState(() {
      _posts = posts;
      _loading = false;
    });
  }

  void _refresh() => _loadPosts();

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

  Future<void> _like(TravelPost post, [String reaction = '👍']) async {
    if (post.fromServer && !AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.likeSignInPrompt)),
      );
      return;
    }
    final next = await SocialService.instance.react(
      post,
      reaction: reaction,
    );
    _replace(next);
  }

  Future<void> _comment(TravelPost post) async {
    // Place post comments live on the place detail page (card navigates).
    if (post.isPlaceReview) return;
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
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.travelPosts),
        actions: [
          const NotificationsButton(),
          IconButton(
            tooltip: 'Live',
            icon: const Icon(Icons.podcasts_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LiveMapPage()),
            ),
          ),
          const _FriendsButton(),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPosts,
              child: _posts.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(32),
                      children: [
                        const SizedBox(height: 48),
                        const Icon(Icons.dynamic_feed_outlined, size: 48),
                        const SizedBox(height: 16),
                        Text(
                          context.l10n.emptySocialFeed,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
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
                          onReact: post.isPlaceReview
                              ? null
                              : (reaction) => _like(post, reaction),
                          onComment: () => _comment(post),
                        );
                      },
                    ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final created = await Navigator.of(context).push<TravelPost>(
            MaterialPageRoute(
              builder: (_) => ComposePostPage(data: widget.data),
            ),
          );
          if (created != null && mounted) _refresh();
        },
        icon: const Icon(Icons.edit_outlined),
        label: Text(context.l10n.post),
      ),
    );
  }
}

/// Friends entry point with a pending-request badge (best-effort:
/// hidden when logged out or when the count cannot be loaded).
class _FriendsButton extends StatefulWidget {
  const _FriendsButton();

  @override
  State<_FriendsButton> createState() => _FriendsButtonState();
}

class _FriendsButtonState extends State<_FriendsButton> {
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    AppSettings.instance.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AppSettings.instance.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    if (!ApiClient.instance.isLoggedIn) {
      if (mounted && _pending != 0) setState(() => _pending = 0);
      return;
    }
    final count = await ApiClient.instance.friendRequestCount();
    if (mounted) setState(() => _pending = count);
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: context.l10n.friends,
      icon: Badge(
        isLabelVisible: _pending > 0,
        label: Text(_pending > 99 ? '99+' : '$_pending'),
        child: const Icon(Icons.group_outlined),
      ),
      onPressed: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const FriendsPage()),
        );
        _load();
      },
    );
  }
}
