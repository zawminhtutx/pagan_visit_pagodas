import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/push_payload.dart';

void main() {
  group('PushPayload.fromData', () {
    test('friend request routes to friends (accept/decline there)', () {
      final payload = PushPayload.fromData({
        'type': 'FRIEND_REQUEST',
        'requestId': 'req-1',
        'userId': 'user-2',
        'notificationId': 'n-1',
      });
      expect(payload.route, PushRouteKind.friends);
      expect(payload.requestId, 'req-1');
      expect(payload.isFriendRequest, isTrue);
    });

    test('friend accepted routes to friends list', () {
      final payload = PushPayload.fromData({
        'type': 'FRIEND_ACCEPTED',
        'userId': 'user-2',
      });
      expect(payload.route, PushRouteKind.friends);
    });

    test('shared place routes to place detail', () {
      final payload = PushPayload.fromData({
        'type': 'FRIEND_SHARED_PLACE',
        'placeId': 'place-9',
      });
      expect(payload.route, PushRouteKind.place);
      expect(payload.placeId, 'place-9');
    });

    test('like/comment opens the post, unknown lands on notifications', () {
      expect(
        PushPayload.fromData({'type': 'TRIP_COMMENTED', 'tripId': 't-1'}).route,
        PushRouteKind.post,
      );
      expect(
        PushPayload.fromData({'type': 'TRIP_LIKED', 'postId': 't-2'}).route,
        PushRouteKind.post,
      );
      expect(
        PushPayload.fromData({'type': 'SOMETHING_NEW'}).route,
        PushRouteKind.notifications,
      );
      expect(PushPayload.fromData({}).route, PushRouteKind.notifications);
    });

    test('title/body fall back to data payload, ids accept aliases', () {
      final payload = PushPayload.fromData({
        'type': 'friend_shared_place',
        'sharedPlaceId': 'place-3',
        'title': 'Aung shared a place',
        'message': 'Bagan',
      });
      expect(payload.type, 'FRIEND_SHARED_PLACE');
      expect(payload.placeId, 'place-3');
      expect(payload.title, 'Aung shared a place');
      expect(payload.body, 'Bagan');
      expect(payload.route, PushRouteKind.place);
    });
  });
}
