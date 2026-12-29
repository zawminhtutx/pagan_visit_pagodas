import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/social/compose_story_page.dart';
import 'package:bagan_pilgrimage/screens/social/story_viewer_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';

const _cardW = 112.0;
const _cardH = 188.0;

class StoryRing {
  const StoryRing({
    required this.user,
    required this.items,
    required this.mine,
    required this.unseen,
  });

  final SocialUser user;
  final List<StoryItem> items;
  final bool mine;
  final bool unseen;

  StoryItem get cover {
    for (final item in items) {
      if (!item.seen) return item;
    }
    return items.last;
  }
}

class StoryStrip extends StatelessWidget {
  const StoryStrip({
    super.key,
    required this.stories,
    required this.onChanged,
  });

  final List<StoryItem> stories;
  final VoidCallback onChanged;

  List<StoryRing> get _rings {
    final grouped = <String, List<StoryItem>>{};
    for (final story in stories) {
      // Expired stories have no media left on the server; keeping
      // them showed covers that never autoplay and a viewer that
      // cannot open anything.
      if (!story.isPlayable) continue;
      grouped.putIfAbsent(story.user.id, () => []).add(story);
    }
    final rings = [
      for (final entry in grouped.entries)
        StoryRing(
          user: entry.value.first.user,
          items: entry.value,
          mine: entry.value.any((item) => item.mine),
          unseen: entry.value.any((item) => !item.seen),
        ),
    ];
    rings.sort((a, b) {
      if (a.mine != b.mine) return a.mine ? -1 : 1;
      if (a.unseen != b.unseen) return a.unseen ? -1 : 1;
      return 0;
    });
    return rings;
  }

