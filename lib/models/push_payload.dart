/// Parsed FCM data payload (push အသိပေးချက်). Pure Dart — no Firebase
/// types — so routing rules are unit-testable and the backend contract
/// lives in one place.
///
/// Backend data payload (all values are strings in FCM data):
/// `{type, notificationId, placeId, tripId, userId, requestId}` plus the
/// usual notification title/body. Unknown types fall back to the
/// in-app notifications list, which is always a safe landing screen.
/// Like/comment payloads carry tripId/postId and open the post.
enum PushRouteKind {
  /// In-app notifications list (default / trip activity: there is no
  /// server-trip detail screen to deep-link to yet).
  notifications,

  /// A shared place detail screen (needs [PushPayload.placeId]).
  place,

  /// Friends screen, where incoming requests can be accepted/declined
  /// and the friend list is shown.
  friends,

  /// The trip post itself (like/comment notices, needs tripId).
  post,
}

class PushPayload {
  const PushPayload({
    this.type = '',
    this.notificationId = '',
    this.placeId = '',
    this.tripId = '',
    this.userId = '',
    this.requestId = '',
    this.title = '',
    this.body = '',
  });

  factory PushPayload.fromData(
    Map<String, dynamic> data, {
    String title = '',
    String body = '',
  }) {
    String pick(List<String> keys) {
      for (final key in keys) {
        final value = data[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    return PushPayload(
      type: pick(['type']).toUpperCase(),
      notificationId: pick(['notificationId', 'notification_id']),
      placeId: pick(['placeId', 'sharedPlaceId', 'place_id']),
      tripId: pick(['tripId', 'postId', 'clipId', 'trip_id']),
      userId: pick(['userId', 'actorId', 'fromUserId', 'senderId']),
      requestId: pick(['requestId', 'friendRequestId', 'request_id']),
      title: title.isNotEmpty ? title : pick(['title']),
      body: body.isNotEmpty ? body : pick(['body', 'message']),
    );
  }

  final String type;
  final String notificationId;
  final String placeId;
  final String tripId;
  final String userId;
  final String requestId;
  final String title;
  final String body;

  bool get isFriendRequest =>
      type.contains('FRIEND_REQUEST') ||
      (type.contains('FRIEND') && requestId.isNotEmpty);

  bool get isFriendEvent =>
      isFriendRequest || type == 'FRIEND_ACCEPTED' || type == 'FRIEND_ADDED';

  PushRouteKind get route {
    if (isFriendEvent) return PushRouteKind.friends;
    if (placeId.isNotEmpty &&
        (type.isEmpty ||
            type.contains('PLACE') ||
            type.contains('SHARED'))) {
      return PushRouteKind.place;
    }
    // Like/comment on a post opens that post (Facebook style).
    if (tripId.isNotEmpty &&
        (type.contains('LIKE') ||
            type.contains('COMMENT') ||
            type.contains('TRIP') ||
            type.contains('POST'))) {
      return PushRouteKind.post;
    }
    return PushRouteKind.notifications;
  }
}
