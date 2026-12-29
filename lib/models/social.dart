import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';

/// How the signed-in user relates to another user, as reported by
/// search / contact suggestions. Drives the Add Friend / Requested /
/// Accept button state without extra requests.
enum FriendRelationship { none, friends, pendingOutgoing, pendingIncoming }

FriendRelationship friendRelationshipFromRaw(String? raw) => switch (raw) {
  'friends' => FriendRelationship.friends,
  'pending_outgoing' => FriendRelationship.pendingOutgoing,
  'pending_incoming' => FriendRelationship.pendingIncoming,
  _ => FriendRelationship.none,
};

class SocialUser {
  const SocialUser({
    required this.id,
    this.name = '',
    this.email = '',
    this.username = '',
    this.avatarUrl = '',
    this.relationship = FriendRelationship.none,
    this.requestId = '',
  });

  factory SocialUser.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] is Map
        ? Map<String, dynamic>.from(json['profile'] as Map)
        : json;
    return SocialUser(
      id: json['id']?.toString() ?? '',
      name:
          profile['displayName']?.toString().isNotEmpty == true
          ? profile['displayName'].toString()
          : (json['displayName']?.toString().isNotEmpty == true
                ? json['displayName'].toString()
                : (json['name']?.toString() ?? '')),
      // Discovery endpoints no longer return other users' emails; this
      // stays only for payloads that legitimately carry our own.
      email: json['email']?.toString() ?? '',
      username:
          profile['username']?.toString() ?? json['username']?.toString() ?? '',
      avatarUrl:
          profile['avatarUrl']?.toString() ??
          json['avatarUrl']?.toString() ??
          '',
      relationship: friendRelationshipFromRaw(
        json['relationship']?.toString(),
      ),
      requestId: json['requestId']?.toString() ?? '',
    );
  }

  final String id;
  final String name;
  final String email;
  final String username;
  final String avatarUrl;
  final FriendRelationship relationship;
  final String requestId;

  String get displayName =>
      name.isNotEmpty ? name : (username.isNotEmpty ? username : 'ခရီးသည်');
  String get handle => username.isEmpty ? '' : '@$username';
  String get initial =>
      displayName.isEmpty ? 'ခ' : displayName.characters.first;

  SocialUser copyWith({
    FriendRelationship? relationship,
    String? requestId,
  }) => SocialUser(
    id: id,
    name: name,
    email: email,
    username: username,
    avatarUrl: avatarUrl,
    relationship: relationship ?? this.relationship,
    requestId: requestId ?? this.requestId,
  );
}

class FriendRequest {
  const FriendRequest({required this.id, required this.from, this.to});

  factory FriendRequest.fromJson(Map<String, dynamic> json) {
    SocialUser? userOf(String key) => json[key] is Map
        ? SocialUser.fromJson(Map<String, dynamic>.from(json[key] as Map))
        : null;
    return FriendRequest(
      id: json['id']?.toString() ?? '',
      from:
          userOf('requester') ??
          userOf('from') ??
          userOf('sender') ??
          userOf('fromUser') ??
          const SocialUser(id: ''),
      to:
          userOf('addressee') ??
          userOf('to') ??
          userOf('receiver') ??
          userOf('toUser'),
    );
  }

  final String id;

  /// Who sent it (for incoming requests; empty for sent ones).
  final SocialUser from;

  /// Who it was sent to (for sent requests).
  final SocialUser? to;
}

class Friendship {
  const Friendship({
    required this.id,
    required this.peer,
  });

  factory Friendship.fromJson(
    Map<String, dynamic> json, {
    String myId = '',
    String myEmail = '',
  }) {
    // The peer may arrive under several keys depending on the
    // endpoint/version; a flat user object is also accepted. Without
    // this, an accepted friend could render as an empty/unknown row
    // and look like accepting never added them.
    for (final key in ['peer', 'friend', 'user', 'otherUser', 'peerUser']) {
      if (json[key] is Map) {
        return Friendship(
          id: json['id']?.toString() ?? '',
          peer: SocialUser.fromJson(
            Map<String, dynamic>.from(json[key] as Map),
          ),
        );
      }
    }
    if (json['requester'] is! Map && json['addressee'] is! Map) {
      // Flat user shape: {id, displayName, username, avatarUrl}.
      final flat = SocialUser.fromJson(json);
      if (flat.name.isNotEmpty || flat.username.isNotEmpty) {
        return Friendship(id: flat.id, peer: flat);
      }
    }
    final requester = json['requester'] is Map
        ? SocialUser.fromJson(Map<String, dynamic>.from(json['requester'] as Map))
        : const SocialUser(id: '');
    final addressee = json['addressee'] is Map
        ? SocialUser.fromJson(Map<String, dynamic>.from(json['addressee'] as Map))
        : const SocialUser(id: '');
    final mine =
        requester.id == myId ||
        (myEmail.isNotEmpty && requester.email == myEmail);
    return Friendship(
      id: json['id']?.toString() ?? '',
      peer: mine ? addressee : requester,
    );
  }

