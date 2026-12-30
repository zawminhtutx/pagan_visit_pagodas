import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/social/comments_sheet.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/offline_notice.dart';
import 'package:bagan_pilgrimage/widgets/travel_post_card.dart';

/// Saved Trips (သိမ်းထားသော ခရီးစဉ်များ): bookmarked trip posts in
/// one dedicated screen — friends' shared posts and my own posts
/// alike. A bookmark references the original post, never a copy, so
/// tapping a card opens that trip and unsaving only removes the
/// bookmark. The server re-checks visibility on every load.
class SavedTripsPage extends StatefulWidget {
  const SavedTripsPage({super.key});

  @override
  State<SavedTripsPage> createState() => _SavedTripsPageState();
}

class _SavedTripsPageState extends State<SavedTripsPage> {
  List<TravelPost> _posts = const [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!ApiClient.instance.isLoggedIn) {
      if (!mounted) return;
      setState(() {
        _posts = const [];
        _loading = false;
        _error = '';
      });
      return;
    }
    try {
      final posts = await ApiClient.instance.savedTrips();
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _loading = false;
        _error = '';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        // Dead/legacy token: ApiClient already cleared the
        // session, so the login prompt below shows instead of
        // the raw server "Unauthorized".
        _error = error is ApiException && error.isUnauthorized
            ? 'သိမ်းထားသော ခရီးစဉ်များ ကြည့်ရန် login ပြန်ဝင်ပါ။'
            : error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _replace(TravelPost next) {
    setState(() {
      _posts = [
        for (final post in _posts)
          if (post.engagementId.isNotEmpty &&
              post.engagementId == next.engagementId)
            next.copyWith(savedByMe: true)
          else
            post,
      ];
    });
  }

  Future<void> _like(TravelPost post, [String? reaction]) async {
    if (!AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.likeSignInPrompt)),
      );
      return;
    }
    if (!await ensureOnline(context)) return;
    final next = await SocialService.instance.react(
      post,
      reaction: reaction,
    );
    if (!mounted) return;
    _replace(next);
  }

  Future<void> _comment(TravelPost post) async {
    await showCommentsSheet(context, post);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = ApiClient.instance.isLoggedIn;
    return Scaffold(
      appBar: AppBar(title: const Text('သိမ်းထားသော ခရီးစဉ်များ')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: !loggedIn
                  ? _empty(
                      context,
                      icon: Icons.bookmark_border,
                      message:
                          'သိမ်းထားသော ခရီးစဉ်များ ကြည့်ရန် login ဝင်ပါ။',
                    )
                  : _error.isNotEmpty && _posts.isEmpty
                  ? _empty(
                      context,
                      icon: Icons.cloud_off_outlined,
                      message: _error,
                    )
                  : _posts.isEmpty
                  ? _empty(
                      context,
                      icon: Icons.bookmark_border,
                      message:
                          'သိမ်းထားတာ မရှိသေးပါ။ သူငယ်ချင်းမျှဝေတဲ့ '
                          'ခရီးစဉ် post သို့မဟုတ် ကိုယ့် post မှာ '
                          '"သိမ်းမည်" ကို နှိပ်ပြီး ဒီမှာ သိမ်းထားနိုင်သည်။',
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 32),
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
                          onLike: () => _like(post),
                          onReact: (reaction) => _like(post, reaction),
                          onComment: () => _comment(post),
                          // Unsaving from here removes the card at
                          // once; the original post is untouched.
                          onSavedChanged: (saved) {
                            if (saved || !mounted) return;
                            setState(() {
                              _posts = [
                                for (final item in _posts)
                                  if (item.engagementId !=
                                      post.engagementId)
                                    item,
                              ];
                            });
                          },
                        );
                      },
                    ),
            ),
    );
  }

  Widget _empty(
    BuildContext context, {
    required IconData icon,
    required String message,
  }) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.all(32),
    children: [
      const SizedBox(height: 48),
      Icon(icon, size: 48),
      const SizedBox(height: 16),
      Text(message, textAlign: TextAlign.center),
    ],
  );
}
