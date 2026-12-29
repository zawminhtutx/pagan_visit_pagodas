import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';

Map<String, dynamic> reshareItem({
  String visibility = 'FRIENDS',
  String originalVisibility = 'FRIENDS',
}) => {
  'type': 'trip_reshare',
  'id': 'trip-1',
  'reshareId': 'share-1',
  'title': 'Bagan trip',
  'caption': 'original caption',
  'visibility': visibility,
  'originalVisibility': originalVisibility,
  'shareCaption': 'ကြည့်သင့်တယ်',
  'shareCount': 3,
  'sharedByMe': false,
  'sharedBy': {
    'id': 'sharer-1',
    'name': 'Sharer',
    'profile': {'displayName': 'Sharer D', 'avatarUrl': ''},
  },
  'user': {
    'id': 'author-1',
    'name': 'Author',
    'profile': {'displayName': 'Author D', 'avatarUrl': ''},
  },
  'userId': 'author-1',
  'mode': 'CAR',
  'status': 'COMPLETED',
  'updatedAt': '2026-12-29T01:00:00.000Z',
  'createdAt': '2026-12-28T01:00:00.000Z',
  'media': const [],
  'trackPoints': const [],
  'tags': const [],
  'liked': false,
  'likeCount': 1,
  'commentCount': 2,
};

void main() {
  test('reshare item keeps original author credit and sharer', () {
    final post = TravelPost.fromFeedItem(reshareItem());
    expect(post.isReshare, isTrue);
    expect(post.authorId, 'author-1');
    expect(post.authorName, 'Author D');
    expect(post.sharedById, 'sharer-1');
    expect(post.sharedByName, 'Sharer D');
    expect(post.shareCaption, 'ကြည့်သင့်တယ်');
    expect(post.shareCount, 3);
    expect(post.serverTripId, 'trip-1');
  });

  test('friends-only original cannot be reshared to public', () {
    final post = TravelPost.fromFeedItem(reshareItem());
    expect(post.allowedShareVisibilities, [
      PostVisibility.friends,
      PostVisibility.private,
    ]);
    expect(post.canReshare, isTrue);
  });

  test('public original can be reshared to any audience', () {
    final post = TravelPost.fromFeedItem(
      reshareItem(visibility: 'PUBLIC', originalVisibility: 'PUBLIC'),
    );
    expect(post.allowedShareVisibilities, contains(PostVisibility.public));
  });

  test('private post cannot be reshared', () {
    final post = TravelPost.fromServerTrip({
      ...reshareItem(visibility: 'PRIVATE', originalVisibility: 'PRIVATE'),
      'type': 'trip',
    });
    expect(post.allowedShareVisibilities, isEmpty);
    expect(post.canReshare, isFalse);
  });
}
