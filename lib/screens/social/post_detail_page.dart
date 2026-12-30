import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/social/comments_sheet.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/clip_replay_opener.dart';
import 'package:bagan_pilgrimage/widgets/offline_notice.dart';
import 'package:bagan_pilgrimage/widgets/post_media_strip.dart';
import 'package:bagan_pilgrimage/widgets/post_route_map.dart';
import 'package:bagan_pilgrimage/widgets/post_time.dart';
import 'package:bagan_pilgrimage/widgets/trip_video_job_card.dart';

/// Post detail (ပို့စ် အသေးစိတ်): tapping a posted post reopens its
/// trip route record — route map, replay, attached photo gallery,
/// caption, date/time, like and comments. Works for feed, clip and
/// profile posts (all are [TravelPost]s); place-review posts keep
/// opening the place page from their card.
class PostDetailPage extends StatefulWidget {
  const PostDetailPage({super.key, required this.post});

  final TravelPost post;

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  late TravelPost _post = widget.post;
  List<PostPathPoint> _fetchedPath = const [];
  bool _loadingRoute = false;

  /// Trip moments fetched for the gallery. Feed/clip payloads do
  /// not reliably embed them (they live behind
  /// GET /trips/:id/media), so rendering only [_post.media] left
  /// the posted trip's photos/videos invisible here.
  List<TripMedia> _moments = const [];
  bool _loadingMedia = false;

  /// Ready blog video attached to this post, playable by viewers.
  /// Seeded from the post payload (`blogVideoUrl` and friends, see
  /// TravelPost.blogVideoUrlFrom); when the payload carries none,
  /// the video-jobs list is tried once — if the backend keeps jobs
  /// owner-only it refuses and the attached card simply stays
  /// hidden for viewers (backend limitation, noted in the PR).
  String _attachedVideoUrl = '';

  List<PostMedia> get _galleryMedia =>
      postMediaWithMoments(_post.media, _moments);

  String get _tripId => _post.clipTripId.isNotEmpty
      ? _post.clipTripId
      : (_post.serverTripId ?? '');

  List<PostPathPoint> get _path =>
      _post.displayPath.isNotEmpty ? _post.displayPath : _fetchedPath;

  bool get _canReplay => _path.length >= 2 || _tripId.isNotEmpty;

  /// The blog-video card (create / watch / share the MP4 file to
  /// other social apps) is owner-only, matching the backend video
  /// jobs, so it shows on my own post — not on a friend's.
  bool get _mine => _post.ownedBy(
    AppSettings.instance.authUserId,
    name: AppSettings.instance.authName,
  );

  @override
  void initState() {
    super.initState();
    _attachedVideoUrl = _post.blogVideoUrl;
    _loadRouteIfNeeded();
    _loadMoments();
    _loadAttachedVideo();
    // Pending offline create-video badge for this post's trip.
    VideoJobService.instance.addListener(_onVideoQueue);
    unawaited(VideoJobService.instance.loadPending());
  }

  @override
  void dispose() {
    VideoJobService.instance.removeListener(_onVideoQueue);
    super.dispose();
  }

  void _onVideoQueue() {
    if (mounted) setState(() {});
  }

  Future<void> _loadAttachedVideo() async {
    if (_attachedVideoUrl.isNotEmpty || _tripId.isEmpty) return;
    if (!AppSettings.instance.isLoggedIn) return;
    try {
      final jobs = await ApiClient.instance.tripVideoJobs(_tripId);
      if (!mounted) return;
      for (final job in jobs) {
        if (job.isReady) {
          setState(() => _attachedVideoUrl = job.videoUrl);
          return;
        }
      }
    } catch (_) {
      // Owner-only jobs / private trip / offline: no attached card.
    }
  }

  String get _videoTitle => _post.title.isNotEmpty
      ? _post.title
      : (_post.routeName.isNotEmpty ? _post.routeName : 'TravelNote trip');

