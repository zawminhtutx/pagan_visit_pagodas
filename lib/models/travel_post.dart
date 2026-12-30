import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/place_kind.dart';
import 'package:bagan_pilgrimage/models/transport_mode.dart';

enum PostVisibility { public, friends, private }

extension PostVisibilityUi on PostVisibility {
  String get label => switch (this) {
    PostVisibility.public => 'အားလုံး',
    PostVisibility.friends => 'သူငယ်ချင်း',
    PostVisibility.private => 'ကိုယ်ပိုင်',
  };

  String get hint => switch (this) {
    PostVisibility.public => 'မြို့တွင်း အသုံးပြုသူများ မြင်ရသည်',
    PostVisibility.friends => 'သူငယ်ချင်းများသာ မြင်ရသည်',
    PostVisibility.private => 'ကိုယ်တိုင်သာ မြင်ရသည်',
  };

  IconData get icon => switch (this) {
    PostVisibility.public => Icons.public,
    PostVisibility.friends => Icons.group,
    PostVisibility.private => Icons.lock,
  };

  String get apiValue => switch (this) {
    PostVisibility.public => 'PUBLIC',
    PostVisibility.friends => 'FRIENDS',
    PostVisibility.private => 'PRIVATE',
  };

  static PostVisibility fromRaw(String? raw) {
    switch (raw?.toLowerCase()) {
      case 'public':
        return PostVisibility.public;
      case 'friends':
      case 'group':
        return PostVisibility.friends;
      default:
        return PostVisibility.private;
    }
  }
}

class PostMedia {
  const PostMedia({
    required this.url,
    this.id = '',
    this.isVideo = false,
    this.clientId = '',
    this.latitude,
    this.longitude,
    this.capturedAt,
    this.needsRepair = false,
    this.sizeBytes,
    this.durationSec,
  });

  factory PostMedia.fromJson(Map<String, dynamic> json) => PostMedia(
    id: json['id']?.toString() ?? json['clientId']?.toString() ?? '',
    // Trip moments use `url`; older post media used the same field,
    // but tolerate the aliases other endpoints have used so a moment
    // never renders as an empty (invisible) gallery item.
    url:
        (json['url'] ?? json['fileUrl'] ?? json['mediaUrl'] ?? '')
            .toString(),
    isVideo:
        json['isVideo'] == true ||
        (json['type'] ?? json['kind'])?.toString().toLowerCase() ==
            'video',
    // Moment identity + capture location. These used to be dropped,
    // so the app could not match a server media row back to the
    // local moment file (clientId) or pin it on the route map
    // (lat/lng) — when the server file was lost (pre-R2 uploads on
    // Render's ephemeral disk, now 404) the photo/video simply
    // vanished from card, detail, map and profile even though the
    // owner still had the file on the phone.
    clientId: json['clientId']?.toString() ?? '',
    latitude: (json['lat'] as num? ?? json['latitude'] as num?)?.toDouble(),
    longitude: (json['lng'] as num? ?? json['longitude'] as num?)?.toDouble(),
    capturedAt: DateTime.tryParse(
      (json['capturedAt'] ?? json['createdAt'] ?? '').toString(),
    )?.toLocal(),
    // Backend positively checked the backing store and the file is
    // gone (pre-R2 ephemeral disk). The app must trigger the owner
    // re-upload heal instead of rendering the dead URL forever.
    needsRepair:
        json['needsRepair'] == true || json['mediaAvailable'] == false,
    sizeBytes: (json['sizeBytes'] as num?)?.toInt(),
    durationSec: (json['durationSec'] as num?)?.toInt(),
  );

  /// Server row id (falls back to clientId on older payloads).
  final String id;
  final String url;
  final bool isVideo;

  /// Local moment id the owner uploaded with; '' for plain post
  /// media. Matches [TripMedia.id] on the owner's device.
  final String clientId;
  final double? latitude;
  final double? longitude;
  final DateTime? capturedAt;

  /// Server file positively missing; owner device should re-upload.
  final bool needsRepair;
  final int? sizeBytes;
  final int? durationSec;

  bool get hasLocation =>
      latitude != null &&
      longitude != null &&
      latitude!.abs() > 0.0001 &&
      longitude!.abs() > 0.0001;

  /// True when [url] is the owner's on-device file, preferred over
  /// the server copy so a dead server file never hides the moment.
  bool get isLocalFile => url.startsWith('file:');

