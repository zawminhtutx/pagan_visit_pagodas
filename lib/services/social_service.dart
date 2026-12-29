import 'package:bagan_pilgrimage/models/reaction.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/trip_clip.dart';
import 'package:bagan_pilgrimage/models/trip_video.dart';
import 'package:bagan_pilgrimage/models/user_profile.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/clips_signal.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/journey_sync.dart';
import 'package:bagan_pilgrimage/services/profile_photo.dart';

class SocialService {
  SocialService._();
  static final SocialService instance = SocialService._();

  final _api = ApiClient.instance;
  final _settings = AppSettings.instance;

  /// Merge the server profile with this account's cached one. The server
  /// wins for every field, photos included: when the server has a
  /// profile/cover photo it is shown, so switching Gmail accounts shows
  /// that account's photos. A locally picked photo is only kept when
  /// the server has none yet (picked offline, not uploaded) AND the
  /// file belongs to this account ([userId] per-account filename).
  /// Legacy shared files and other accounts' files never carry over —
  /// preferring any existing local file over the server photo is how a
  /// switched account kept showing the previous account's pictures,
  /// and a name-only server profile (Google sign-up) is not "empty",
  /// so the old empty-profile guard did not stop it.
  static UserProfileData mergeRemoteProfile({
    required UserProfileData local,
    required UserProfileData remote,
    String userId = '',
  }) {
    String photo(String localUrl, String remoteUrl, {required bool cover}) {
      if (remoteUrl.isNotEmpty) return remoteUrl;
      if (ProfilePhoto.isOwnedBy(localUrl, userId, cover: cover)) {
        return ProfilePhoto.preferLocalFile(localUrl, remoteUrl);
      }
      return '';
    }

    return remote.copyWith(
      avatarUrl: photo(local.avatarUrl, remote.avatarUrl, cover: false),
      coverUrl: photo(local.coverUrl, remote.coverUrl, cover: true),
    );
  }

  Future<UserProfileData> loadProfile() async {
    final accountKey = _settings.accountKey;
    final local = (await JourneyStore.loadApp()).profile;
    if (!_settings.isLoggedIn) return local;
    try {
      final remote = await _api.getProfile();
      // Account switched while the fetch was in flight: this profile
      // belongs to the previous account. Never save it into (or show
      // it for) the new account; return the new account's cache and
      // let its own load refetch from the server.
      if (_settings.accountKey != accountKey) {
        return (await JourneyStore.loadApp()).profile;
      }
      final merged = mergeRemoteProfile(
        local: local,
        remote: remote,
        userId: accountKey,
      );
      await JourneyStore.saveProfile(merged);
      // Drop cached images for photos that changed with the account.
      if (merged.avatarUrl != local.avatarUrl) {
        await ProfilePhoto.evict(local.avatarUrl);
      }
      if (merged.coverUrl != local.coverUrl) {
        await ProfilePhoto.evict(local.coverUrl);
      }
      await _settings.setSession(
        token: _settings.authToken,
        email: _settings.authEmail,
        name: merged.displayName.trim().isNotEmpty
            ? merged.displayName
            : _settings.authName,
        avatarUrl: merged.avatarUrl,
        replaceAvatar: true,
      );
      return merged;
    } catch (_) {
      // Offline: this account's own cache only. If the account changed
      // mid-fetch, the cache above is the previous account's.
      if (_settings.accountKey != accountKey) {
        return (await JourneyStore.loadApp()).profile;
      }
      return local;
    }
  }

  Future<UserProfileData> saveProfile(UserProfileData profile) async {
    final saved = await JourneyStore.saveProfile(profile);
    if (!_settings.isLoggedIn) return saved;
    final apiAvatar = await ProfilePhoto.toApiUrl(profile.avatarUrl);
    final apiCover = await ProfilePhoto.toApiUrl(profile.coverUrl);
    if (profile.coverUrl.isNotEmpty &&
        !profile.coverUrl.startsWith('http') &&
        !profile.coverUrl.startsWith('data:') &&
        apiCover == null) {
      throw Exception('Cover ပုံကို server သို့ မတင်နိုင်ပါ။');
    }
    // Same for the profile photo: previously a failed avatar upload
    // silently sent an empty avatarUrl, so the new photo never
    // reached the server (friends/other devices kept the old one).
    if (profile.avatarUrl.isNotEmpty &&
        !profile.avatarUrl.startsWith('http') &&
        !profile.avatarUrl.startsWith('data:') &&
        apiAvatar == null) {
      throw Exception('ပရိုဖိုင်ပုံကို server သို့ မတင်နိုင်ပါ။');
    }
    final remote = await _api.patchProfile(
      saved.copyWith(
        avatarUrl: apiAvatar ?? '',
        coverUrl: apiCover ?? '',
      ),
    );
    await JourneyStore.saveProfile(
      saved.copyWith(
        displayName: remote.displayName.isNotEmpty
            ? remote.displayName
            : saved.displayName,
        username: remote.username.isNotEmpty
            ? remote.username
            : saved.username,
      ),
    );
    await _settings.setSession(
      token: _settings.authToken,
      email: _settings.authEmail,
      name: remote.displayName,
      // Keep the saved-account avatar in step with the profile photo.
      avatarUrl: remote.avatarUrl.isNotEmpty
          ? remote.avatarUrl
          : saved.avatarUrl,
      replaceAvatar: true,
    );
    return saved;
  }