  final String id;
  final SocialUser peer;
}

class TripComment {
  const TripComment({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.author,
  });

  factory TripComment.fromJson(Map<String, dynamic> json) => TripComment(
    id: json['id']?.toString() ?? '',
    text: json['text']?.toString() ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
        DateTime.now(),
    author: SocialUser.fromJson(
      json['user'] is Map
          ? Map<String, dynamic>.from(json['user'] as Map)
          : json,
    ),
  );

  final String id;
  final String text;
  final DateTime createdAt;
  final SocialUser author;
}

class StoryItem {
  const StoryItem({
    required this.id,
    required this.user,
    required this.mediaUrl,
    required this.createdAt,
    required this.expiresAt,
    this.caption = '',
    this.isVideo = false,
    this.seen = false,
    this.mine = false,
    this.visibility = PostVisibility.friends,
  });

  factory StoryItem.fromJson(Map<String, dynamic> json) {
    return StoryItem(
      id: json['id']?.toString() ?? '',
      user: json['user'] is Map
          ? SocialUser.fromJson(Map<String, dynamic>.from(json['user'] as Map))
          : const SocialUser(id: ''),
      mediaUrl: json['mediaUrl']?.toString() ?? '',
      caption: json['caption']?.toString() ?? '',
      isVideo: json['type']?.toString().toUpperCase() == 'VIDEO',
      seen: json['seen'] == true,
      mine: json['mine'] == true,
      visibility: PostVisibilityUi.fromRaw(json['visibility']?.toString()),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      expiresAt:
          DateTime.tryParse(json['expiresAt']?.toString() ?? '')?.toLocal() ??
          DateTime.now().add(const Duration(hours: 24)),
    );
  }

  final String id;
  final SocialUser user;
  final String mediaUrl;
  final String caption;
  final bool isVideo;
  final bool seen;
  final bool mine;
  final PostVisibility visibility;
  final DateTime createdAt;
  final DateTime expiresAt;

  /// Stories live 24h; after that the server purges the row and
  /// deletes the media, so a cached copy can neither autoplay
  /// nor open. Callers must drop expired items instead of
  /// showing dead covers.
  bool get isExpired => !expiresAt.isAfter(DateTime.now());
  bool get isPlayable => !isExpired && mediaUrl.isNotEmpty;
}

class LiveSharePoint {
  const LiveSharePoint({
    required this.sessionId,
    required this.user,
    required this.title,
    this.latitude,
    this.longitude,
    this.updatedAt,
    this.tripId = '',
    this.publicShare = true,
  });

  factory LiveSharePoint.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map
        ? SocialUser.fromJson(Map<String, dynamic>.from(json['user'] as Map))
        : const SocialUser(id: '');
    final trip = json['trip'] is Map
        ? Map<String, dynamic>.from(json['trip'] as Map)
        : <String, dynamic>{};
    return LiveSharePoint(
      sessionId: json['id']?.toString() ?? '',
      user: user,
      title: trip['title']?.toString() ?? 'ခရီးစဉ်',
      latitude: (json['lastLatitude'] as num?)?.toDouble(),
      longitude: (json['lastLongitude'] as num?)?.toDouble(),
      updatedAt: DateTime.tryParse(json['lastUpdatedAt']?.toString() ?? '')?.toLocal(),
      tripId: trip['id']?.toString() ?? json['tripId']?.toString() ?? '',
      publicShare: trip['visibility']?.toString() != 'FRIENDS',
    );
  }

  final String sessionId;
  final SocialUser user;
  final String title;
  final double? latitude;
  final double? longitude;
  final DateTime? updatedAt;
  final String tripId;
  final bool publicShare;

  LatLng? get point => latitude != null && longitude != null
      ? LatLng(latitude!, longitude!)
      : null;
}