  PostMedia copyWith({
    String? url,
    bool? isVideo,
    String? clientId,
    double? latitude,
    double? longitude,
    DateTime? capturedAt,
    bool? needsRepair,
    int? sizeBytes,
    int? durationSec,
  }) => PostMedia(
    id: id,
    url: url ?? this.url,
    isVideo: isVideo ?? this.isVideo,
    clientId: clientId ?? this.clientId,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    capturedAt: capturedAt ?? this.capturedAt,
    needsRepair: needsRepair ?? this.needsRepair,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    durationSec: durationSec ?? this.durationSec,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'url': url,
    'isVideo': isVideo,
    'type': isVideo ? 'VIDEO' : 'IMAGE',
    if (clientId.isNotEmpty) 'clientId': clientId,
    if (latitude != null) 'lat': latitude,
    if (longitude != null) 'lng': longitude,
    if (capturedAt != null)
      'capturedAt': capturedAt!.toUtc().toIso8601String(),
    if (sizeBytes != null) 'sizeBytes': sizeBytes,
    if (durationSec != null) 'durationSec': durationSec,
  };
}

class PostPathPoint {
  const PostPathPoint({
    required this.latitude,
    required this.longitude,
    this.recordedAt,
  });

  factory PostPathPoint.fromJson(Map<String, dynamic> json) => PostPathPoint(
    latitude:
        (json['latitude'] as num?)?.toDouble() ??
        (json['lat'] as num?)?.toDouble() ??
        0,
    longitude:
        (json['longitude'] as num?)?.toDouble() ??
        (json['lng'] as num?)?.toDouble() ??
        0,
    // Track timestamps arrive under several names depending on which
    // backend path produced them; replay timing needs any of them.
    recordedAt: DateTime.tryParse(
      (json['recordedAt'] ??
              json['at'] ??
              json['timestamp'] ??
              json['createdAt'] ??
              '')
          .toString(),
    )?.toLocal(),
  );

  final double latitude;
  final double longitude;

  /// When this point was recorded, when the server sent it. Route
  /// replay interpolates by this; null points are spread evenly.
  final DateTime? recordedAt;

  bool get isValid => latitude.abs() > 0.0001 && longitude.abs() > 0.0001;

  Map<String, dynamic> toJson() => {
    'lat': latitude,
    'lng': longitude,
    if (recordedAt != null) 'at': recordedAt!.toUtc().toIso8601String(),
  };

  static List<PostPathPoint> parse(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map)
          PostPathPoint.fromJson(Map<String, dynamic>.from(item)),
    ].where((point) => point.isValid).toList(growable: false);
  }

  static List<PostPathPoint> sample(
    List<PostPathPoint> points, {
    int max = 80,
  }) {
    if (points.length <= max) return points;
    final last = points.length - 1;
    return [
      for (var i = 0; i < max; i++)
        points[((i * last) / (max - 1)).round()],
    ];
  }
}

class ItineraryStop {
  const ItineraryStop({
    required this.id,
    required this.name,
    this.subtitle = '',
    this.latitude,
    this.longitude,
  });

  factory ItineraryStop.fromJson(Map<String, dynamic> json) => ItineraryStop(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    subtitle: json['subtitle']?.toString() ?? '',
    latitude: (json['latitude'] as num?)?.toDouble() ??
        (json['lat'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble() ??
        (json['lng'] as num?)?.toDouble(),
  );

  final String id;
  final String name;
  final String subtitle;
  final double? latitude;
  final double? longitude;

  bool get hasLocation =>
      latitude != null &&
      longitude != null &&
      latitude!.abs() > 0.0001 &&
      longitude!.abs() > 0.0001;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'subtitle': subtitle,
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
  };
}

class TravelPost {
  const TravelPost({
    required this.id,
    required this.title,
    required this.visibility,
    required this.createdAt,
    required this.mode,
    this.caption = '',
    this.cityId = '',
    this.cityName = '',
    this.routeId = '',
    this.routeName = '',
    this.stops = const [],
    this.distanceMeters = 0,
    this.durationSec = 0,
    this.authorName = '',
    this.authorUsername = '',
    this.authorId = '',
    this.authorAvatar = '',
    this.tripLogId,
    this.serverTripId,
    this.fromServer = false,
    this.liked = false,
    this.likeCount = 0,
    this.commentCount = 0,
    this.reaction = '',
    this.media = const [],
    this.path = const [],
    this.feedType = 'trip',
    this.reviewId = '',
    this.placeId = '',
    this.placeKind = '',
    this.rating,
    this.place,
    this.clipId = '',
    this.clipKind = '',
    this.clipTripId = '',
    this.clipTripVisibility,
    this.shareCount = 0,
    this.sharedByMe = false,
    this.savedByMe = false,
    this.reshareId = '',
    this.sharedById = '',
    this.sharedByName = '',
    this.sharedByAvatar = '',
    this.shareCaption = '',
    this.originalVisibility,
    this.tripStartedAt,
    this.tripEndedAt,
    this.blogVideoUrl = '',
  });