  Future<List<TravelPost>> friendsPosts() async {
    if (!_settings.isLoggedIn) return const [];
    try {
      return await _api.friendsFeed();
    } catch (_) {
      return const [];
    }
  }

  /// One emoji per user per post: tapping the same emoji again
  /// unlikes, tapping a different emoji replaces it (count stays).
  /// [reaction] null is the main like button, which toggles the
  /// current emoji (or 👍 when there is none yet). The server holds
  /// the one reaction row; its answer wins when reachable.
  Future<TravelPost> react(TravelPost post, {String? reaction}) async {
    final current = effectiveReaction(
      liked: post.liked,
      reaction: post.reaction,
    );
    final tapped = reaction ?? (current.isEmpty ? defaultReaction : current);
    final optimistic = nextReactionState(
      liked: post.liked,
      reaction: post.reaction,
      likeCount: post.likeCount,
      tapped: tapped,
    );
    var liked = optimistic.liked;
    var nextReaction = optimistic.reaction;
    var likeCount = optimistic.likeCount;
    if (_settings.isLoggedIn) {
      try {
        if (post.isPlaceReview) {
          if (post.placeId.isNotEmpty && post.reviewId.isNotEmpty) {
            final result = await _api.setPlaceReviewLike(
              post.placeId,
              post.reviewId,
              liked: liked,
              reaction: tapped,
            );
            liked = result.liked;
            nextReaction = result.reaction;
            likeCount = result.likeCount;
          }
        } else if (post.engagementId.isNotEmpty) {
          final result = await _api.reactTrip(post.engagementId, tapped);
          liked = result.liked;
          nextReaction = result.reaction;
          likeCount = result.likeCount;
        }
      } catch (_) {
        // Offline/local post: keep the optimistic toggle, remembered
        // locally below.
      }
    }
    final next = post.copyWith(
      liked: liked,
      reaction: nextReaction,
      likeCount: likeCount,
    );
    await _remember(next);
    return next;
  }

  Future<TravelPost> toggleLike(TravelPost post) => react(post);

  Future<void> _remember(TravelPost post) async {
    final id = post.engagementId;
    if (id.isEmpty) return;
    await _settings.setPostReaction(id, post.liked ? post.reaction : '');
    // Place posts are not local trip posts; only the reaction is remembered
    // locally, so they never pollute the local post store.
    if (post.isPlaceReview) return;
    await JourneyStore.touchPost(post);
  }

  TravelPost applyMyReaction(TravelPost post) {
    final stored = _settings.postReactions[post.engagementId];
    if (stored == null) {
      if (post.liked && post.reaction.isEmpty) {
        return post.copyWith(reaction: '👍');
      }
      return post;
    }
    final liked = stored.isNotEmpty;
    return post.copyWith(
      liked: liked,
      reaction: stored,
      likeCount: liked && post.likeCount < 1 ? 1 : post.likeCount,
    );
  }

  List<TravelPost> applyMyReactions(List<TravelPost> posts) => [
    for (final post in posts) applyMyReaction(post),
  ];

  Future<List<TravelPost>> allPosts() async {
    final app = await JourneyStore.loadApp();
    final online = await JourneySync.refreshOnline();
    if (!online) {
      return applyMyReactions(
        _merge(app.cachedFeed, app.posts, publicOnly: false),
      );
    }
    List<TravelPost> public = const [];
    List<TravelPost> friends = const [];
    List<TravelPost> mine = const [];
    try {
      public = await _api.publicFeed();
    } catch (_) {}
    if (_settings.isLoggedIn) {
      try {
        friends = await _api.friendsFeed();
      } catch (_) {}
      try {
        mine = await _api.myTrips();
      } catch (_) {}
    }
    final remote = _merge(
      [...public, ...friends, ...mine],
      const [],
      publicOnly: false,
    );
    if (remote.isNotEmpty) {
      await JourneyStore.saveCachedFeed(remote);
    }
    return applyMyReactions(
      _merge(
        remote.isEmpty ? app.cachedFeed : remote,
        app.posts,
        publicOnly: false,
      ),
    );
  }