  /// Loads the trip's moments from the server and, for the owner's
  /// own trip on this device, from the local log (local files show
  /// even before their upload lands). Either source failing leaves
  /// the other; the gallery merges and dedupes them.
  Future<void> _loadMoments() async {
    if (_tripId.isEmpty && (_post.tripLogId ?? '').isEmpty) return;
    setState(() => _loadingMedia = true);
    final moments = <TripMedia>[];
    // Local first: instant, works offline/private.
    try {
      final app = await JourneyStore.loadApp();
      for (final journey in app.cities.values) {
        for (final log in journey.tripLogs) {
          final matches =
              (_post.tripLogId != null &&
                  _post.tripLogId!.isNotEmpty &&
                  log.id == _post.tripLogId) ||
              (_tripId.isNotEmpty && log.serverTripId == _tripId);
          if (!matches) continue;
          for (final moment in log.timeline) {
            // Local file first, always: a synced moment's server
            // URL may be dead (pre-R2 file lost on Render's
            // ephemeral disk) while the owner's copy is right here.
            // Preferring remoteUrl hid the photo/video entirely.
            var added = false;
            if (moment.relativePath.isNotEmpty) {
              final file = await TripMediaStore.resolve(moment.relativePath);
              if (await file.exists()) {
                moments.add(moment.copyWith(remoteUrl: 'file:${file.path}'));
                added = true;
              }
            }
            if (!added && moment.remoteUrl.isNotEmpty) {
              moments.add(moment);
            }
          }
        }
      }
    } catch (_) {}
    if (mounted && moments.isNotEmpty) {
      setState(() => _moments = moments);
    }
    // Then the server copy: other devices / reinstall / friends'
    // public trips, and the authoritative URLs once uploaded.
    if (_tripId.isNotEmpty) {
      try {
        final server = await ApiClient.instance.tripMoments(_tripId);
        if (mounted && server.isNotEmpty) {
          setState(
            () => _moments = TripMomentSync.mergeMoments(_moments, server),
          );
        }
      } catch (_) {
        // Private/offline: local gallery above still shows.
      }
    }
    // Own trip on this device: scan for dead server files and
    // re-upload from the local copies so other viewers heal too.
    unawaited(_repairOwnTrip());
    if (mounted) setState(() => _loadingMedia = false);
  }

  /// Feed payloads sometimes carry no path; fetch the server track
  /// so the route record still shows on the map.
  Future<void> _loadRouteIfNeeded() async {
    if (_post.displayPath.isNotEmpty || _tripId.isEmpty) return;
    setState(() => _loadingRoute = true);
    try {
      final track = await ApiClient.instance.tripTrackPoints(_tripId);
      if (!mounted) return;
      setState(() {
        _fetchedPath = [
          for (final point in track)
            PostPathPoint(latitude: point.latitude, longitude: point.longitude),
        ];
      });
    } catch (_) {
      // No route available (private/offline): detail still shows
      // caption, photos and comments.
    } finally {
      if (mounted) setState(() => _loadingRoute = false);
    }
  }

  Future<void> _repairOwnTrip() async {
    try {
      final app = await JourneyStore.loadApp();
      for (final entry in app.cities.entries) {
        for (final log in entry.value.tripLogs) {
          final matches =
              (_post.tripLogId != null &&
                  _post.tripLogId!.isNotEmpty &&
                  log.id == _post.tripLogId) ||
              (_tripId.isNotEmpty && log.serverTripId == _tripId);
          if (!matches || log.serverTripId.isEmpty) continue;
          await TripMomentSync.syncTrip(log, JourneyStore(entry.key));
          LocalMediaIndex.invalidate();
          return;
        }
      }
    } catch (_) {}
  }