  factory TravelPost.fromJson(Map<String, dynamic> json) => TravelPost(
    id: json['id']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    caption: json['caption']?.toString() ?? '',
    visibility: PostVisibilityUi.fromRaw(json['visibility']?.toString()),
    createdAt:
        DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
    mode: TransportMode.fromId(json['mode']?.toString()),
    cityId: json['cityId']?.toString() ?? '',
    cityName: json['cityName']?.toString() ?? '',
    routeId: json['routeId']?.toString() ?? '',
    routeName: json['routeName']?.toString() ?? '',
    stops: [
      for (final item in json['stops'] as List? ?? const [])
        if (item is Map) ItineraryStop.fromJson(Map<String, dynamic>.from(item)),
    ],
    distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
    durationSec: (json['durationSec'] as num?)?.toInt() ?? 0,
    authorName: json['authorName']?.toString() ?? '',
    authorUsername: json['authorUsername']?.toString() ?? '',
    authorId: json['authorId']?.toString() ?? '',
    authorAvatar: json['authorAvatar']?.toString() ?? '',
    tripLogId: json['tripLogId']?.toString(),
    serverTripId: json['serverTripId']?.toString(),
    fromServer: json['fromServer'] == true,
    liked: json['liked'] == true,
    likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
    commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
    reaction: json['reaction']?.toString() ?? '',
    media: [
      for (final item in json['media'] as List? ?? const [])
        if (item is Map) PostMedia.fromJson(Map<String, dynamic>.from(item)),
    ],
    path: PostPathPoint.parse(json['path'] ?? json['trackPoints']),
    feedType: json['feedType']?.toString() ?? 'trip',
    reviewId: _reviewIdFrom(json),
    placeId: json['placeId']?.toString() ?? '',
    placeKind: json['placeKind']?.toString() ?? '',
    rating: (json['rating'] as num?)?.toInt(),
    place: json['place'] is Map
        ? Pagoda.fromSharedJson(
            Map<String, dynamic>.from(json['place'] as Map),
          )
        : null,
    clipId: json['clipId']?.toString() ?? '',
    clipKind: json['clipKind']?.toString() ?? '',
    clipTripId: json['clipTripId']?.toString() ?? '',
    clipTripVisibility: json['clipTripVisibility'] == null
        ? null
        : PostVisibilityUi.fromRaw(json['clipTripVisibility'].toString()),
    shareCount: (json['shareCount'] as num?)?.toInt() ?? 0,
    sharedByMe: json['sharedByMe'] == true,
    savedByMe: json['savedByMe'] == true,
    reshareId: json['reshareId']?.toString() ?? '',
    sharedById: json['sharedById']?.toString() ?? '',
    sharedByName: json['sharedByName']?.toString() ?? '',
    sharedByAvatar: json['sharedByAvatar']?.toString() ?? '',
    shareCaption: json['shareCaption']?.toString() ?? '',
    originalVisibility: json['originalVisibility'] == null
        ? null
        : PostVisibilityUi.fromRaw(json['originalVisibility'].toString()),
    tripStartedAt: DateTime.tryParse(
      json['tripStartedAt']?.toString() ?? '',
    )?.toLocal(),
    tripEndedAt: DateTime.tryParse(
      json['tripEndedAt']?.toString() ?? '',
    )?.toLocal(),
    blogVideoUrl: blogVideoUrlFrom(json),
  );

  /// Ready rendered trip-blog video attached to this post, when the
  /// backend carries it on the post/trip payload (flat
  /// `blogVideoUrl`/`videoUrl`, or nested under `blogVideo`,
  /// `videoJob`, `latestVideoJob` or `trip`). Empty when the backend
  /// only exposes owner-only video jobs and sends no attached URL —
  /// viewers then simply see no attached video (see PostDetailPage,
  /// which also tries the video-jobs list and hides it on refusal).
  static String blogVideoUrlFrom(Map<String, dynamic> json) {
    String pick(Object? raw) => raw?.toString().trim() ?? '';
    for (final key in const [
      'blogVideoUrl',
      'tripVideoUrl',
      'renderedVideoUrl',
      'videoUrl',
    ]) {
      final value = pick(json[key]);
      if (value.isNotEmpty) return value;
    }
    for (final key in const [
      'blogVideo',
      'videoJob',
      'latestVideoJob',
      'tripVideo',
      'trip',
    ]) {
      final nested = json[key];
      if (nested is Map) {
        final value = blogVideoUrlFrom(Map<String, dynamic>.from(nested));
        if (value.isNotEmpty) return value;
        final url = pick(nested['url']);
        // A nested job object: only trust its bare `url` when it
        // looks like a ready render, not some other link.
        if (url.isNotEmpty &&
            (nested['status']?.toString() == 'ready' ||
                url.toLowerCase().contains('.mp4'))) {
          return url;
        }
      }
    }
    return '';
  }