  Future<List<TravelPost>> publicPosts() async {
    return allPosts();
  }

  /// Clips feed: auto trip-replay clips from the backend merged with
  /// the existing route-flyover posts and this device's finished
  /// trips. A trip that already has a clip appears once, as the
  /// clip (tapping it opens the replay player). Private clips of
  /// other people are never rendered, whatever the backend sent.
  Future<List<TravelPost>> videoPosts({required bool following}) async {
    final viewerId = _settings.authUserId;
    var clips = const <TravelPost>[];
    try {
      clips = await _api.clips(following: following);
    } catch (_) {
      // Older backend without clips: the flyover feed still works.
    }
    clips = visibleClips(
      clips,
      viewerId: viewerId,
      friendsScope: following,
    );
    final clipTripIds = {
      for (final clip in clips)
        if (clip.clipTripId.isNotEmpty) clip.clipTripId,
    };
    bool shadowedByClip(TravelPost post) =>
        !post.isTripReplayClip &&
        post.serverTripId != null &&
        clipTripIds.contains(post.serverTripId);

    if (following) {
      final posts = visibleClips(
        [
          for (final post in await friendsPosts())
            if ((post.displayPath.length >= 2 || post.isTripReplayClip) &&
                !shadowedByClip(post))
              post,
        ],
        viewerId: viewerId,
        friendsScope: true,
      );
      return _mergeClips(clips, posts);
    }
    final posts = visibleClips(
      [
        for (final post in await allPosts())
          if ((post.displayPath.length >= 2 || post.isTripReplayClip) &&
              !shadowedByClip(post))
            post,
      ],
      viewerId: viewerId,
      friendsScope: false,
    );
    final seen = {
      for (final post in posts)
        if (post.tripLogId != null && post.tripLogId!.isNotEmpty)
          post.tripLogId!,
      for (final clip in clips) clip.clipTripId,
    };
    final app = await JourneyStore.loadApp();
    final extras = <TravelPost>[];
    for (final journey in app.cities.values) {
      for (final log in journey.tripLogs) {
        // Cancelled trips are deleted, never saved private/public
        // or shown on the timeline as a replay extra.
        if (log.isOpen || log.isCancelled || log.track.length < 2) {
          continue;
        }
        if (seen.contains(log.id)) continue;
        if (log.serverTripId.isNotEmpty &&
            clipTripIds.contains(log.serverTripId)) {
          continue;
        }
        // Own finished trips replay from the local log; keep the
        // trip's real visibility so a private trip is badged (and
        // treated) as private even in the owner's own feed.
        extras.add(
          TripVideoSource.fromLog(
            log,
            profile: app.profile,
            authorId: viewerId,
          ).toPost(
            visibility: PostVisibilityUi.fromRaw(log.visibility),
          ).copyWith(
            clipKind: 'trip_replay',
            clipTripId: log.serverTripId,
            feedType: 'clip',
          ),
        );
      }
    }
    extras.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return _mergeClips(clips, [...extras, ...posts]);
  }

  List<TravelPost> _mergeClips(
    List<TravelPost> clips,
    List<TravelPost> posts,
  ) {
    final seen = <String>{};
    final merged = <TravelPost>[];
    for (final post in [...clips, ...posts]) {
      final keys = [
        post.id,
        if (post.clipId.isNotEmpty) 'clip:${post.clipId}',
      ];
      if (keys.any(seen.contains)) continue;
      seen.addAll(keys);
      merged.add(post);
    }
    merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return merged;
  }

