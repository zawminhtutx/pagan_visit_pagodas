import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/social/post_detail_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/profile_photo.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';
import 'package:bagan_pilgrimage/widgets/post_time.dart';
import 'package:bagan_pilgrimage/widgets/post_route_map.dart';

final _savingRoutes = <String>{};

/// Bookmark state changed from a card, keyed by server trip id, so
/// the icon flips immediately even though the card is stateless and
/// parents only refresh on pull. Server `savedByMe` stays the truth
/// on the next fetch; an override only bridges until then.
final _savedOverrides = ValueNotifier<Map<String, bool>>({});
final _savingBookmarks = <String>{};

class TravelPostCard extends StatelessWidget {
  const TravelPostCard({
    super.key,
    required this.post,
    this.onDelete,
    this.onEdit,
    this.onLike,
    this.onComment,
    this.onReact,
    this.onSavedChanged,
    this.compact = false,
  });

  final TravelPost post;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final ValueChanged<String>? onReact;

  /// Called after a bookmark save/unsave succeeds (Saved screen
  /// removes the card when this reports false).
  final ValueChanged<bool>? onSavedChanged;
  final bool compact;

  static const reactions = ['👍', '❤️', '😆', '😮', '😢'];
  static const likeColor = Brand.terracotta;


  bool get _mine => post.ownedBy(
    AppSettings.instance.authUserId,
    name: AppSettings.instance.authName,
  );

  bool get _thumbLike =>
      post.liked && (post.reaction.isEmpty || post.reaction == '👍');

  String? get _actionEmoji {
    if (!post.liked) return null;
    if (post.reaction.isEmpty || post.reaction == '👍') return null;
    return post.reaction;
  }

  String get _likeLabel {
    if (!post.liked) return 'ကြိုက်';
    if (post.reaction.isNotEmpty && post.reaction != '👍') return post.reaction;
    return 'ကြိုက်ပြီး';
  }

  Color _likeColor(Color fallback) => post.liked ? likeColor : fallback;