  Future<void> _like() async {
    if (_post.fromServer && !AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.likeSignInPrompt)),
      );
      return;
    }
    if (_post.fromServer && !await ensureOnline(context)) return;
    final next = await SocialService.instance.react(_post);
    if (mounted) setState(() => _post = next);
  }

  Future<void> _comment() async {
    if (!await ensureOnline(context)) return;
    if (!_post.fromServer) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commentServerOnly)),
      );
      return;
    }
    await showCommentsSheet(context, _post);
    // Refresh the count after the sheet closes.
    try {
      final comments = await ApiClient.instance.tripComments(
        _post.engagementId,
      );
      if (mounted) {
        setState(() => _post = _post.copyWith(commentCount: comments.length));
      }
    } catch (_) {}
  }

  void _openGallery(int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            PostMediaGalleryPage(
              media: _galleryMedia,
              initialIndex: index,
              serverTripId: _tripId,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final name = _post.authorName.isEmpty ? 'ခရီးသည်' : _post.authorName;
    final avatar = ProfilePhoto.provider(_post.authorAvatar);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.postDetailTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: Brand.terracotta,
                foregroundColor: Brand.gold,
                backgroundImage: avatar,
                child: avatar == null ? Text(name.characters.first) : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      children: [
                        Flexible(child: PostTimeText(_post.createdAt)),
                        const Text('  ·  '),
                        Icon(
                          _post.effectiveVisibility.icon,
                          size: 14,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _post.effectiveVisibility.label,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!_mine &&
              VideoJobService.instance.pendingFor(
                    serverTripId: _tripId,
                    localTripId: _post.tripLogId ?? '',
                  ) !=
                  null) ...[
            const SizedBox(height: 10),
            const Align(
              alignment: Alignment.centerLeft,
              child: PendingVideoBadge(),
            ),
          ],
          if (_post.title.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              _post.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (_post.caption.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(_post.caption, style: theme.textTheme.bodyLarge),
          ],
          const SizedBox(height: 16),
          Text(
            l10n.routeSection,
            style: theme.textTheme.titleMedium?.copyWith(
              color: Brand.terracotta,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (_loadingRoute)
            const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_path.isNotEmpty ||
              _galleryMedia.any((item) => item.hasLocation))
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: PostRouteMap(
                path: _path,
                stops: _post.stops,
                moments: _galleryMedia,
                height: 280,
                onMomentTap: _openGallery,
              ),
            )
          else
            Text(l10n.noRouteRecord, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: Icon(_post.mode.icon, size: 16),
                label: Text(_post.mode.label),
              ),
              if (_post.distanceMeters > 0)
                Chip(
                  avatar: const Icon(Icons.route_outlined, size: 16),
                  label: Text(TripLog.formatKm(_post.distanceMeters)),
                ),
              if (_post.durationSec > 0)
                Chip(
                  avatar: const Icon(Icons.timer_outlined, size: 16),
                  label: Text(TripLog.formatClock(_post.duration)),
                ),
              if (_post.cityName.isNotEmpty)
                Chip(
                  avatar: const Icon(Icons.location_city_outlined, size: 16),
                  label: Text(_post.cityName),
                ),
              if (_post.stops.isNotEmpty)
                Chip(
                  avatar: const Icon(Icons.place_outlined, size: 16),
                  label: Text('${_post.stops.length} stops'),
                ),
            ],
          ),
          if (_post.stops.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (var i = 0; i < _post.stops.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 13,
                  backgroundColor: Brand.terracotta,
                  foregroundColor: Brand.cream,
                  child: Text('${i + 1}', style: const TextStyle(fontSize: 11)),
                ),
                title: Text(_post.stops[i].name),
              ),
          ],
          if (_canReplay) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => openClipReplay(context, _post),
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('Replay route'),
            ),
          ],
          if (!_mine && _attachedVideoUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            AttachedTripVideoCard(
              url: _attachedVideoUrl,
              title: _videoTitle,
              tripDate: _post.tripStartedAt ?? _post.createdAt,
              distanceMeters: _post.distanceMeters,
              duration: _post.duration,
              path: _path,
              stops: _post.stops,
            ),
          ],
          if (_mine &&
              (_tripId.isNotEmpty ||
                  (_post.tripLogId ?? '').isNotEmpty)) ...[
            const SizedBox(height: 12),
            TripVideoJobCard(
              serverTripId: _tripId,
              localTripId: _post.tripLogId ?? '',
              title: _videoTitle,
              tripDate: _post.tripStartedAt ?? _post.createdAt,
              distanceMeters: _post.distanceMeters,
              duration: _post.duration,
              path: _path,
              stops: _post.stops,
              initialVideoUrl: _attachedVideoUrl,
            ),
          ],
          if (_loadingMedia && _galleryMedia.isEmpty) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ] else if (_galleryMedia.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              l10n.photosSection,
              style: theme.textTheme.titleMedium?.copyWith(
                color: Brand.terracotta,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: _galleryMedia.length,
              itemBuilder: (context, index) {
                final item = _galleryMedia[index];
                return InkWell(
                  onTap: () => _openGallery(index),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: Colors.black,
                          child: MediaFill(
                            url: item.url,
                            isVideo: item.isVideo,
                            onTap: () => _openGallery(index),
                          ),
                        ),
                        if (item.isVideo)
                          const Center(
                            child: Icon(
                              Icons.play_circle_fill,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          const Divider(height: 32),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _like,
                  icon: Icon(
                    _post.liked ? Icons.thumb_up : Icons.thumb_up_outlined,
                    color: _post.liked ? Brand.terracotta : null,
                  ),
                  label: Text(
                    _post.likeCount > 0 ? 'Like · ${_post.likeCount}' : 'Like',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _comment,
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: Text(
                    _post.commentCount > 0
                        ? 'Comments · ${_post.commentCount}'
                        : 'Comments',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Full-screen attached-media viewer: swipe between items, pinch to
/// zoom photos, videos play via the shared [MediaFill].
class PostMediaGalleryPage extends StatefulWidget {
  const PostMediaGalleryPage({
    super.key,
    required this.media,
    this.initialIndex = 0,
    this.serverTripId = '',
  });

  final List<PostMedia> media;
  final int initialIndex;
  final String serverTripId;

  @override
  State<PostMediaGalleryPage> createState() => _PostMediaGalleryPageState();
}

class _PostMediaGalleryPageState extends State<PostMediaGalleryPage> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;
  int _attempt = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} / ${widget.media.length}'),
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: widget.media.length,
        onPageChanged: (index) => setState(() => _index = index),
        itemBuilder: (context, index) {
          final item = widget.media[index];
          if (item.isVideo) {
            return Center(child: MediaFill(url: item.url, isVideo: true));
          }
          final image = ProfilePhoto.provider(item.url);
          if (image == null) {
            return BrokenMediaPlaceholder(
              isVideo: false,
              onRetry: () {
                TripMomentSync.noteBrokenUrl(
                  item.url,
                  clientId: item.clientId,
                  serverId: item.id,
                  serverTripId: widget.serverTripId,
                  sizeBytes: item.sizeBytes,
                  isVideo: item.isVideo,
                  capturedAt: item.capturedAt,
                  durationSec: item.durationSec,
                );
                setState(() => _attempt += 1);
              },
            );
          }
          return InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Center(
              child: Image(
                key: ValueKey('${item.url}#$_attempt'),
                image: image,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) {
                  TripMomentSync.noteBrokenUrl(
                  item.url,
                  clientId: item.clientId,
                  serverId: item.id,
                  serverTripId: widget.serverTripId,
                  sizeBytes: item.sizeBytes,
                  isVideo: item.isVideo,
                  capturedAt: item.capturedAt,
                  durationSec: item.durationSec,
                );
                  return BrokenMediaPlaceholder(
                    isVideo: false,
                    onRetry: () {
                      TripMomentSync.noteBrokenUrl(
                  item.url,
                  clientId: item.clientId,
                  serverId: item.id,
                  serverTripId: widget.serverTripId,
                  sizeBytes: item.sizeBytes,
                  isVideo: item.isVideo,
                  capturedAt: item.capturedAt,
                  durationSec: item.durationSec,
                );
                      ProfilePhoto.evict(item.url);
                      setState(() => _attempt += 1);
                    },
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
