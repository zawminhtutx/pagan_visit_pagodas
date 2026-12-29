import 'package:bagan_pilgrimage/models/pagoda.dart';

/// In-app notification (အသိပေးချက်). Friend-share notices carry the shared
/// [place] payload so the list can render and deep-link without refetching.
/// Like/comment notices carry [tripId]/[postId] so tapping opens the post.
/// Friend-request notices carry the live [friendRequestStatus]: Accept /
/// Decline show only while `pending`; once `accepted` the notice reads
/// "you are now friends" with no request actions (Facebook style).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.message,
    required this.createdAt,
    this.actorId = '',
    this.actorName = '',
    this.actorAvatar = '',
    this.placeId = '',
    this.place,
    this.tripId = '',
    this.friendRequestId = '',
    this.friendRequestStatus = '',
    this.isRead = false,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final placeJson = json['place'];
    final tripId = (json['tripId'] ?? json['postId'])?.toString() ?? '';
    return AppNotification(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      actorId: json['actorId']?.toString() ?? '',
      actorName: json['actorName']?.toString() ?? '',
      actorAvatar: json['actorAvatar']?.toString() ?? '',
      placeId: json['placeId']?.toString() ?? '',
      place: placeJson is Map
          ? Pagoda.fromSharedJson(Map<String, dynamic>.from(placeJson))
          : null,
      tripId: tripId,
      friendRequestId:
          (json['friendRequestId'] ?? json['requestId'])?.toString() ?? '',
      friendRequestStatus: json['friendRequestStatus']?.toString() ?? '',
      isRead: json['isRead'] == true || json['readAt'] != null,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }

  final String id;
  final String type;
  final String message;
  final String actorId;
  final String actorName;
  final String actorAvatar;
  final String placeId;
  final Pagoda? place;

  /// Server trip/post this notice is about (like/comment deep link).
  final String tripId;
  String get postId => tripId;

  final String friendRequestId;

  /// pending | accepted | declined | '' (unknown / not a friend notice).
  final String friendRequestStatus;
  final bool isRead;
  final DateTime createdAt;

  bool get isFriendSharedPlace => type == 'FRIEND_SHARED_PLACE';
  bool get isFriendRequest => type == 'FRIEND_REQUEST';
  bool get isNowFriends =>
      type == 'FRIEND_ACCEPTED' ||
      type == 'FRIEND_ADDED' ||
      (isFriendRequest && friendRequestStatus == 'accepted');

  /// Request actions show only for a still-pending incoming request.
  bool get showFriendRequestActions =>
      isFriendRequest &&
      friendRequestStatus == 'pending' &&
      friendRequestId.isNotEmpty;

  /// Facebook-style text naming the actor. Also rewrites legacy
  /// "Someone liked/commented…" rows from older backends.
  String get displayMessage {
    final name = actorName.trim();
    if (isNowFriends && name.isNotEmpty) {
      return '$name နဲ့ သူငယ်ချင်း ဖြစ်သွားပါပြီ';
    }
    if (name.isNotEmpty) {
      switch (type) {
        case 'TRIP_LIKED':
          return '$name က သင့်ခရီးစဉ် post ကို ကြိုက်နှစ်သက်ထားပါတယ်';
        case 'TRIP_RESHARED':
          return '$name က သင့်ခရီးစဉ် post ကို မျှဝေထားပါတယ်';
        case 'TRIP_COMMENTED':
          return '$name က သင့်ခရီးစဉ် post မှာ မှတ်ချက်ပေးထားပါတယ်';
        case 'FRIEND_REQUEST':
          return '$name က သူငယ်ချင်း တောင်းဆိုထားပါတယ်';
      }
    }
    return message;
  }

  AppNotification copyWith({
    bool? isRead,
    String? message,
    String? friendRequestStatus,
  }) => AppNotification(
    id: id,
    type: type,
    message: message ?? this.message,
    createdAt: createdAt,
    actorId: actorId,
    actorName: actorName,
    actorAvatar: actorAvatar,
    placeId: placeId,
    place: place,
    tripId: tripId,
    friendRequestId: friendRequestId,
    friendRequestStatus: friendRequestStatus ?? this.friendRequestStatus,
    isRead: isRead ?? this.isRead,
  );
}