  Future<void> _openAdd(BuildContext context) async {
    if (!AppSettings.instance.isLoggedIn) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SignupPage()),
      );
      return;
    }
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ComposeStoryPage()),
    );
    if (created == true) onChanged();
  }

  Future<void> _openRing(BuildContext context, StoryRing ring) async {
    final rings = _rings;
    final index = rings.indexWhere((item) => item.user.id == ring.user.id);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StoryViewerPage(
          rings: [for (final item in rings) item.items],
          ringIndex: index < 0 ? 0 : index,
        ),
      ),
    );
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final rings = _rings;
    // Prefetch covers/avatars at card size so opening a story and
    // the animated previews paint instantly instead of waiting on
    // full-resolution downloads.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      for (final ring in rings.take(8)) {
        for (final item in ring.items.take(2)) {
          if (item.isVideo) continue;
          final image = ProfilePhoto.provider(item.mediaUrl, cacheWidth: 336);
          if (image != null) precacheImage(image, context);
        }
        final avatar = ProfilePhoto.provider(ring.user.avatarUrl, cacheWidth: 96);
        if (avatar != null) precacheImage(avatar, context);
      }
    });
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: _cardH + 16,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            children: [
              _CreateStoryCard(onTap: () => _openAdd(context)),
              for (final ring in rings)
                _StoryPhotoCard(
                  // Key by user so animation/cycle state follows the
                  // ring when the strip reorders (pending story,
                  // seen/unseen sort) instead of sticking to a slot.
                  key: ValueKey('story-ring-${ring.user.id}'),
                  ring: ring,
                  onTap: () => _openRing(context, ring),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _CreateStoryCard extends StatefulWidget {
  const _CreateStoryCard({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  State<_CreateStoryCard> createState() => _CreateStoryCardState();
}

class _CreateStoryCardState extends State<_CreateStoryCard> {
  String _avatarUrl = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final url = (await JourneyStore.loadApp()).profile.avatarUrl;
    if (mounted && url != _avatarUrl) setState(() => _avatarUrl = url);
  }

  @override
  Widget build(BuildContext context) {
    final image = ProfilePhoto.provider(_avatarUrl);
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            width: _cardW,
            height: _cardH,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x1F000000)),
            ),
            child: Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(12),
                        ),
                        child: image == null
                            ? const ColoredBox(
                                color: Color(0xFF3A3B3C),
                                child: Center(
                                  child: Icon(
                                    Icons.person,
                                    color: Colors.white54,
                                    size: 48,
                                  ),
                                ),
                              )
                            : Image(
                                image: image,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                              ),
                      ),
                    ),
                    const SizedBox(
                      height: 52,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(6, 18, 6, 6),
                        child: Center(
                          child: Text(
                            'Story တင်မည်',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 36,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Brand.terracotta,
                        shape: BoxShape.circle,
                        border: Border.fromBorderSide(
                          BorderSide(color: Colors.white, width: 3),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.add, color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryPhotoCard extends StatefulWidget {
  const _StoryPhotoCard({super.key, required this.ring, required this.onTap});
  final StoryRing ring;
  final VoidCallback onTap;

  @override
  State<_StoryPhotoCard> createState() => _StoryPhotoCardState();
}

/// Animated story preview, social-media style: the cover slowly
/// zooms/pans (Ken Burns), cycles through the ring's stories with a
/// crossfade, and video covers autoplay muted in a loop instead of
/// sitting as a static thumbnail.
class _StoryPhotoCardState extends State<_StoryPhotoCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _zoom;
  Timer? _cycle;
  int _index = 0;

  StoryRing get ring => widget.ring;

  StoryItem get _cover {
    final items = ring.items;
    if (items.isEmpty) return ring.cover;
    return items[_index % items.length];
  }

  @override
  void initState() {
    super.initState();
    _zoom = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    _startCycle();
  }

  void _startCycle() {
    _cycle?.cancel();
    _cycle = null;
    if (ring.items.length > 1) {
      _cycle = Timer.periodic(const Duration(milliseconds: 2800), (_) {
        if (mounted) setState(() => _index += 1);
      });
    }
  }

  @override
  void didUpdateWidget(_StoryPhotoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Stories often arrive after first build (pending upload added,
    // refetch): the cycle timer must start then too, not only when
    // the ring already had >1 item in initState.
    final oldIds = oldWidget.ring.items.map((item) => item.id).join(',');
    final newIds = ring.items.map((item) => item.id).join(',');
    if (oldIds != newIds) {
      _startCycle();
    }
    // Self-heal the Ken Burns zoom if its ticker was muted/stopped
    // (tab switch, strip rebuilt) so previews never sit static.
    if (!_zoom.isAnimating) {
      _zoom.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _cycle?.cancel();
    _zoom.dispose();
    super.dispose();
  }

  Widget _animatedCover(StoryItem cover) {
    if (cover.isVideo) {
      return MediaFill(
        key: ValueKey('story-preview-${cover.id}'),
        url: cover.mediaUrl,
        isVideo: true,
        autoplay: true,
        muted: true,
        // Loop in place: recreating the player on every end left
        // the cover static/black while it re-initialized.
        loop: true,
        onTap: widget.onTap,
      );
    }
    final image = ProfilePhoto.provider(cover.mediaUrl, cacheWidth: 336);
    if (image == null) return _VideoFallback(isVideo: cover.isVideo);
    return AnimatedBuilder(
      animation: _zoom,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_zoom.value);
        return Transform.scale(
          scale: 1 + 0.22 * t,
          alignment: Alignment(-0.4 + 0.8 * t, -0.3 + 0.6 * t),
          child: child,
        );
      },
      child: Image(
        image: image,
        fit: BoxFit.cover,
        // Fill the card: without explicit size the image sized to
        // its decoded pixels inside AnimatedSwitcher's loose
        // constraints, leaving the zoom barely visible / letterboxed.
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (context, error, stackTrace) =>
            _VideoFallback(isVideo: cover.isVideo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cover = _cover;
    final avatar = ProfilePhoto.provider(ring.user.avatarUrl, cacheWidth: 96);
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            width: _cardW,
            height: _cardH,
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1C),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 600),
                    child: KeyedSubtree(
                      key: ValueKey(cover.id),
                      child: _animatedCover(cover),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x66000000),
                          Color(0x00000000),
                          Color(0x00000000),
                          Color(0xCC000000),
                        ],
                        stops: [0, 0.28, 0.55, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ring.unseen ? Brand.gold : Colors.white70,
                          width: 2.4,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: const Color(0xFF3A3B3C),
                        backgroundImage: avatar,
                        child: avatar == null
                            ? Text(
                                ring.user.initial,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                  if (cover.isVideo)
                    const Positioned(
                      right: 8,
                      top: 10,
                      child: Icon(
                        Icons.play_circle_fill,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Text(
                      ring.mine ? 'သင့် Story' : ring.user.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        shadows: [
                          Shadow(color: Colors.black54, blurRadius: 6),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VideoFallback extends StatelessWidget {
  const _VideoFallback({super.key, required this.isVideo});
  final bool isVideo;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF242526),
      child: Center(
        child: Icon(
          isVideo ? Icons.videocam : Icons.photo,
          color: Colors.white38,
          size: 40,
        ),
      ),
    );
  }
}