  @override
  Widget build(BuildContext context) {
    if (post.isPlaceReview) return _buildPlaceReview(context);
    final theme = Theme.of(context);
    final name = post.authorName.isEmpty ? 'ခရီးသည်' : post.authorName;
    final muted = theme.colorScheme.onSurfaceVariant;
    final avatar = ProfilePhoto.provider(post.authorAvatar);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0.4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      // Tapping a posted post reopens its trip route record
      // (route map, replay, photos) on the post detail screen.
      // The media strip forwards its tap here too (its PageView /
      // video detectors otherwise swallow taps on the photo area);
      // like/comment/menu buttons keep their own actions.
      child: InkWell(
        onTap: () => _openDetail(context),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (post.isReshare) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor:
                        theme.colorScheme.surfaceContainerHighest,
                    backgroundImage:
                        ProfilePhoto.provider(post.sharedByAvatar),
                    child: ProfilePhoto.provider(post.sharedByAvatar) == null
                        ? const Icon(Icons.person, size: 16)
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${post.sharedByName.isEmpty ? 'ခရီးသည်' : post.sharedByName} က မျှဝေထားသည်',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(post.visibility.icon, size: 14, color: muted),
                ],
              ),
            ),
            if (post.shareCaption.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: Text(
                  post.shareCaption,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            const Divider(height: 16),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  backgroundImage: avatar,
                  child: avatar == null
                      ? Text(name.characters.first)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.isReshare ? 'မူရင်း: $name' : name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Row(
                        children: [
                          Flexible(child: PostTimeText(post.createdAt)),
                          Text(
                            '  ·  ',
                            style: theme.textTheme.bodySmall,
                          ),
                          Icon(
                            post.visibility.icon,
                            size: 14,
                            color: muted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'ပိုမို',
                  icon: const Icon(Icons.more_horiz),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _more(context),
                ),
              ],
            ),
          ),
          if (post.caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Text(post.caption, style: theme.textTheme.bodyLarge),
            ),
          if (post.title.isNotEmpty &&
              post.title != post.caption &&
              (post.caption.isEmpty || post.title != post.routeName))
            Padding(
              padding: EdgeInsets.fromLTRB(12, post.caption.isEmpty ? 10 : 4, 12, 8),
              child: Text(
                post.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          // Local-first media: owner's moment files replace dead
          // server URLs and appear even when the feed payload
          // embedded none; the same resolved list pins the map.
          ResolvedMediaBuilder(
            post: post,
            builder: (context, media) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (media.isNotEmpty)
                  PostMediaStrip(
                    media: media,
                    height: compact ? 240 : 320,
                    onTap: () => _openDetail(context),
                  ),
                if (post.hasRouteMap ||
                    media.any((item) => item.hasLocation))
                  PostRouteMap(
                    path: post.displayPath,
                    stops: post.stops,
                    moments: media,
                    height: compact ? 180 : 220,
                    onTap: () => _openDetail(context),
                  ),
              ],
            ),
          ),
          if (post.hasRouteMap)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () => _saveRoute(context),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: Text(
                    post.displayPath.length <= 1
                        ? 'နေရာ သိမ်းမည်'
                        : 'ခရီးစဉ်ထဲ သိမ်းမည်',
                  ),
                ),
              ),
            ),
          if (post.stops.isNotEmpty &&
              (post.stops.length > 1 ||
                  post.stops.first.name != post.title))
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < post.stops.length; i++)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: CircleAvatar(
                        radius: 10,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                      label: Text(
                        post.stops[i].name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                Icon(post.mode.icon, size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Text(post.mode.label, style: theme.textTheme.bodySmall),
                if (post.cityName.isNotEmpty) ...[
                  const Text('  ·  '),
                  Expanded(
                    child: Text(
                      post.cityName,
                      style: theme.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ] else
                  const Spacer(),
                Text(
                  '${TripLog.formatClock(post.duration)}  ·  ${TripLog.formatKm(post.distanceMeters)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (post.likeCount > 0 ||
              post.commentCount > 0 ||
              post.shareCount > 0 ||
              post.liked)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                children: [
                  if (post.likeCount > 0 || post.liked) ...[
                    Text(
                      post.reaction.isNotEmpty ? post.reaction : '👍',
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      post.liked
                          ? post.likeCount > 1
                              ? 'သင်နှင့် ${post.likeCount}'
                              : 'သင် ကြိုက်ထားသည်'
                          : '${post.likeCount}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: post.liked ? likeColor : muted,
                        fontWeight: post.liked ? FontWeight.w600 : null,
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (post.commentCount > 0)
                    TextButton(
                      onPressed: onComment,
                      child: Text('မှတ်ချက် ${post.commentCount} ခု'),
                    ),
                  if (post.shareCount > 0)
                    Text(
                      'မျှဝေ ${post.shareCount} ကြိမ်',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          const Divider(height: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Row(
              children: [
                Expanded(
                  child: Builder(
                    builder: (actionContext) => _Action(
                      icon: _thumbLike || !post.liked
                          ? (_thumbLike
                              ? Icons.thumb_up
                              : Icons.thumb_up_outlined)
                          : Icons.thumb_up_outlined,
                      emoji: _actionEmoji,
                      label: _likeLabel,
                      color: _likeColor(muted),
                      onPressed: onLike,
                      onLongPress: onReact == null
                          ? null
                          : () => _pickReaction(actionContext),
                    ),
                  ),
                ),
                Expanded(
                  child: _Action(
                    icon: Icons.chat_bubble_outline,
                    label: 'မှတ်ချက်',
                    color: muted,
                    onPressed: onComment,
                  ),
                ),
                Expanded(
                  child: _Action(
                    icon: post.sharedByMe
                        ? Icons.share
                        : Icons.share_outlined,
                    label: post.sharedByMe ? 'မျှဝေပြီး' : 'မျှဝေမည်',
                    color: post.sharedByMe ? likeColor : muted,
                    onPressed: post.canReshare
                        ? () => _share(context)
                        : null,
                  ),
                ),
                Expanded(
                  child: ValueListenableBuilder<Map<String, bool>>(
                    valueListenable: _savedOverrides,
                    builder: (context, overrides, _) {
                      final saved =
                          overrides[post.engagementId] ?? post.savedByMe;
                      return _Action(
                        icon: saved
                            ? Icons.bookmark
                            : Icons.bookmark_border,
                        label: saved ? 'သိမ်းပြီး' : 'သိမ်းမည်',
                        color: saved ? likeColor : muted,
                        onPressed: post.canSave
                            ? () => _toggleSave(context, saved)
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }

  /// Bookmark / un-bookmark this post for the Saved Trips screen.
  /// Works on a friend's shared post and on my own post alike; the
  /// server stores only a reference to the original trip.
  Future<void> _toggleSave(BuildContext context, bool saved) async {
    if (!ApiClient.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('သိမ်းရန် login ဝင်ပါ။')),
      );
      return;
    }
    final key = post.engagementId;
    if (key.isEmpty || _savingBookmarks.contains(key)) return;
    _savingBookmarks.add(key);
    // Flip first so the tap feels instant; revert on failure.
    _savedOverrides.value = {..._savedOverrides.value, key: !saved};
    try {
      if (saved) {
        await ApiClient.instance.unsaveTrip(key);
      } else {
        await ApiClient.instance.saveTrip(key);
      }
      onSavedChanged?.call(!saved);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'သိမ်းထားသည်မှ ဖြုတ်ပြီးပါပြီ။'
                : 'သိမ်းထားသော ခရီးစဉ်များထဲ သိမ်းပြီးပါပြီ။',
          ),
        ),
      );
    } catch (error) {
      _savedOverrides.value = {..._savedOverrides.value, key: saved};
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      _savingBookmarks.remove(key);
    }
  }

  void _openDetail(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PostDetailPage(post: post)),
    );
  }

  Pagoda? get _place =>
      post.place ??
      (post.placeId.isEmpty
          ? null
          : Pagoda(
              id: post.placeId,
              mmName: post.title,
              engName: '',
              latitude: post.stops.isEmpty ? null : post.stops.first.latitude,
              longitude:
                  post.stops.isEmpty ? null : post.stops.first.longitude,
              kind: post.placeKindValue,
              cityId: post.cityId,
            ));

  void _openPlace(BuildContext context) {
    final place = _place;
    if (place == null) {
      // No place to open: fall back to the post detail instead of
      // swallowing the tap.
      _openDetail(context);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlaceDetailPage(place: place)),
    );
  }

  /// Place post (နေရာပို့စ်) card: tapping the card, the place name, or the
  /// comment action opens the place detail page, whose reviews section
  /// handles the comments. No edit/delete menu in the feed.
  Widget _buildPlaceReview(BuildContext context) {
    final theme = Theme.of(context);
    final name = post.authorName.isEmpty ? 'ခရီးသည်' : post.authorName;
    final muted = theme.colorScheme.onSurfaceVariant;
    final avatar = ProfilePhoto.provider(post.authorAvatar);
    final kind = post.placeKindValue;
    final engName = post.place?.engName.trim() ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0.4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      child: InkWell(
        onTap: () => _openPlace(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    backgroundImage: avatar,
                    child: avatar == null
                        ? Text(name.characters.first)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Row(
                          children: [
                            Flexible(child: PostTimeText(post.createdAt)),
                            Text(
                              '  ·  ',
                              style: theme.textTheme.bodySmall,
                            ),
                            Icon(
                              post.visibility.icon,
                              size: 14,
                              color: muted,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(kind.icon, size: 16, color: kind.color),
                    label: const Text('နေရာပို့စ်'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                children: [
                  Icon(kind.icon, size: 20, color: kind.color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          post.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (engName.isNotEmpty && engName != post.title)
                          Text(
                            engName,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: muted),
                ],
              ),
            ),
            if (post.rating != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: Row(
                  children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(
                        i <= post.rating! ? Icons.star : Icons.star_border,
                        size: 16,
                        color: Colors.amber,
                      ),
                    const SizedBox(width: 6),
                    Text(
                      'အမှတ် ${post.rating}/5',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
            if (post.caption.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Text(post.caption, style: theme.textTheme.bodyLarge),
              ),
            if (post.media.isNotEmpty) ...[
              const SizedBox(height: 6),
              PostMediaStrip(
                media: post.media,
                height: compact ? 240 : 320,
                onTap: () => _openPlace(context),
              ),
            ],
            if (post.likeCount > 0 || post.commentCount > 0 || post.liked)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: Row(
                  children: [
                    if (post.likeCount > 0 || post.liked) ...[
                      const Text('👍', style: TextStyle(fontSize: 16)),
                      const SizedBox(width: 4),
                      Text(
                        post.liked
                            ? post.likeCount > 1
                                  ? 'သင်နှင့် ${post.likeCount}'
                                  : 'သင် ကြိုက်ထားသည်'
                            : '${post.likeCount}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: post.liked ? likeColor : muted,
                          fontWeight: post.liked ? FontWeight.w600 : null,
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (post.commentCount > 0)
                      TextButton(
                        onPressed: () => _openPlace(context),
                        child: Text('မှတ်ချက် ${post.commentCount} ခု'),
                      ),
                  ],
                ),
              ),
            const Divider(height: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
              child: Row(
                children: [
                  Expanded(
                    child: _Action(
                      icon: post.liked
                          ? Icons.thumb_up
                          : Icons.thumb_up_outlined,
                      label: post.liked ? 'ကြိုက်ပြီး' : 'ကြိုက်',
                      color: _likeColor(muted),
                      onPressed: onLike,
                    ),
                  ),
                  Expanded(
                    child: _Action(
                      icon: Icons.chat_bubble_outline,
                      label: 'မှတ်ချက်',
                      color: muted,
                      onPressed: () => _openPlace(context),
                    ),
                  ),
                  Expanded(
                    child: _Action(
                      icon: Icons.open_in_full_outlined,
                      label: 'ကြည့်မည်',
                      color: muted,
                      onPressed: () => _openDetail(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveRoute(BuildContext context) async {
    final key = post.engagementId.isNotEmpty ? post.engagementId : post.id;
    if (key.isEmpty || _savingRoutes.contains(key)) return;
    _savingRoutes.add(key);
    try {
      final saved = await JourneyStore.saveSharedPostRoute(post);
      // Saving the route into My Choices Trips must also bookmark
      // the post, otherwise it never appears on the Saved Trips
      // screen. Runs even when the local route was already saved,
      // so re-tapping save heals saves made before this fix. A
      // bookmark failure (offline / not logged in) does not undo
      // the local route save.
      var bookmarked = false;
      if (post.canSave && ApiClient.instance.isLoggedIn) {
        try {
          await ApiClient.instance.saveTrip(post.engagementId);
          bookmarked = true;
          _savedOverrides.value = {
            ..._savedOverrides.value,
            post.engagementId: true,
          };
          onSavedChanged?.call(true);
        } catch (_) {
          bookmarked = false;
        }
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            bookmarked
                ? '${saved.routeName} ကို သိမ်းထားသော ခရီးစဉ်များထဲ '
                      'သိမ်းပြီးပါပြီ။'
                : saved.alreadySaved
                ? '${saved.routeName} ကို ${saved.cityName} ခရီးစဉ်ထဲ သိမ်းပြီးသား ဖြစ်ပါသည်။'
                : '${saved.routeName} ကို ${saved.cityName} ကိုယ်ပိုင်ခရီးစဉ်ထဲ သိမ်းပြီးပါပြီ။',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', '').replaceFirst(
                  'FormatException: ',
                  '',
                ),
          ),
        ),
      );
    } finally {
      _savingRoutes.remove(key);
    }
  }

  Future<void> _more(BuildContext host) async {
    await showModalBottomSheet<void>(
      context: host,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.open_in_full_outlined),
              title: const Text('ပို့စ် ကြည့်မည်'),
              onTap: () {
                Navigator.pop(context);
                _openDetail(host);
              },
            ),
            if (post.hasRouteMap)
              ListTile(
                leading: const Icon(Icons.bookmark_add_outlined),
                title: Text(
                  post.displayPath.length <= 1
                      ? 'နေရာ သိမ်းမည်'
                      : 'ကိုယ်ပိုင်ခရီးစဉ်ထဲ သိမ်းမည်',
                ),
                onTap: () {
                  Navigator.pop(context);
                  _saveRoute(host);
                },
              ),
            if (post.canSave)
              ListTile(
                leading: Icon(
                  (_savedOverrides.value[post.engagementId] ??
                          post.savedByMe)
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                ),
                title: Text(
                  (_savedOverrides.value[post.engagementId] ??
                          post.savedByMe)
                      ? 'သိမ်းထားသည်မှ ဖြုတ်မည်'
                      : 'သိမ်းထားသော ခရီးစဉ်များထဲ သိမ်းမည်',
                ),
                onTap: () {
                  Navigator.pop(context);
                  _toggleSave(
                    host,
                    _savedOverrides.value[post.engagementId] ??
                        post.savedByMe,
                  );
                },
              ),
            if (post.canReshare)
              ListTile(
                leading: const Icon(Icons.share_outlined),
                title: Text(
                  post.sharedByMe ? 'မျှဝေမှု ပြင်မည်' : 'မျှဝေမည်',
                ),
                onTap: () {
                  Navigator.pop(context);
                  _share(host);
                },
              ),
            if (_mine && onEdit != null)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('ပြင်မည်'),
                onTap: () {
                  Navigator.pop(context);
                  onEdit!();
                },
              ),
            if (_mine && onDelete != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('ဖျက်မည်'),
                onTap: () {
                  Navigator.pop(context);
                  onDelete!();
                },
              ),
            if (!_mine || (onEdit == null && onDelete == null))
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('ဤပို့စ်ကို ပြင်/ဖျက်၍မရပါ'),
              ),
          ],
        ),
      ),
    );
  }

  /// Facebook-style share sheet: pick the audience (never wider
  /// than the original post — friends-only posts offer no public
  /// option, private posts cannot be shared at all) and an optional
  /// caption. The original author keeps credit; nothing is copied.
  Future<void> _share(BuildContext host) async {
    if (!ApiClient.instance.isLoggedIn) {
      ScaffoldMessenger.of(host).showSnackBar(
        const SnackBar(content: Text('မျှဝေရန် login ဝင်ပါ။')),
      );
      return;
    }
    final allowed = post.allowedShareVisibilities;
    var selected = allowed.contains(PostVisibility.friends)
        ? PostVisibility.friends
        : allowed.first;
    final captionController = TextEditingController();
    final action = await showModalBottomSheet<String>(
      context: host,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              16 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'မျှဝေမည်',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'မူရင်း: ${post.authorName.isEmpty ? 'ခရီးသည်' : post.authorName}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: captionController,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText: 'မှတ်ချက် ရေးရန် (မဖြစ်မနေ မဟုတ်)',
                    border: OutlineInputBorder(),
                  ),
                ),
                for (final option in allowed)
                  RadioListTile<PostVisibility>(
                    value: option,
                    groupValue: selected,
                    onChanged: (value) =>
                        setSheetState(() => selected = value ?? selected),
                    secondary: Icon(option.icon),
                    title: Text(switch (option) {
                      PostVisibility.public => 'အားလုံး (Public)',
                      PostVisibility.friends => 'သူငယ်ချင်းများ',
                      PostVisibility.private => 'ကိုယ့် timeline သာ',
                    }),
                    dense: true,
                  ),
                if (post.originalPostVisibility == PostVisibility.friends)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'သူငယ်ချင်းများသာ post ဖြစ်လို့ public မျှဝေ၍မရပါ။',
                    ),
                  ),
                Row(
                  children: [
                    if (post.sharedByMe)
                      TextButton(
                        onPressed: () => Navigator.pop(context, 'unshare'),
                        child: const Text('မျှဝေမှု ဖြုတ်မည်'),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, 'share'),
                      child: const Text('Share'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (action == null || !host.mounted) return;
    try {
      if (action == 'unshare') {
        await ApiClient.instance.unshareTrip(post.engagementId);
        if (!host.mounted) return;
        ScaffoldMessenger.of(host).showSnackBar(
          const SnackBar(content: Text('မျှဝေမှု ဖြုတ်ပြီးပါပြီ။')),
        );
      } else {
        await ApiClient.instance.reshareTrip(
          post.engagementId,
          visibility: selected,
          caption: captionController.text,
        );
        if (!host.mounted) return;
        ScaffoldMessenger.of(host).showSnackBar(
          const SnackBar(
            content: Text('မျှဝေပြီးပါပြီ။ Feed ကို refresh လုပ်ကြည့်ပါ။'),
          ),
        );
      }
    } catch (error) {
      if (!host.mounted) return;
      ScaffoldMessenger.of(host).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      captionController.dispose();
    }
  }

  Future<void> _pickReaction(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !context.mounted) return;
    final origin = box.localToGlobal(Offset.zero);
    final picked = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'reaction',
      barrierColor: Colors.black26,
      transitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        final top = (origin.dy - 72).clamp(24.0, 800.0);
        return Stack(
          children: [
            Positioned(
              left: 16,
              right: 16,
              top: top,
              child: Material(
                elevation: 12,
                borderRadius: BorderRadius.circular(36),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final item in reactions)
                        InkWell(
                          onTap: () => Navigator.pop(dialogContext, item),
                          borderRadius: BorderRadius.circular(24),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              item,
                              style: TextStyle(
                                fontSize: post.reaction == item ? 34 : 28,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    if (picked != null) onReact?.call(picked);
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.color,
    this.emoji,
    this.onPressed,
    this.onLongPress,
  });

  final IconData icon;
  final String label;
  final Color color;
  final String? emoji;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (emoji != null)
              Text(emoji!, style: const TextStyle(fontSize: 20))
            else
              Icon(icon, size: 20, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
