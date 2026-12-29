import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';

/// Pure helpers for auto-created trip-replay Clips: who may see one,
/// and how a clip becomes a replayable [TripLog] when its trip is not
/// on this device. Kept widget/network free for unit tests.

/// Whether [post] (a clip) may be rendered for [viewerId].
///
/// The backend is the authority and should never send a private
/// trip's clip to anyone else; this is the client-side guard for a
/// visibility mismatch (e.g. clip PUBLIC but its trip PRIVATE).
/// Rules: the owner always sees their own clip; anyone else only
/// sees it when the effective (most restrictive of clip/trip)
/// visibility allows the scope — public scope needs PUBLIC, the
/// friends scope also allows FRIENDS. PRIVATE is owner-only, always.
bool clipVisibleTo(
  TravelPost post, {
  required String viewerId,
  required bool friendsScope,
}) {
  if (!post.isTripReplayClip) return true;
  final own =
      (viewerId.isNotEmpty && post.authorId == viewerId) ||
      (!post.fromServer && post.authorId.isEmpty);
  if (own) return true;
  return switch (post.effectiveVisibility) {
    PostVisibility.public => true,
    PostVisibility.friends => friendsScope,
    PostVisibility.private => false,
  };
}

/// Filters a mixed Clips list through [clipVisibleTo], preserving
/// order. Non-clip posts pass through untouched.
List<TravelPost> visibleClips(
  List<TravelPost> posts, {
  required String viewerId,
  required bool friendsScope,
}) => [
  for (final post in posts)
    if (clipVisibleTo(post, viewerId: viewerId, friendsScope: friendsScope))
      post,
];

/// Builds the [TripLog] the replay player needs for a clip whose
/// trip is not stored locally (another user's trip, or a reinstall).
/// [track] is the server track (with timestamps when the backend
/// sends them); when it is empty the clip's embedded path is used,
/// spreading points evenly across the trip duration. [moments] are
/// the server moments; when empty, the clip's media is used with
/// capture times spread across the trip so they still interrupt the
/// route in order.
TripLog replayLogFromClip(
  TravelPost post, {
  List<TripTrackPoint> track = const [],
  List<TripMedia> moments = const [],
}) {
  final timedTrack = [
    for (final point in track)
      if (point.at.year >= 2000) point,
  ];
  final started =
      post.tripStartedAt ??
      (timedTrack.isNotEmpty ? timedTrack.first.at : post.createdAt);
  var ended =
      post.tripEndedAt ?? (timedTrack.isNotEmpty ? timedTrack.last.at : null);
  if (ended == null || !ended.isAfter(started)) {
    final seconds = post.durationSec > 0 ? post.durationSec : 60;
    ended = started.add(Duration(seconds: seconds));
  }
  final spanMs = ended.difference(started).inMilliseconds;
  DateTime atFraction(double fraction) =>
      started.add(Duration(milliseconds: (spanMs * fraction).round()));

  // Server points without timestamps parse as the Unix epoch;
  // spread those across the trip span (keeping server order)
  // instead of collapsing the route onto one instant.
  final untimestamped =
      track.isNotEmpty && track.any((point) => point.at.year < 2000);
  var points = untimestamped
      ? [
          for (var i = 0; i < track.length; i++)
            TripTrackPoint(
              latitude: track[i].latitude,
              longitude: track[i].longitude,
              at: atFraction(track.length == 1 ? 0 : i / (track.length - 1)),
            ),
        ]
      : ([...track]..sort((a, b) => a.at.compareTo(b.at)));
  if (points.isEmpty && post.path.isNotEmpty) {
    final path = post.displayPath;
    points = [
      for (var i = 0; i < path.length; i++)
        TripTrackPoint(
          latitude: path[i].latitude,
          longitude: path[i].longitude,
          at:
              path[i].recordedAt ??
              atFraction(path.length == 1 ? 0 : i / (path.length - 1)),
        ),
    ]..sort((a, b) => a.at.compareTo(b.at));
  }

  var media = [...moments]..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
  if (media.isEmpty && post.media.isNotEmpty) {
    final items = [
      for (final item in post.media)
        if (item.url.isNotEmpty) item,
    ];
    media = [
      for (var i = 0; i < items.length; i++)
        TripMedia(
          id: items[i].clientId.isNotEmpty
              ? items[i].clientId
              : (items[i].id.isNotEmpty ? items[i].id : 'clip-media-$i'),
          kind: items[i].isVideo ? TripMediaKind.video : TripMediaKind.photo,
          relativePath: '',
          capturedAt: atFraction(
            items.length == 1 ? 0.5 : i / (items.length - 1),
          ),
          remoteUrl: items[i].url,
          serverId: items[i].id,
          latitude: items[i].latitude,
          longitude: items[i].longitude,
          syncPending: false,
        ),
    ];
  }

  return TripLog(
    id: post.clipTripId.isNotEmpty ? post.clipTripId : post.id,
    routeId: post.routeId,
    routeName: post.title.isNotEmpty ? post.title : post.routeName,
    mode: post.mode,
    startedAt: started,
    endedAt: ended,
    status: TripStatus.completed,
    distanceMeters: post.distanceMeters,
    track: points,
    media: media,
    serverTripId: post.clipTripId,
    visibility: post.effectiveVisibility.apiValue,
    syncState: TripSyncState.synced,
  );
}

