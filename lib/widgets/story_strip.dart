import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/social/compose_story_page.dart';
import 'package:bagan_pilgrimage/screens/social/story_viewer_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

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
  const _CreateStoryCard({required this.onTap});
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

class _StoryPhotoCard extends StatelessWidget {
  const _StoryPhotoCard({required this.ring, required this.onTap});
  final StoryRing ring;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cover = ring.cover;
    final image = ProfilePhoto.provider(cover.mediaUrl);
    final avatar = ProfilePhoto.provider(ring.user.avatarUrl);
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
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
                  if (image != null)
                    Image(
                      image: image,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          _VideoFallback(
                        isVideo: cover.isVideo,
                      ),
                    )
                  else
                    _VideoFallback(isVideo: cover.isVideo),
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
  const _VideoFallback({required this.isVideo});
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
