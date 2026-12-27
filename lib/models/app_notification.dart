import 'package:bagan_pilgrimage/models/pagoda.dart';

/// In-app notification (အသိပေးချက်). Friend-share notices carry the shared
/// [place] payload so the list can render and deep-link without refetching.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.message,
    required this.createdAt,
    this.actorName = '',
    this.actorAvatar = '',
    this.placeId = '',
    this.place,
    this.isRead = false,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final placeJson = json['place'];
    return AppNotification(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      actorName: json['actorName']?.toString() ?? '',
      actorAvatar: json['actorAvatar']?.toString() ?? '',
      placeId: json['placeId']?.toString() ?? '',
      place: placeJson is Map
          ? Pagoda.fromSharedJson(Map<String, dynamic>.from(placeJson))
          : null,
      isRead: json['isRead'] == true || json['readAt'] != null,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }

  final String id;
  final String type;
  final String message;
  final String actorName;
  final String actorAvatar;
  final String placeId;
  final Pagoda? place;
  final bool isRead;
  final DateTime createdAt;

  bool get isFriendSharedPlace => type == 'FRIEND_SHARED_PLACE';

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    type: type,
    message: message,
    createdAt: createdAt,
    actorName: actorName,
    actorAvatar: actorAvatar,
    placeId: placeId,
    place: place,
    isRead: isRead ?? this.isRead,
  );
}
