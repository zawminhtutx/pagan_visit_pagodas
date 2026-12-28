import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/app_notification.dart';

void main() {
  test('like/comment displayMessage names actor, never Someone', () {
    final liked = AppNotification.fromJson({
      'id': 'n1',
      'type': 'TRIP_LIKED',
      'message': 'Someone liked your trip',
      'actorName': 'Aung',
      'tripId': 'trip-1',
      'createdAt': '2026-12-28T00:00:00Z',
    });
    expect(liked.displayMessage, startsWith('Aung '));
    expect(liked.displayMessage, isNot(contains('Someone')));
    expect(liked.postId, 'trip-1');

    final commented = AppNotification.fromJson({
      'id': 'n2',
      'type': 'TRIP_COMMENTED',
      'message': 'Someone commented on your trip',
      'actorName': 'Su',
      'postId': 'trip-2',
      'createdAt': '2026-12-28T00:00:00Z',
    });
    expect(commented.displayMessage, startsWith('Su '));
    expect(commented.tripId, 'trip-2');
  });

  test('friend request actions only while pending; accepted = now friends', () {
    final pending = AppNotification.fromJson({
      'id': 'n3',
      'type': 'FRIEND_REQUEST',
      'message': 'You have a new friend request',
      'actorName': 'Aung',
      'friendRequestId': 'req-1',
      'friendRequestStatus': 'pending',
      'createdAt': '2026-12-28T00:00:00Z',
    });
    expect(pending.showFriendRequestActions, isTrue);
    expect(pending.displayMessage, startsWith('Aung '));

    final accepted = pending.copyWith(friendRequestStatus: 'accepted');
    expect(accepted.showFriendRequestActions, isFalse);
    expect(accepted.isNowFriends, isTrue);
    expect(accepted.displayMessage, contains('သူငယ်ချင်း ဖြစ်သွားပါပြီ'));
  });
}
