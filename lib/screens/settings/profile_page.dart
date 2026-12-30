import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/account_change_page.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/settings/feedback_page.dart';
import 'package:bagan_pilgrimage/screens/social/comments_sheet.dart';
import 'package:bagan_pilgrimage/screens/social/compose_post_page.dart';
import 'package:bagan_pilgrimage/screens/social/compose_story_page.dart';
import 'package:bagan_pilgrimage/screens/social/friends_page.dart';
import 'package:bagan_pilgrimage/screens/social/story_viewer_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_log_detail_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/account_switcher.dart';
import 'package:bagan_pilgrimage/widgets/offline_notice.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';
import 'package:bagan_pilgrimage/widgets/story_publish_banner.dart';
import 'package:bagan_pilgrimage/widgets/story_strip.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/travel_post_card.dart';
import 'package:bagan_pilgrimage/widgets/travel_stats_card.dart';
import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/widgets/clip_replay_opener.dart';

const _chipGrey = Color(0xFFE4E6EB);
const _muted = Color(0xFF65676B);

/// Label for the profile timeline post filter. A null filter means
/// every post, which is distinct from the public visibility below.
String profilePostFilterLabel(PostVisibility? filter) => switch (filter) {
  null => 'ပို့စ်အားလုံး',
  PostVisibility.public => 'အများပြည်သူ',
  PostVisibility.friends => 'သူငယ်ချင်း',
  PostVisibility.private => 'ကိုယ်ပိုင်',
};

String profilePostFilterHint(PostVisibility? filter) => switch (filter) {
  null => 'မျှဝေထားသော ပို့စ်အားလုံး ပြမည်',
  PostVisibility.public => 'အများမြင်ရသော ပို့စ်များသာ ပြမည်',
  PostVisibility.friends => 'သူငယ်ချင်းများအတွက် ပို့စ်များသာ ပြမည်',
  PostVisibility.private => 'ကိုယ်တိုင်သာ မြင်ရသော ပို့စ်များသာ ပြမည်',
};

IconData profilePostFilterIcon(PostVisibility? filter) =>
    filter?.icon ?? Icons.dynamic_feed_outlined;

bool profilePostMatchesFilter(
  PostVisibility visibility,
  PostVisibility? filter,
) => filter == null || visibility == filter;

/// Wraps the sheet result so choosing "all posts" (a null filter)
/// is not confused with dismissing the sheet without choosing.
class _PostSettingsResult {
  const _PostSettingsResult(this.filter);

  final PostVisibility? filter;
}

