import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';

class SocialUser {
  const SocialUser({
    required this.id,
    this.name = '',
    this.email = '',
    this.username = '',
    this.avatarUrl = '',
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
          : (json['name']?.toString() ?? ''),
      email: json['email']?.toString() ?? '',
      username: profile['username']?.toString() ?? '',
      avatarUrl: profile['avatarUrl']?.toString() ?? '',
    );
  }

  final String id;
  final String name;
  final String email;
  final String username;
  final String avatarUrl;

  String get displayName => name.isNotEmpty ? name : (username.isNotEmpty ? username : email);
  String get initial => displayName.isEmpty ? 'ခ' : displayName.characters.first;
}

class FriendRequest {
  const FriendRequest({required this.id, required this.from});

  factory FriendRequest.fromJson(Map<String, dynamic> json) => FriendRequest(
    id: json['id']?.toString() ?? '',
    from: SocialUser.fromJson(
      json['requester'] is Map
          ? Map<String, dynamic>.from(json['requester'] as Map)
          : json,
    ),
  );

  final String id;
  final SocialUser from;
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