  /// Server reaction emoji; empty string means none, so a liked post
  /// with no emoji is a plain 👍 like (tapping 👍 then unlikes).
  static String _reactionFromJson(Map<String, dynamic> json) {
    final raw = json['reaction']?.toString() ?? '';
    if (raw.isNotEmpty) return raw;
    final mine = json['myReaction']?.toString() ?? '';
    if (mine.isNotEmpty) return mine;
    return json['liked'] == true ? '👍' : '';
  }

  factory TravelPost.fromServerTrip(Map<String, dynamic> json) {
    final user = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : <String, dynamic>{};
    final tags = json['tags'] is List ? json['tags'] as List : const [];
    final title = json['title']?.toString() ?? 'ခရီးစဉ်';
    final stops = <ItineraryStop>[
      for (final tag in tags)
        if (tag is Map && (tag['name']?.toString().isNotEmpty ?? false))
          ItineraryStop(
            id: tag['id']?.toString() ?? tag['name'].toString(),
            name: tag['name'].toString(),
          ),
    ];
    if (stops.isEmpty && title.isNotEmpty) {
      stops.add(ItineraryStop(id: json['id']?.toString() ?? title, name: title));
    }
    final profile = user['profile'] is Map
        ? Map<String, dynamic>.from(user['profile'] as Map)
        : <String, dynamic>{};
    final sharedBy = json['sharedBy'] is Map
        ? Map<String, dynamic>.from(json['sharedBy'] as Map)
        : <String, dynamic>{};
    final sharedByProfile = sharedBy['profile'] is Map
        ? Map<String, dynamic>.from(sharedBy['profile'] as Map)
        : <String, dynamic>{};
    return TravelPost(
      id: json['id']?.toString() ?? '',
      title: title,
      caption: json['caption']?.toString() ?? '',
      visibility: PostVisibilityUi.fromRaw(json['visibility']?.toString()),
      createdAt:
          DateTime.tryParse(
            json['updatedAt']?.toString() ?? json['createdAt']?.toString() ?? '',
          )?.toLocal() ??
          DateTime.now(),
      mode: TransportMode.fromId(_modeFromApi(json['mode']?.toString())),
      cityName: json['city']?.toString() ?? '',
      routeName: title,
      stops: stops,
      distanceMeters: (json['distanceM'] as num?)?.toDouble() ?? 0,
      durationSec: (json['durationSec'] as num?)?.toInt() ?? 0,
      authorName:
          profile['displayName']?.toString().isNotEmpty == true
          ? profile['displayName'].toString()
          : (user['name']?.toString() ?? 'ခရီးသည်'),
      authorUsername: profile['username']?.toString() ?? '',
      authorId: (user['id']?.toString().isNotEmpty == true)
          ? user['id'].toString()
          : (json['userId']?.toString() ?? ''),
      authorAvatar: profile['avatarUrl']?.toString() ?? '',
      serverTripId: json['id']?.toString(),
      fromServer: true,
      liked: json['liked'] == true,
      likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
      commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
      reaction: _reactionFromJson(json),
      media: [
        for (final item in json['media'] as List? ?? const [])
          if (item is Map) PostMedia.fromJson(Map<String, dynamic>.from(item)),
      ],
      path: PostPathPoint.sample(
        PostPathPoint.parse(json['trackPoints'] ?? json['path']),
        max: 500,
      ),
      clipId: _clipIdFrom(json),
      clipKind: _clipKindFrom(json),
      clipTripId: _clipTripIdFrom(json),
      clipTripVisibility: _clipTripVisibilityFrom(json),
      shareCount: (json['shareCount'] as num?)?.toInt() ?? 0,
      sharedByMe: json['sharedByMe'] == true,
      savedByMe: json['savedByMe'] == true,
      reshareId: json['reshareId']?.toString() ?? '',
      sharedById: sharedBy['id']?.toString() ?? '',
      sharedByName:
          sharedByProfile['displayName']?.toString().isNotEmpty == true
          ? sharedByProfile['displayName'].toString()
          : (sharedBy['name']?.toString() ?? ''),
      sharedByAvatar: sharedByProfile['avatarUrl']?.toString() ?? '',
      shareCaption: json['shareCaption']?.toString() ?? '',
      originalVisibility: json['originalVisibility'] == null
          ? null
          : PostVisibilityUi.fromRaw(json['originalVisibility'].toString()),
      feedType: json['type']?.toString() == 'trip_reshare'
          ? 'trip_reshare'
          : 'trip',
      tripStartedAt: _tripTimeFrom(json, const ['startedAt', 'startAt']),
      tripEndedAt: _tripTimeFrom(json, const ['endedAt', 'finishedAt', 'endAt']),
      blogVideoUrl: blogVideoUrlFrom(json),
    );
  }