/// True when finishing a trip with this visibility should tell the
/// user a Clip was posted. Private trips never get a public-post
/// notice (their clip, if the backend creates one, is owner-only).
bool clipNoticeForVisibility(String visibility) {
  final value = visibility.trim().toUpperCase();
  return value == 'PUBLIC' || value == 'FRIENDS';
}


/// Gallery items for a post detail: the post's own media plus the
/// trip's moments, deduped by id and URL, moments in capture order
/// after any post-only media. Feed/clip payloads do not reliably
/// embed trip moments (they live behind GET /trips/:id/media), so a
/// post detail that only renders [TravelPost.media] shows an empty
/// gallery even though the moments were posted — callers fetch the
/// moments (and/or pass the local log's) and merge through here.
/// Callers pass local-only moments with a resolved file: URL in
/// [TripMedia.remoteUrl] so they still show on the owner's phone
/// before/without upload.
List<PostMedia> postMediaWithMoments(
  List<PostMedia> postMedia,
  List<TripMedia> moments,
) {
  final ordered = [...moments]
    ..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
  final momentItems = [
    for (final moment in ordered)
      if (moment.remoteUrl.isNotEmpty)
        PostMedia(
          id: moment.serverId.isNotEmpty ? moment.serverId : moment.id,
          url: moment.remoteUrl,
          isVideo: moment.isVideo,
          clientId: moment.id,
          latitude: moment.latitude,
          longitude: moment.longitude,
          capturedAt: moment.capturedAt,
        ),
  ];
  bool sameMoment(PostMedia a, PostMedia b) =>
      (a.id.isNotEmpty && a.id == b.id) ||
      (a.clientId.isNotEmpty &&
          (a.clientId == b.clientId || a.clientId == b.id)) ||
      (b.clientId.isNotEmpty && b.clientId == a.id) ||
      a.url == b.url;

  final merged = <PostMedia>[];
  // Post-only media first (existing gallery order), but when a
  // moment is the same item, the moment's copy wins in place: the
  // post payload carries the server URL, which may be dead (lost
  // pre-R2 file), while the owner's moment carries the local file.
  // The old dedupe kept the dead URL and dropped the local copy.
  for (final item in postMedia) {
    if (item.url.isEmpty) continue;
    PostMedia? match;
    for (final momentItem in momentItems) {
      if (sameMoment(item, momentItem)) {
        match = momentItem;
        break;
      }
    }
    if (match == null) {
      if (!merged.any((existing) => sameMoment(existing, item))) {
        merged.add(item);
      }
    } else if (!merged.any((existing) => sameMoment(existing, match!))) {
      merged.add(
        match.copyWith(
          latitude: match.latitude ?? item.latitude,
          longitude: match.longitude ?? item.longitude,
          capturedAt: match.capturedAt ?? item.capturedAt,
        ),
      );
    }
  }
  for (final momentItem in momentItems) {
    if (!merged.any((existing) => sameMoment(existing, momentItem))) {
      merged.add(momentItem);
    }
  }
  return merged;
}