  /// Own clips for the profile Clips tab (private ones included —
  /// it is the owner's own profile). Falls back to filtering the
  /// general clips list when `/me/clips` is not there yet.
  Future<List<TravelPost>> myClips() async {
    if (!_settings.isLoggedIn) return const [];
    try {
      final mine = await _api.myClips();
      return visibleClips(
        mine,
        viewerId: _settings.authUserId,
        friendsScope: true,
      );
    } catch (_) {}
    try {
      final all = await _api.clips(following: false);
      return [
        for (final clip in all)
          if (clip.authorId.isNotEmpty &&
              clip.authorId == _settings.authUserId)
            clip,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Deletes an own clip. The trip itself (and its replay in trip
  /// history) stays; only the Clips post goes.
  Future<void> deleteClip(TravelPost post) async {
    if (post.clipId.isEmpty && post.clipTripId.isEmpty) {
      // Local-only replay entry: nothing on the server to delete.
      return;
    }
    await _api.deleteClip(post);
    ClipsSignal.notifyChanged();
  }

  Future<List<TravelPost>> myTimeline() async {
    final app = await JourneyStore.loadApp();
    final uid = _settings.authUserId;
    List<TravelPost> remote = const [];
    if (_settings.isLoggedIn) {
      try {
        remote = await _api.myTrips();
      } catch (_) {}
    }
    final local = [
      for (final post in app.posts)
        if (!post.fromServer && post.ownedBy(uid)) post,
    ];
    return applyMyReactions(_merge(remote, local, publicOnly: false));
  }

  Future<List<TravelPost>> privateTimeline() async {
    final app = await JourneyStore.loadApp();
    final mine = [
      for (final post in app.posts)
        if (!post.fromServer && post.visibility == PostVisibility.private) post,
    ];
    List<TravelPost> remote = const [];
    if (_settings.isLoggedIn) {
      try {
        remote = [
          for (final post in await _api.myTrips())
            if (post.visibility == PostVisibility.private) post,
        ];
      } catch (_) {}
    }
    return applyMyReactions(_merge(remote, mine, publicOnly: false));
  }

  Future<TravelPost> publish(TravelPost post) async {
    var saved = await JourneyStore.upsertPost(post);
    if (_settings.isLoggedIn) {
      try {
        final serverId = await _api.publishTrip(saved);
        saved = saved.copyWith(
          serverTripId: serverId,
          fromServer: true,
          authorId: _settings.authUserId,
        );
        await JourneyStore.upsertPost(saved);
      } catch (_) {}
    }
    return saved;
  }

  Future<TravelPost> updatePost(TravelPost post) async {
    // Place posts are edited from the place page, never as trip posts.
    if (post.isPlaceReview) return post;
    final saved = await JourneyStore.upsertPost(post);
    final id = saved.engagementId;
    if (_settings.isLoggedIn && saved.fromServer && id.isNotEmpty) {
      try {
        await _api.updatePost(
          tripId: id,
          title: saved.title,
          caption: saved.caption,
          visibility: saved.visibility.apiValue,
        );
        for (final item in saved.media.where((media) => media.id.isEmpty)) {
          await _api.addTripMedia(id, item);
        }
      } catch (_) {}
    }
    return saved;
  }

  Future<void> deletePost(TravelPost post) async {
    // Place posts are deleted from the place page, never via trip delete.
    if (post.isPlaceReview) return;
    final ids = <String>{
      post.id,
      post.engagementId,
      if (post.serverTripId != null && post.serverTripId!.isNotEmpty)
        post.serverTripId!,
    }..removeWhere((id) => id.isEmpty);
    if (_settings.isLoggedIn && ids.isNotEmpty) {
      Object? lastError;
      var removed = !post.fromServer && post.serverTripId == null;
      for (final id in ids) {
        try {
          await _api.deleteTrip(id);
          removed = true;
          break;
        } catch (error) {
          lastError = error;
          if (error is ApiException && error.statusCode == 404) {
            removed = true;
            break;
          }
        }
      }
      if (!removed && lastError != null) throw lastError;
    }
    for (final id in ids) {
      await JourneyStore.deletePost(id);
    }
  }

  Future<void> flushPending() async {
    if (!_settings.isLoggedIn) return;
    final app = await JourneyStore.loadApp();
    for (final post in app.posts) {
      if (!post.needsSync) continue;
      try {
        final serverId = await _api.publishTrip(post);
        await JourneyStore.upsertPost(
          post.copyWith(serverTripId: serverId, fromServer: true),
        );
      } catch (_) {}
    }
  }

  Future<void> syncPosts() async {
    if (!_settings.isLoggedIn) return;
    await flushPending();
    List<TravelPost> public = const [];
    List<TravelPost> friends = const [];
    List<TravelPost> mine = const [];
    try {
      public = await _api.publicFeed();
    } catch (_) {}
    try {
      friends = await _api.friendsFeed();
    } catch (_) {}
    try {
      mine = await _api.myTrips();
    } catch (_) {}
    await JourneyStore.saveCachedFeed(
      _merge([...public, ...friends, ...mine], const [], publicOnly: false),
    );
  }

  List<TravelPost> _merge(
    List<TravelPost> remote,
    List<TravelPost> local, {
    required bool publicOnly,
  }) {
    final seen = <String>{};
    final merged = <TravelPost>[];
    void add(TravelPost post) {
      if (publicOnly && !post.isPublic) return;
      final keys = [
        post.id,
        if (post.serverTripId != null && post.serverTripId!.isNotEmpty)
          post.serverTripId!,
      ];
      if (keys.any(seen.contains)) return;
      seen.addAll(keys);
      merged.add(post);
    }

    for (final post in remote) {
      add(post);
    }
    for (final post in local) {
      add(post);
    }
    merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return merged;
  }
}