  /// Clip identity, tolerant of the shapes the backend may use while
  /// the auto-clip contract settles: flat fields on the item, or a
  /// nested `clip` / `trip` object. A plain trip item has no clip id.
  static Map<String, dynamic> _nested(Map<String, dynamic> json, String key) =>
      json[key] is Map
      ? Map<String, dynamic>.from(json[key] as Map)
      : const {};

  static bool _looksLikeClip(Map<String, dynamic> json) {
    final type = (json['type'] ?? json['kind'] ?? '').toString().toLowerCase();
    return type == 'clip' ||
        type == 'trip_replay' ||
        _clipKindFrom(json) == 'trip_replay';
  }

  static String _clipKindFrom(Map<String, dynamic> json) {
    final clip = _nested(json, 'clip');
    for (final raw in [
      json['clipKind'],
      json['kind'],
      clip['kind'],
      clip['type'],
      json['type'],
    ]) {
      final value = raw?.toString().trim().toLowerCase() ?? '';
      if (value == 'trip_replay' || value == 'trip-replay') {
        return 'trip_replay';
      }
    }
    return '';
  }

  static String _clipIdFrom(Map<String, dynamic> json) {
    if (!_looksLikeClip(json)) return '';
    final clip = _nested(json, 'clip');
    for (final raw in [json['clipId'], clip['id'], json['id']]) {
      final value = raw?.toString() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static String _clipTripIdFrom(Map<String, dynamic> json) {
    if (!_looksLikeClip(json)) return '';
    final clip = _nested(json, 'clip');
    final trip = _nested(json, 'trip');
    for (final raw in [
      json['tripId'],
      clip['tripId'],
      trip['id'],
      json['serverTripId'],
    ]) {
      final value = raw?.toString() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static PostVisibility? _clipTripVisibilityFrom(
    Map<String, dynamic> json,
  ) {
    if (!_looksLikeClip(json)) return null;
    final trip = _nested(json, 'trip');
    final raw = json['tripVisibility'] ?? trip['visibility'];
    if (raw == null || raw.toString().isEmpty) return null;
    return PostVisibilityUi.fromRaw(raw.toString());
  }

  static DateTime? _tripTimeFrom(
    Map<String, dynamic> json,
    List<String> keys,
  ) {
    final trip = _nested(json, 'trip');
    for (final key in keys) {
      final parsed = DateTime.tryParse(
        (json[key] ?? trip[key] ?? '').toString(),
      );
      if (parsed != null) return parsed.toLocal();
    }
    return null;
  }

  /// Parses one item from GET /feed/public|friends?include=place_reviews.
  /// Trip items keep the existing shape; place_review items are mapped onto
  /// TravelPost so the feed can list both. Unknown types are filtered out
  /// by ApiClient before this is called; anything else falls back to trip
  /// parsing.
  factory TravelPost.fromFeedItem(Map<String, dynamic> json) {
    if (json['type']?.toString() == 'place_review') {
      return TravelPost._fromPlaceReviewFeedItem(json);
    }
    if (_looksLikeClip(json)) return TravelPost._fromClipItem(json);
    return TravelPost.fromServerTrip(json);
  }

  /// One auto-created trip-replay Clip (backend: kind `trip_replay`,
  /// referencing its trip). The clip may carry the trip nested under
  /// `trip`, flat trip fields, or only a `tripId` — in the last case
  /// the route/moments are fetched when the replay opens. The post
  /// id is prefixed `clip:` so a clip and its trip post never collide
  /// in feed dedupe or widget keys; the bare ids live in [clipId] and
  /// [clipTripId] / [serverTripId] for API calls.
  factory TravelPost._fromClipItem(Map<String, dynamic> json) {
    final trip = _nested(json, 'trip');
    final clip = _nested(json, 'clip');
    // Trip fields are the base; clip fields (title/caption/author/
    // visibility/likes) override them when present.
    final merged = <String, dynamic>{
      ...trip,
      for (final entry in json.entries)
        if (entry.key != 'trip' && entry.key != 'clip') entry.key: entry.value,
      if ((json['title']?.toString() ?? '').isEmpty &&
          (trip['title']?.toString() ?? '').isNotEmpty)
        'title': trip['title'],
      if (json['visibility'] == null && clip['visibility'] != null)
        'visibility': clip['visibility'],
      if (json['media'] == null && trip['media'] != null)
        'media': trip['media'],
      if (json['trackPoints'] == null && trip['trackPoints'] != null)
        'trackPoints': trip['trackPoints'],
      if (json['user'] == null && trip['user'] != null) 'user': trip['user'],
      if (json['tripId'] == null && trip['id'] != null) 'tripId': trip['id'],
      if (json['tripVisibility'] == null && trip['visibility'] != null)
        'tripVisibility': trip['visibility'],
    };
    final base = TravelPost.fromServerTrip(merged);
    final clipId = base.clipId.isNotEmpty
        ? base.clipId
        : (json['id']?.toString() ?? '');
    final tripId = base.clipTripId.isNotEmpty
        ? base.clipTripId
        : (trip['id']?.toString() ?? '');
    return base.copyWith(
      id: clipId.isEmpty ? base.id : 'clip:$clipId',
      serverTripId: tripId.isEmpty ? base.serverTripId : tripId,
      clipId: clipId,
      clipKind: 'trip_replay',
      clipTripId: tripId,
      feedType: 'clip',
    );
  }

  /// Parses one item from a clips endpoint (`GET /clips` and
  /// friends), whatever wrapper fields it carries.
  factory TravelPost.fromClipJson(Map<String, dynamic> json) =>
      TravelPost._fromClipItem(json);

  factory TravelPost._fromPlaceReviewFeedItem(Map<String, dynamic> json) {
    final placeJson = json['place'] is Map
        ? Map<String, dynamic>.from(json['place'] as Map)
        : <String, dynamic>{};
    final place = placeJson.isEmpty ? null : Pagoda.fromSharedJson(placeJson);
    final reviewId = json['id']?.toString() ?? '';
    final placeId = json['placeId']?.toString().isNotEmpty == true
        ? json['placeId'].toString()
        : (place?.id ?? '');
    final mmName = place?.mmName.trim() ?? '';
    final engName = place?.engName.trim() ?? '';
    final title = mmName.isNotEmpty
        ? mmName
        : (engName.isNotEmpty ? engName : 'နေရာ');
    var media = _mediaFromRaw(json['images']);
    if (media.isEmpty && place != null) {
      media = _mediaFromRaw(place.images);
    }
    final liked = json['likedByMe'] == true;
    return TravelPost(
      // Prefixed so a review id can never collide with a trip id in feed
      // dedupe, widget keys, or stored reactions. The bare review id lives
      // in reviewId for API calls; serverTripId stays null so trip like /
      // comment / edit / delete paths are never used for place posts.
      id: 'place-review:$reviewId',
      title: title,
      caption: json['text']?.toString() ?? '',
      visibility: PostVisibilityUi.fromRaw(place?.visibility),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      mode: TransportMode.car,
      cityId: place?.cityId ?? '',
      stops: [
        ItineraryStop(
          id: placeId,
          name: title,
          latitude: place?.latitude,
          longitude: place?.longitude,
        ),
      ],
      authorName: json['authorName']?.toString().isNotEmpty == true
          ? json['authorName'].toString()
          : 'ခရီးသည်',
      authorId: json['authorId']?.toString() ?? '',
      authorAvatar: json['authorAvatar']?.toString() ?? '',
      fromServer: true,
      liked: liked,
      likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
      commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
      reaction: liked
          ? ((json['reaction']?.toString().isNotEmpty ?? false)
                ? json['reaction'].toString()
                : '👍')
          : '',
      media: media,
      feedType: 'place_review',
      reviewId: reviewId,
      placeId: placeId,
      placeKind: place?.kind.id ?? '',
      rating: (json['rating'] as num?)?.toInt(),
      place: place,
    );
  }

  static String _reviewIdFrom(Map<String, dynamic> json) {
    final stored = json['reviewId']?.toString() ?? '';
    if (stored.isNotEmpty) return stored;
    final id = json['id']?.toString() ?? '';
    const prefix = 'place-review:';
    return id.startsWith(prefix) ? id.substring(prefix.length) : '';
  }

  static List<PostMedia> _mediaFromRaw(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map)
          PostMedia.fromJson(Map<String, dynamic>.from(item))
        else if (item.toString().isNotEmpty)
          PostMedia(url: item.toString()),
    ].where((media) => media.url.isNotEmpty).toList(growable: false);
  }

  final String id;
  final String title;
  final String caption;
  final PostVisibility visibility;
  final DateTime createdAt;
  final TransportMode mode;
  final String cityId;
  final String cityName;
  final String routeId;
  final String routeName;
  final List<ItineraryStop> stops;
  final double distanceMeters;
  final int durationSec;
  final String authorName;
  final String authorUsername;
  final String authorId;
  final String authorAvatar;
  final String? tripLogId;
  final String? serverTripId;
  final bool fromServer;
  final bool liked;
  final int likeCount;
  final int commentCount;
  final String reaction;
  final List<PostMedia> media;
  final List<PostPathPoint> path;

  /// 'trip' for trip posts, 'place_review' for place posts (နေရာပို့စ်)
  /// merged into the feed.
  final String feedType;

  /// Bare place-review id for API calls (place_review only). [id] carries a
  /// 'place-review:' prefix instead, to avoid colliding with trip ids.
  final String reviewId;
  final String placeId;
  final String placeKind;
  final int? rating;

  /// The reviewed place, so the feed card can open its detail page.
  final Pagoda? place;

  /// Auto-clip identity (kind `trip_replay`); empty for plain posts.
  final String clipId;
  final String clipKind;

  /// Server trip this clip replays.
  final String clipTripId;

  /// The trip's own visibility when the clip payload carries it. A
  /// clip must never be more visible than its trip; the feed guard
  /// uses the more restrictive of the two.
  final PostVisibility? clipTripVisibility;

  /// Facebook-style reshare state. A reshare references the original
  /// trip post (no copy): [authorName]/[authorId] stay the original
  /// author (credit), [sharedByName] is who shared it, [visibility]
  /// is the sharer's chosen audience and [originalVisibility] the
  /// original author's, which caps any further reshare.
  final int shareCount;
  final bool sharedByMe;

  /// Bookmarked by me for the Saved Trips screen (server state;
  /// the bookmark references this post, it is never a copy).
  final bool savedByMe;
  final String reshareId;
  final String sharedById;
  final String sharedByName;
  final String sharedByAvatar;
  final String shareCaption;
  final PostVisibility? originalVisibility;
  final DateTime? tripStartedAt;
  final DateTime? tripEndedAt;

  /// Attached ready blog-video MP4 URL (see [blogVideoUrlFrom]).
  final String blogVideoUrl;

  bool get isPlaceReview => feedType == 'place_review';
  bool get isReshare => feedType == 'trip_reshare' || reshareId.isNotEmpty;

  /// The original post's visibility (for a plain post, its own).
  PostVisibility get originalPostVisibility =>
      originalVisibility ?? visibility;

  /// Audiences this post may be reshared to. Private posts cannot be
  /// reshared; friends-only posts cannot be widened to public.
  List<PostVisibility> get allowedShareVisibilities =>
      switch (originalPostVisibility) {
        PostVisibility.public => const [
          PostVisibility.public,
          PostVisibility.friends,
          PostVisibility.private,
        ],
        PostVisibility.friends => const [
          PostVisibility.friends,
          PostVisibility.private,
        ],
        PostVisibility.private => const [],
      };

  bool get canReshare =>
      fromServer &&
      !isPlaceReview &&
      (serverTripId?.isNotEmpty ?? false) &&
      allowedShareVisibilities.isNotEmpty;

  /// Any finished server trip post can be bookmarked — a friend's
  /// shared post and my own post alike, private own posts included.
  bool get canSave =>
      fromServer &&
      !isPlaceReview &&
      (serverTripId?.isNotEmpty ?? false);
  bool get isTripReplayClip =>
      clipKind == 'trip_replay' || feedType == 'clip';

  /// Most restrictive of clip and trip visibility.
  PostVisibility get effectiveVisibility {
    final trip = clipTripVisibility;
    if (trip == null) return visibility;
    int rank(PostVisibility value) => switch (value) {
      PostVisibility.private => 0,
      PostVisibility.friends => 1,
      PostVisibility.public => 2,
    };
    return rank(trip) < rank(visibility) ? trip : visibility;
  }
  PlaceKind get placeKindValue =>
      PlaceKind.fromId(placeKind.isNotEmpty ? placeKind : place?.kind.id);
  bool get isPublic => visibility == PostVisibility.public;
  bool get isFriends => visibility == PostVisibility.friends;
  bool get hasRouteMap => displayPath.isNotEmpty;
  String get engagementId =>
      (serverTripId != null && serverTripId!.isNotEmpty) ? serverTripId! : id;
  bool get needsSync =>
      !fromServer && (serverTripId == null || serverTripId!.isEmpty);
  Duration get duration => Duration(seconds: durationSec < 0 ? 0 : durationSec);

  List<PostPathPoint> get displayPath {
    if (path.isNotEmpty) return path;
    return [
      for (final stop in stops)
        if (stop.hasLocation)
          PostPathPoint(latitude: stop.latitude!, longitude: stop.longitude!),
    ];
  }

  String get apiMode => mode.apiValue;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'caption': caption,
    'visibility': visibility.name,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'mode': mode.id,
    'cityId': cityId,
    'cityName': cityName,
    'routeId': routeId,
    'routeName': routeName,
    'stops': [for (final stop in stops) stop.toJson()],
    'distanceMeters': distanceMeters,
    'durationSec': durationSec,
    'authorName': authorName,
    'authorUsername': authorUsername,
    'authorId': authorId,
    'authorAvatar': authorAvatar,
    'liked': liked,
    'likeCount': likeCount,
    'commentCount': commentCount,
    'reaction': reaction,
    'tripLogId': tripLogId,
    'serverTripId': serverTripId,
    'fromServer': fromServer,
    'media': [for (final item in media) item.toJson()],
    'path': [for (final point in path) point.toJson()],
    'feedType': feedType,
    'reviewId': reviewId,
    'placeId': placeId,
    'placeKind': placeKind,
    'rating': rating,
    'place': place?.toLocalJson(),
    'clipId': clipId,
    'clipKind': clipKind,
    'clipTripId': clipTripId,
    'clipTripVisibility': clipTripVisibility?.name,
    'shareCount': shareCount,
    'sharedByMe': sharedByMe,
    'savedByMe': savedByMe,
    'reshareId': reshareId,
    'sharedById': sharedById,
    'sharedByName': sharedByName,
    'sharedByAvatar': sharedByAvatar,
    'shareCaption': shareCaption,
    'originalVisibility': originalVisibility?.name,
    'tripStartedAt': tripStartedAt?.toUtc().toIso8601String(),
    'tripEndedAt': tripEndedAt?.toUtc().toIso8601String(),
    'blogVideoUrl': blogVideoUrl,
  };

  bool ownedBy(String userId, {String name = ''}) {
    if (userId.isNotEmpty && authorId.isNotEmpty && authorId == userId) {
      return true;
    }
    if (!fromServer) return authorId.isEmpty || authorId == userId;
    if (authorId.isEmpty &&
        name.isNotEmpty &&
        authorName.isNotEmpty &&
        authorName == name) {
      return true;
    }
    return false;
  }

  TravelPost copyWith({
    String? id,
    String? title,
    PostVisibility? visibility,
    String? caption,
    String? serverTripId,
    String? authorName,
    String? authorUsername,
    String? authorId,
    bool? liked,
    int? likeCount,
    int? commentCount,
    String? reaction,
    List<PostMedia>? media,
    List<PostPathPoint>? path,
    bool? fromServer,
    String? clipId,
    String? clipKind,
    String? clipTripId,
    String? feedType,
    int? shareCount,
    bool? sharedByMe,
    bool? savedByMe,
    String? blogVideoUrl,
  }) => TravelPost(
    id: id ?? this.id,
    title: title ?? this.title,
    caption: caption ?? this.caption,
    visibility: visibility ?? this.visibility,
    createdAt: createdAt,
    mode: mode,
    cityId: cityId,
    cityName: cityName,
    routeId: routeId,
    routeName: routeName,
    stops: stops,
    distanceMeters: distanceMeters,
    durationSec: durationSec,
    authorName: authorName ?? this.authorName,
    authorUsername: authorUsername ?? this.authorUsername,
    authorId: authorId ?? this.authorId,
    authorAvatar: authorAvatar,
    tripLogId: tripLogId,
    serverTripId: serverTripId ?? this.serverTripId,
    fromServer: fromServer ?? this.fromServer,
    liked: liked ?? this.liked,
    likeCount: likeCount ?? this.likeCount,
    commentCount: commentCount ?? this.commentCount,
    reaction: reaction ?? this.reaction,
    media: media ?? this.media,
    path: path ?? this.path,
    feedType: feedType ?? this.feedType,
    reviewId: reviewId,
    placeId: placeId,
    placeKind: placeKind,
    rating: rating,
    place: place,
    clipId: clipId ?? this.clipId,
    clipKind: clipKind ?? this.clipKind,
    clipTripId: clipTripId ?? this.clipTripId,
    clipTripVisibility: clipTripVisibility,
    shareCount: shareCount ?? this.shareCount,
    sharedByMe: sharedByMe ?? this.sharedByMe,
    savedByMe: savedByMe ?? this.savedByMe,
    reshareId: reshareId,
    sharedById: sharedById,
    sharedByName: sharedByName,
    sharedByAvatar: sharedByAvatar,
    shareCaption: shareCaption,
    originalVisibility: originalVisibility,
    tripStartedAt: tripStartedAt,
    tripEndedAt: tripEndedAt,
    blogVideoUrl: blogVideoUrl ?? this.blogVideoUrl,
  );

  static String _modeFromApi(String? raw) =>
      TransportMode.fromApiValue(raw).id;
}