/// Profile timeline tabs, shown as two rows under the header:
/// row 1 Friends / About / Clips / Photos / Personal, row 2
/// Records / Trips. One selection drives the content below.
enum _ProfileTab { friends, about, clips, photos, personal, records, trips }

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.data});

  final BaganData? data;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _settings = AppSettings.instance;
  UserProfileData _profile = const UserProfileData.empty();
  List<TravelPost> _posts = const [];

  /// Gallery items resolved local-first (owner's moment files
  /// replace dead server URLs; local trip moments the timeline
  /// payload did not embed are included). Null until resolved.
  List<_GalleryItem>? _resolvedPhotos;
  List<Friendship> _friends = const [];
  List<StoryItem> _stories = const [];
  List<TripLog> _events = const [];
  List<TravelPost> _clips = const [];
  PostVisibility? _postFilter;
  _ProfileTab _tab = _ProfileTab.records;
  BaganData _data = BaganData(places: const [], routes: const []);
  bool _loading = true;
  bool _busy = false;
  String? _shownPublishMessage;
  String _loadedAccountKey = '';

  @override
  void initState() {
    super.initState();
    _data = widget.data ?? _data;
    _loadedAccountKey = _settings.accountKey;
    StoryPublishQueue.instance.addListener(_onPublish);
    _settings.addListener(_onAccountChanged);
    _load();
  }

  @override
  void dispose() {
    StoryPublishQueue.instance.removeListener(_onPublish);
    _settings.removeListener(_onAccountChanged);
    super.dispose();
  }

  /// Switching Gmail account while this page is alive must not keep
  /// showing the previous account's profile/cover photo and posts:
  /// clear everything and refetch for the new account.
  void _onAccountChanged() {
    if (!mounted || _settings.accountKey == _loadedAccountKey) return;
    _loadedAccountKey = _settings.accountKey;
    setState(() {
      _profile = const UserProfileData.empty();
      _posts = const [];
      _resolvedPhotos = null;
      _friends = const [];
      _stories = const [];
      _events = const [];
      _clips = const [];
      _loading = true;
    });
    _load();
  }

  void _onPublish() {
    if (!mounted) return;
    final queue = StoryPublishQueue.instance;
    final message = queue.lastMessage;
    if (message == null || message == _shownPublishMessage) return;
    _shownPublishMessage = message;
    if (!queue.isBusy && !queue.lastFailed) _load();
  }

  Future<void> _load() async {
    final accountKey = _settings.accountKey;
    final profile = await SocialService.instance.loadProfile();
    final catalog = widget.data ?? await BaganRepository.loadLocal();
    final posts = await SocialService.instance.myTimeline();
    final app = await JourneyStore.loadApp();
    final events = [
      for (final journey in app.cities.values)
        for (final log in journey.tripLogs)
          if (!log.isOpen) log,
    ]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    var friends = const <Friendship>[];
    var stories = const <StoryItem>[];
    final clips = await SocialService.instance.myClips();
    if (_settings.isLoggedIn) {
      try {
        friends = await ApiClient.instance.friends();
      } catch (_) {}
      try {
        stories = [
          for (final item in await ApiClient.instance.stories())
            if (item.mine) item,
        ];
      } catch (_) {}
    }
    // Account switched mid-load: discard the previous account's data;
    // _onAccountChanged already started the new account's load.
    if (!mounted || _settings.accountKey != accountKey) return;
    setState(() {
      _profile = profile.displayName.isNotEmpty
          ? profile
          : profile.copyWith(displayName: _settings.authName);
      _data = catalog;
      _posts = posts;
      _friends = friends;
      _stories = stories;
      _events = events;
      _clips = clips;
      _loading = false;
    });
    unawaited(_resolvePhotos(posts, stories));
  }

  Future<void> _resolvePhotos(
    List<TravelPost> posts,
    List<StoryItem> stories,
  ) async {
    try {
      final index = await LocalMediaIndex.load();
      final seen = <String>{};
      final items = <_GalleryItem>[
        for (final story in stories)
          if (story.mediaUrl.isNotEmpty)
            _GalleryItem(
              url: story.mediaUrl,
              isVideo: story.isVideo,
              story: story,
            ),
      ];
      for (final post in posts) {
        for (final item in index.resolvePost(post)) {
          if (item.url.isEmpty) continue;
          final key = item.clientId.isNotEmpty
              ? 'c:${item.clientId}'
              : (item.id.isNotEmpty ? 'i:${item.id}' : 'u:${item.url}');
          if (!seen.add(key)) continue;
          items.add(_GalleryItem(url: item.url, isVideo: item.isVideo));
        }
      }
      if (mounted) setState(() => _resolvedPhotos = items);
    } catch (_) {}
  }

  Future<void> _saveProfile(UserProfileData next) async {
    setState(() {
      _profile = next;
      _busy = true;
    });
    try {
      final saved = await SocialService.instance.saveProfile(next);
      if (mounted) setState(() => _profile = saved);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<ImageSource?> _photoSource({required String title}) {
    return showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('ကင်မရာ'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('ဓာတ်ပုံခွေ'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAvatar() async {
    try {
      final source = await _photoSource(title: 'Profile photo');
      if (source == null) return;
      final path = await ProfilePhoto.pickAndStore(source: source);
      await ProfilePhoto.provider(path)?.evict();
      await _saveProfile(_profile.copyWith(avatarUrl: path));
      // Refresh from the server so the uploaded photo (and the saved
      // account avatar) is what every screen shows.
      await _load();
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().replaceFirst('Exception: ', '');
      if (message == 'ပုံ မရွေးပါ။') return; // picker cancelled
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// Tapping the avatar: view story (when there is one) or change
  /// the profile photo. Previously the avatar tap did nothing
  /// without stories and only the small camera badge edited the
  /// photo, so profile photo editing looked missing next to the
  /// big tappable cover.
  Future<void> _avatarTap() async {
    if (_stories.isEmpty) {
      await _pickAvatar();
      return;
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: const Text('Story ကြည့်မည်'),
              onTap: () => Navigator.pop(context, 'story'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Edit profile photo'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'story') {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => StoryViewerPage(stories: _stories)),
      );
    } else if (action == 'edit') {
      await _pickAvatar();
    }
  }

  Future<void> _pickCover() async {
    try {
      final source = await _photoSource(title: 'Cover photo');
      if (source == null) return;
      final path = await ProfilePhoto.pickCoverAndStore(source: source);
      await ProfilePhoto.provider(path)?.evict();
      await _saveProfile(_profile.copyWith(coverUrl: path));
      await _load();
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().replaceFirst('Exception: ', '');
      if (message == 'ပုံ မရွေးပါ။') return; // picker cancelled
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _editBio() async {
    final controller = TextEditingController(text: _profile.bio);
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ကိုယ်ရေး'),
        content: TextField(
          controller: controller,
          maxLines: 5,
          maxLength: 500,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'မိမိအကြောင်း ရေးပါ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('မလုပ်တော့'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(context.l10n.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved != null) await _saveProfile(_profile.copyWith(bio: saved));
  }

  Future<void> _editProfile() async {
    final saved = await Navigator.of(context).push<UserProfileData>(
      MaterialPageRoute(builder: (_) => _EditProfilePage(profile: _profile)),
    );
    if (saved != null && mounted) setState(() => _profile = saved);
  }

  Future<void> _addStory() async {
    if (!_settings.isLoggedIn) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SignupPage()),
      );
      return;
    }
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ComposeStoryPage()),
    );
    if (created == true && mounted) _load();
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
    if (post.fromServer && !await ensureOnline(context)) return;
    final next = await SocialService.instance.react(post, reaction: reaction);
    if (mounted) _replace(next);
  }

  Future<void> _comment(TravelPost post) async {
    if (!await ensureOnline(context)) return;
    if (!post.fromServer) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Server ပို့စ်မှသာ မှတ်ချက် ရေးနိုင်သည်။')),
      );
      return;
    }
    await showCommentsSheet(context, post);
    _load();
  }

  Future<void> _editPost(TravelPost post) async {
    final saved = await Navigator.of(context).push<TravelPost>(
      MaterialPageRoute(
        builder: (_) => ComposePostPage(data: _data, existing: post),
      ),
    );
    if (saved != null && mounted) _load();
  }

  Future<void> _deletePost(TravelPost post) async {
    final ok = await confirmAction(
      context,
      title: 'ဤပို့စ် ဖျက်မည်လား',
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

  List<TravelPost> get _visiblePosts => [
    for (final post in _posts)
      if (profilePostMatchesFilter(post.visibility, _postFilter)) post,
  ];

  int _postFilterCount(PostVisibility? filter) => _posts
      .where((post) => profilePostMatchesFilter(post.visibility, filter))
      .length;

  /// Facebook-style post settings: the timeline only shows the
  /// current filter; changing it happens inside this sheet instead
  /// of a row of inline chips.
  Future<void> _openPostSettings() async {
    final result = await showModalBottomSheet<_PostSettingsResult>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        Widget option(PostVisibility? filter) {
          final isSelected = _postFilter == filter;
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: isSelected
                  ? Brand.terracotta.withValues(alpha: 0.14)
                  : _chipGrey,
              foregroundColor: isSelected ? Brand.terracotta : _muted,
              child: Icon(profilePostFilterIcon(filter), size: 20),
            ),
            title: Text(
              profilePostFilterLabel(filter),
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Brand.terracotta : null,
              ),
            ),
            subtitle: Text(
              '${profilePostFilterHint(filter)} · ${_postFilterCount(filter)} ပို့စ်',
            ),
            trailing: isSelected
                ? const Icon(Icons.check_circle, color: Brand.terracotta)
                : const Icon(Icons.circle_outlined, color: _muted),
            onTap: () =>
                Navigator.of(sheetContext).pop(_PostSettingsResult(filter)),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                  child: Text(
                    context.l10n.postSettingsTitle,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    context.l10n.postSettingsSubtitle,
                    style: TextStyle(color: _muted),
                  ),
                ),
                option(null),
                for (final item in PostVisibility.values) option(item),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || result == null || result.filter == _postFilter) return;
    setState(() => _postFilter = result.filter);
  }

  List<_GalleryItem> get _photos {
    final resolved = _resolvedPhotos;
    if (resolved != null) return resolved;
    final items = <_GalleryItem>[
      for (final story in _stories)
        if (story.mediaUrl.isNotEmpty)
          _GalleryItem(
            url: story.mediaUrl,
            isVideo: story.isVideo,
            story: story,
          ),
      for (final post in _posts)
        for (final item in post.media)
          if (item.url.isNotEmpty)
            _GalleryItem(url: item.url, isVideo: item.isVideo),
    ];
    return items;
  }

  List<_GalleryItem> get _stillPhotos => [
    for (final item in _photos)
      if (!item.isVideo) item,
  ];

  List<_GalleryItem> get _reels => [
    for (final item in _photos)
      if (item.isVideo) item,
  ];

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, inner) => [
          SliverAppBar(
            pinned: true,
            title: Text(_profile.shortName),
            actions: [
              IconButton(
                tooltip: 'ပိုမို',
                onPressed: _more,
                icon: const Icon(Icons.more_horiz),
              ),
            ],
          ),
          SliverToBoxAdapter(child: _header()),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: TravelStatsCard(),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _PinnedProfileTabs(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _tabRow([
                    (_ProfileTab.friends, 'သူငယ်ချင်း ${_friends.length}'),
                    (_ProfileTab.about, 'အကြောင်း'),
                    (
                      _ProfileTab.clips,
                      'Clips ${_clips.length + _reels.length}',
                    ),
                    (_ProfileTab.photos, 'ပုံများ ${_stillPhotos.length}'),
                    (_ProfileTab.personal, 'ကိုယ်ရေး'),
                  ]),
                  _tabRow([
                    (_ProfileTab.records, 'မှတ်တမ်း'),
                    (_ProfileTab.trips, 'ခရီးထွက် ${_events.length}'),
                  ]),
                ],
              ),
            ),
          ),
        ],
        body: KeyedSubtree(
          key: ValueKey(_tab),
          child: switch (_tab) {
            _ProfileTab.friends => _friendsTab(),
            _ProfileTab.about => _aboutTab(),
            _ProfileTab.clips => _reelsTab(),
            _ProfileTab.photos => _photosTab(),
            _ProfileTab.personal => _bioTab(),
            _ProfileTab.records => _postsTab(),
            _ProfileTab.trips => _eventsTab(),
          },
        ),
      ),
    );
  }

  Widget _tabRow(List<(_ProfileTab, String)> tabs) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
      child: Row(
        children: [
          for (final (tab, label) in tabs) ...[
            _tabChip(tab, label),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _tabChip(_ProfileTab tab, String label) {
    final selected = _tab == tab;
    return Material(
      color: selected ? Brand.terracotta : _chipGrey,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _tab = tab),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : _muted,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final cover = ProfilePhoto.provider(_profile.coverUrl);
    final avatar = ProfilePhoto.provider(_profile.avatarUrl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          // Avatar (top 112 + 152 diameter) ends at 264; keep the
          // header box taller than that so the name below clears
          // the circle instead of sitting against it.
          height: 270,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 180,
                child: GestureDetector(
                  onTap: _pickCover,
                  child: ColoredBox(
                    color: const Color(0xFF3A3B3C),
                    child: cover == null
                        ? const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF4B4F56), Color(0xFF242526)],
                              ),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.photo_camera_outlined,
                                    color: Colors.white,
                                    size: 32,
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'Cover photo ထည့်မည်',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Image(
                            image: cover,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                  ),
                ),
              ),
              Positioned(
                right: 12,
                top: 138,
                child: _camButton(onTap: _pickCover),
              ),
              Positioned(
                left: 16,
                top: 112,
                child: Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: _stories.isEmpty
                            ? null
                            : Border.all(color: Brand.terracotta, width: 3),
                      ),
                      child: GestureDetector(
                        onTap: _busy ? null : _avatarTap,
                        child: CircleAvatar(
                          radius: 72,
                          backgroundColor: const Color(0xFFCCD0D5),
                          backgroundImage: avatar,
                          child: avatar == null
                              ? Text(
                                  _profile.shortName.characters.first,
                                  style: const TextStyle(
                                    fontSize: 40,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: _camButton(onTap: _pickAvatar),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _profile.shortName,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              if (_profile.handle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    _profile.handle,
                    style: const TextStyle(color: _muted, fontSize: 15),
                  ),
                ),
              if (_friends.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: InkWell(
                    onTap: () => setState(() => _tab = _ProfileTab.friends),
                    child: Text(
                      'သူငယ်ချင်း ${_friends.length} ဦး',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: InkWell(
                  onTap: _editBio,
                  child: _profile.bio.isEmpty
                      ? const Text(
                          'ကိုယ်ရေး ထည့်မည်',
                          style: TextStyle(
                            color: Brand.terracotta,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : Text(
                          _profile.bio,
                          style: const TextStyle(fontSize: 15),
                        ),
                ),
              ),
              if (_profile.introItems.isNotEmpty) _compactIntro(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _addStory,
                      style: FilledButton.styleFrom(
                        backgroundColor: Brand.terracotta,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Story ထည့်မည်'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: _editProfile,
                      style: FilledButton.styleFrom(
                        backgroundColor: _chipGrey,
                        foregroundColor: Colors.black,
                      ),
                      child: const Text('ပရိုဖိုင် ပြင်မည်'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }

  Widget _camButton({required VoidCallback onTap}) {
    return Material(
      color: _chipGrey,
      shape: const CircleBorder(),
      elevation: 1,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _busy ? null : onTap,
        child: const Padding(
          padding: EdgeInsets.all(8),
          child: Icon(Icons.camera_alt, size: 18),
        ),
      ),
    );
  }

  Widget _postsTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const StoryPublishBanner(),
        StoryStrip(stories: _stories, onChanged: _load),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ပို့စ်များ',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${profilePostFilterLabel(_postFilter)} · ${_visiblePosts.length} ပို့စ်',
                      style: const TextStyle(color: _muted),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: _openPostSettings,
                icon: const Icon(Icons.tune, size: 18),
                label: Text(context.l10n.postSettingsTitle),
              ),
            ],
          ),
        ),
        if (_friends.isNotEmpty) _friendsPreview(),
        if (_visiblePosts.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Column(
                children: [
                  Text(
                    _posts.isEmpty
                        ? 'ခရီးစဉ် ပြီးဆုံးရင် ပို့စ် ဒီမှာ ပေါ်လာမယ်။'
                        : 'ရွေးထားသော အမျိုးအစားတွင် ပို့စ် မရှိသေးပါ။',
                    textAlign: TextAlign.center,
                  ),
                  if (_posts.isNotEmpty && _postFilter != null) ...[
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: _openPostSettings,
                      icon: const Icon(Icons.tune, size: 18),
                      label: Text(context.l10n.postSettingsTitle),
                    ),
                  ],
                ],
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              children: [
                for (final post in _visiblePosts)
                  TravelPostCard(
                    key: ValueKey(post.engagementId),
                    post: post,
                    compact: true,
                    onEdit: () => _editPost(post),
                    onDelete: () => _deletePost(post),
                    onLike: () => _like(post),
                    onReact: (reaction) => _like(post, reaction),
                    onComment: () => _comment(post),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _friendsPreview() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0.4,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'သူငယ်ချင်းများ',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _openFriendsGrid,
                    child: const Text('အားလုံး'),
                  ),
                ],
              ),
              Text(
                '${_friends.length} ဦး',
                style: const TextStyle(color: _muted),
              ),
              const SizedBox(height: 10),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.78,
                children: [
                  for (final item in _friends.take(6)) _friendTile(item.peer),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openFriendsGrid() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(context.l10n.friends)),
          body: _friendsTab(),
        ),
      ),
    );
    if (mounted) _load();
  }

  Widget _friendsTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'သူငယ်ချင်း ${_friends.length} ဦး',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          trailing: TextButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const FriendsPage()),
              );
              if (mounted) _load();
            },
            child: const Text('ရှာမည် / ထည့်မည်'),
          ),
        ),
        if (_friends.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Center(child: Text('သူငယ်ချင်း မရှိသေးပါ။')),
          )
        else
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.72,
            children: [
              for (final item in _friends) _friendTile(item.peer),
            ],
          ),
      ],
    );
  }

  Widget _friendTile(SocialUser user) {
    final avatar = ProfilePhoto.provider(user.avatarUrl);
    return Column(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: ColoredBox(
              color: const Color(0xFFCCD0D5),
              child: avatar == null
                  ? Center(
                      child: Text(
                        user.initial,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    )
                  : Image(
                      image: avatar,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                    ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          user.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
        ),
      ],
    );
  }

  Widget _aboutTab() {
    final tiles = _introTiles();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'အကြောင်း',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.info_outline),
          title: Text(
            _profile.bio.isEmpty ? 'ကိုယ်ရေး မထည့်ရသေးပါ' : _profile.bio,
          ),
          subtitle: const Text('ကိုယ်ရေး'),
          trailing: IconButton(
            onPressed: _editBio,
            icon: const Icon(Icons.edit_outlined),
          ),
        ),
        if (tiles.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('အလုပ်၊ မြို့ စသည် မထည့်ရသေးပါ။'),
          )
        else
          ...tiles,
        const SizedBox(height: 12),
        FilledButton.tonal(
          onPressed: _editProfile,
          child: const Text('အချက်အလက် ပြင်မည်'),
        ),
        if (!_settings.isLoggedIn) ...[
          const SizedBox(height: 16),
          const Text('Server သို့ ပို့စ်တင်ရန် အကောင့်ဝင်ပါ။'),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SignupPage()),
            ),
            child: const Text('အကောင့်ဝင်မည်'),
          ),
        ],
      ],
    );
  }

  Widget _photosTab() {
    final photos = _stillPhotos;
    if (photos.isEmpty) {
      return const Center(child: Text('ဓာတ်ပုံ မရှိသေးပါ။'));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(4),
      itemCount: photos.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
      ),
      itemBuilder: (context, index) {
        final item = photos[index];
        final image = ProfilePhoto.provider(item.url);
        return InkWell(
          onTap: () => _openPhoto(item),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: const Color(0xFFCCD0D5),
                child: image == null || item.isVideo
                    ? Icon(
                        item.isVideo ? Icons.videocam : Icons.image,
                        color: Colors.white70,
                      )
                    : Image(image: image, fit: BoxFit.cover),
              ),
              if (item.isVideo)
                const Center(
                  child: Icon(Icons.play_circle, color: Colors.white, size: 36),
                ),
              if (item.story != null)
                const Positioned(
                  left: 6,
                  bottom: 6,
                  child: Text(
                    'Story',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _reelsTab() {
    final reels = _reels;
    if (_clips.isEmpty && reels.isEmpty) {
      return const Center(child: Text('Clips မရှိသေးပါ။'));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(4),
      itemCount: _clips.length + reels.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: 9 / 16,
      ),
      itemBuilder: (context, index) {
        if (index < _clips.length) {
          final clip = _clips[index];
          return InkWell(
            onTap: () => openClipReplay(context, clip),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ColoredBox(
                color: Brand.terracotta,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const Center(
                      child: Icon(
                        Icons.route_rounded,
                        color: Brand.gold,
                        size: 44,
                      ),
                    ),
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 8,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            clip.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Row(
                            children: [
                              Icon(
                                clip.effectiveVisibility.icon,
                                color: Brand.gold,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                'Replay',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: IconButton(
                        tooltip: 'Delete',
                        onPressed: () => _deleteClip(clip),
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        final item = reels[index - _clips.length];
        return InkWell(
          onTap: () => _openPhoto(item),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: ColoredBox(
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MediaFill(
                    url: item.url,
                    isVideo: true,
                    // Without this the video's own tap detector
                    // (play/pause) swallows the grid tap and the
                    // reel never opens.
                    onTap: () => _openPhoto(item),
                  ),
                  const Center(
                    child: Icon(Icons.play_circle, color: Colors.white, size: 44),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _deleteClip(TravelPost clip) async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.clipDeleteConfirmTitle,
      message: l10n.clipDeleteConfirmMessage,
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await SocialService.instance.deleteClip(clip);
      if (!mounted) return;
      setState(() {
        _clips = [for (final item in _clips) if (item.id != clip.id) item];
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

  Widget _eventsTab() {
    if (_events.isEmpty) {
      return const Center(child: Text('ခရီးစဉ် / ပွဲ မရှိသေးပါ။'));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      itemCount: _events.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final log = _events[index];
        final ended = log.endedAt ?? log.startedAt;
        return Card(
          elevation: 0.4,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Brand.terracotta,
              child: Icon(log.mode.icon, color: Colors.white),
            ),
            title: Text(
              log.routeName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${ended.year}-${ended.month.toString().padLeft(2, '0')}-${ended.day.toString().padLeft(2, '0')}  ·  ${TripLog.formatKm(log.distanceMeters)}  ·  ${TripLog.formatClock(log.movingDurationAt(ended))}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => TripLogDetailPage(
                  log: log,
                  route: TravelRoute(
                    id: log.routeId,
                    name: log.routeName,
                    description: '',
                    placeIds: const [],
                  ),
                  data: _data,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _bioTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'ကိုယ်ရေး',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        if (_profile.bio.isEmpty)
          const Text('မိမိအကြောင်း မရေးရသေးပါ။')
        else
          Text(_profile.bio, style: const TextStyle(fontSize: 16, height: 1.4)),
        const SizedBox(height: 16),
        FilledButton.tonalIcon(
          onPressed: _editBio,
          icon: const Icon(Icons.edit_outlined),
          label: Text(_profile.bio.isEmpty ? 'ကိုယ်ရေး ထည့်မည်' : 'ကိုယ်ရေး ပြင်မည်'),
        ),
      ],
    );
  }

  Future<void> _openPhoto(_GalleryItem item) async {
    if (item.story != null) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StoryViewerPage(stories: _stories),
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black),
          body: Center(
            child: MediaFill(url: item.url, isVideo: item.isVideo, autoplay: true),
          ),
        ),
      ),
    );
  }

  /// Facebook-style intro under the bio: one compact row per item,
  /// small muted icon + short text. Tapping opens Edit Profile.
  Widget _compactIntro() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: InkWell(
        onTap: _editProfile,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, item) in _profile.introItems.indexed) ...[
              if (index > 0) const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_introIcon(item.kind), size: 16, color: _muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.text,
                      style: const TextStyle(fontSize: 13.5, height: 1.3),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData _introIcon(String kind) => switch (kind) {
    'occupation' => Icons.work_outline,
    'city' => Icons.home_outlined,
    'from' => Icons.location_on_outlined,
    _ => Icons.person_outline,
  };

  List<Widget> _introTiles() {
    return [
      for (final item in _profile.introItems)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(_introIcon(item.kind)),
          title: Text(item.text),
          subtitle: item.kind == 'occupation'
              ? const Text('အလုပ်အကိုင်')
              : null,
        ),
    ];
  }


  Future<void> _openAccounts({bool fromLogout = false}) async {
    await _settings.rememberAccount(avatarUrl: _profile.avatarUrl);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountChangePage(fromLogout: fromLogout),
      ),
    );
  }

  Future<void> _more() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.group_outlined),
              title: const Text('သူငယ်ချင်းများ'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FriendsPage()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.rate_review_outlined),
              title: Text(context.l10n.feedbackTitle),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FeedbackPage()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(context.l10n.editProfileTitle),
              onTap: () {
                Navigator.pop(context);
                _editProfile();
              },
            ),
            if (_settings.isLoggedIn) ...[
              ListTile(
                leading: const Icon(Icons.sync_alt),
                title: const Text('အကောင့်ပြောင်းမည်'),
                onTap: () {
                  Navigator.pop(context);
                  _openAccounts();
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('ထွက်မည်'),
                onTap: () {
                  Navigator.pop(context);
                  _openAccounts(fromLogout: true);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GalleryItem {
  const _GalleryItem({
    required this.url,
    this.isVideo = false,
    this.story,
  });

  final String url;
  final bool isVideo;
  final StoryItem? story;
}

class _PinnedProfileTabs extends SliverPersistentHeaderDelegate {
  _PinnedProfileTabs({required this.child});
  final Widget child;

  // Two tab rows (about 44 each) plus breathing room.
  static const _height = 96.0;

  @override
  double get minExtent => _height;
  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      elevation: overlapsContent ? 1 : 0,
      child: SizedBox(height: _height, child: child),
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedProfileTabs oldDelegate) =>
      child != oldDelegate.child;
}

class _EditProfilePage extends StatefulWidget {
  const _EditProfilePage({required this.profile});
  final UserProfileData profile;

  @override
  State<_EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<_EditProfilePage> {
  final _settings = AppSettings.instance;
  late final _displayName = TextEditingController(
    text: widget.profile.displayName,
  );
  late final _username = TextEditingController(text: widget.profile.username);
  late final _bio = TextEditingController(text: widget.profile.bio);
  // Select-box fields (နိုင်ငံ / တိုင်း-ပြည်နယ် / မြို့ / အလုပ်အကိုင်):
  // country + city come from the server catalogs (249 countries) so
  // the saved profile tells the server where the user is from.
  late String _occupation = widget.profile.occupation;
  late String _city = widget.profile.city;
  late String _cityId = widget.profile.cityId;
  late String _region = widget.profile.region;
  late String _country = widget.profile.country;
  late String _countryId = widget.profile.countryId;
  List<TravelCountry> _countries = const [TravelCountry.myanmar];
  List<TripCity> _cities = const [];
  bool _loadingPlaces = true;
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  late String _gender = widget.profile.gender;
  late String _avatarUrl = widget.profile.avatarUrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadPlaces();
  }

  Future<void> _loadPlaces() async {
    try {
      final countries = await ApiClient.instance.countries();
      if (!mounted) return;
      setState(() {
        if (countries.isNotEmpty) _countries = countries;
        // Match a legacy free-text country to its catalog entry.
        if (_countryId.isEmpty && _country.isNotEmpty) {
          for (final c in _countries) {
            if (c.mmName == _country || c.engName == _country) {
              _countryId = c.id;
              break;
            }
          }
        }
      });
      // Privacy: never auto-fill a country the user did not pick.
      // Empty stays empty and nothing extra is saved to the server.
      if (_countryId.isEmpty) {
        setState(() => _loadingPlaces = false);
      } else {
        await _loadCities(_countryId);
      }
    } catch (_) {
      // Offline / old backend: Myanmar fallback lists still work.
      if (!mounted) return;
      setState(() => _loadingPlaces = false);
    }
  }

  Future<void> _loadCities(String countryId) async {
    try {
      final cities = await ApiClient.instance.citiesByCountry(countryId);
      if (!mounted || countryId != _countryId) return;
      setState(() {
        _cities = cities;
        _loadingPlaces = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cities = countryId == TravelCountry.defaultCountryId
            ? myanmarTripCities
            : const [];
        _loadingPlaces = false;
      });
    }
  }

  void _pickCountry(String? countryId) {
    if (countryId == null || countryId == _countryId) return;
    final picked = _countries.where((c) => c.id == countryId).firstOrNull;
    setState(() {
      _countryId = countryId;
      _country = picked?.displayName ?? '';
      _region = '';
      _city = '';
      _cityId = '';
      _cities = const [];
      _loadingPlaces = countryId.isNotEmpty;
    });
    if (countryId.isNotEmpty) _loadCities(countryId);
  }

  /// City options: server catalog cities of the country, narrowed to
  /// the picked Myanmar region when known, plus region list cities.
  List<String> get _cityOptions {
    final regionCities = profileCitiesForRegion(_countryId, _region);
    final names = <String>{
      if (regionCities.isNotEmpty)
        ...regionCities
      else
        for (final c in _cities)
          c.mmName.isNotEmpty ? c.mmName : c.engName,
    }..remove('');
    return names.toList();
  }

  void _pickCity(String? name) {
    if (name == null) return;
    var id = '';
    for (final c in _cities) {
      if (c.mmName == name || c.engName == name) {
        id = c.id;
        break;
      }
    }
    setState(() {
      _city = name;
      _cityId = id;
    });
  }

  Widget _selectBox({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    final values = profileSelectValues(options, value);
    return DropdownButtonFormField<String>(
      key: ValueKey('$label|$value|${values.length}'),
      initialValue: values.contains(value) ? value : '',
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final v in values)
          DropdownMenuItem(
            value: v,
            child: Text(v.isEmpty ? 'မရွေးရသေး' : v),
          ),
      ],
      onChanged: onChanged,
    );
  }

  @override
  void dispose() {
    _displayName.dispose();
    _username.dispose();
    _bio.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final source = await showModalBottomSheet<ImageSource>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'Profile photo',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('ကင်မရာ'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('ဓာတ်ပုံခွေ'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      );
      if (source == null) return;
      final path = await ProfilePhoto.pickAndStore(source: source);
      await ProfilePhoto.provider(path)?.evict();
      if (mounted) setState(() => _avatarUrl = path);
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().replaceFirst('Exception: ', '');
      if (message == 'ပုံ မရွေးပါ။') return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  UserProfileData _draft() => widget.profile.copyWith(
    displayName: _displayName.text,
    username: _username.text,
    bio: _bio.text,
    city: _city,
    cityId: _cityId,
    region: _region,
    country: _country,
    countryId: _countryId,
    occupation: _occupation,
    gender: _gender,
    avatarUrl: _avatarUrl,
  );

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await SocialService.instance.saveProfile(_draft());
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePassword() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ApiClient.instance.changePassword(
        currentPassword: _currentPassword.text,
        newPassword: _newPassword.text,
      );
      _currentPassword.clear();
      _newPassword.clear();
      messenger.showSnackBar(
        const SnackBar(content: Text('စကားဝှက် ပြောင်းပြီးပါပြီ။')),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.editProfileTitle),
        actions: [
          TextButton(
            onPressed: _busy ? null : _save,
            child: Text(context.l10n.save),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_busy) const LinearProgressIndicator(),
          Center(
            child: Stack(
              children: [
                GestureDetector(
                  onTap: _busy ? null : _pickAvatar,
                  child: CircleAvatar(
                    radius: 52,
                    backgroundColor: const Color(0xFFCCD0D5),
                    backgroundImage: ProfilePhoto.provider(_avatarUrl),
                    child: ProfilePhoto.provider(_avatarUrl) == null
                        ? const Icon(Icons.person, size: 52, color: Colors.white)
                        : null,
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Material(
                    color: _chipGrey,
                    shape: const CircleBorder(),
                    elevation: 1,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _busy ? null : _pickAvatar,
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.camera_alt, size: 18),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _displayName,
            decoration: const InputDecoration(
              labelText: 'အမည်',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _username,
            decoration: const InputDecoration(
              labelText: 'Username',
              hintText: 'a-z, 0-9, _',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bio,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'မိတ်ဆက်',
              hintText: 'မိမိအကြောင်း ရေးပါ',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _gender,
            decoration: const InputDecoration(
              labelText: 'ကျား / မ',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: '', child: Text('မရွေးရသေး')),
              DropdownMenuItem(value: 'male', child: Text('ကျား')),
              DropdownMenuItem(value: 'female', child: Text('မ')),
              DropdownMenuItem(value: 'other', child: Text('အခြား')),
            ],
            onChanged: (value) => setState(() => _gender = value ?? ''),
          ),
          const SizedBox(height: 12),
          const Text(
            'အောက်က အချက်အလက်တွေက မဖြည့်မနေရ မဟုတ်ပါ။ '
            'ကိုယ်တိုင် ရွေးထားတာကိုပဲ ကိုယ့်အကောင့်အတွက်သာ server မှာ သိမ်းပြီး '
            'profile နဲ့ friend search (မြို့) မှာ ပြပါတယ်။ '
            'မပြချင်ရင် မရွေးရသေး ပြန်ထားလို့ ရပြီး Account settings > Privacy မှာ '
            'private profile / discoverable ကို ပိတ်ထားလို့လည်း ရပါတယ်။',
            style: TextStyle(fontSize: 12.5, height: 1.45),
          ),
          const SizedBox(height: 12),
          _selectBox(
            label: 'အလုပ်အကိုင်',
            value: _occupation,
            options: profileOccupations,
            onChanged: (v) => setState(() => _occupation = v ?? ''),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('country|$_countryId|${_countries.length}'),
            initialValue: _countries.any((c) => c.id == _countryId)
                ? _countryId
                : '',
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'နိုင်ငံ',
              border: const OutlineInputBorder(),
              suffixIcon: _loadingPlaces
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
            ),
            items: [
              const DropdownMenuItem(value: '', child: Text('မရွေးရသေး')),
              for (final c in _countries)
                DropdownMenuItem(
                  value: c.id,
                  child: Text(
                    c.engName.isEmpty || c.engName == c.displayName
                        ? c.displayName
                        : '${c.displayName} (${c.engName})',
                  ),
                ),
            ],
            onChanged: _pickCountry,
          ),
          const SizedBox(height: 12),
          _selectBox(
            label: 'တိုင်း / ပြည်နယ်',
            value: _region,
            options: profileRegionsForCountry(_countryId),
            onChanged: (v) => setState(() {
              _region = v ?? '';
              // A Myanmar city outside the new region no longer fits.
              final regionCities =
                  profileCitiesForRegion(_countryId, _region);
              if (regionCities.isNotEmpty &&
                  _city.isNotEmpty &&
                  !regionCities.contains(_city)) {
                _city = '';
                _cityId = '';
              }
            }),
          ),
          const SizedBox(height: 12),
          _selectBox(
            label: 'မြို့',
            value: _city,
            options: _cityOptions,
            onChanged: _pickCity,
          ),
          if (_settings.isLoggedIn && !_settings.isGoogleAccount) ...[
            const Divider(height: 40),
            const Text(
              'စကားဝှက်',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _currentPassword,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'လက်ရှိ စကားဝှက်',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newPassword,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'စကားဝှက် အသစ် (၈ လုံးနှင့်အထက်)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : _changePassword,
              child: const Text('စကားဝှက် ပြောင်းမည်'),
            ),
          ],
        ],
      ),
    );
  }
}

