import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';

Map<String, dynamic> tripItem({
  String visibility = 'FRIENDS',
  bool savedByMe = false,
}) => {
  'type': 'trip',
  'id': 'trip-1',
  'title': 'Bagan trip',
  'caption': '',
  'visibility': visibility,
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
  'likeCount': 0,
  'commentCount': 0,
  'savedByMe': savedByMe,
};

void main() {
  test('friend shared post can be bookmarked', () {
    final post = TravelPost.fromFeedItem(tripItem());
    expect(post.canSave, isTrue);
    expect(post.savedByMe, isFalse);
  });

  test('own private post can be bookmarked too', () {
    final post = TravelPost.fromServerTrip(
      tripItem(visibility: 'PRIVATE', savedByMe: true),
    );
    expect(post.canSave, isTrue);
    expect(post.savedByMe, isTrue);
    // Private still cannot be reshared — saving is not sharing.
    expect(post.canReshare, isFalse);
  });

  test('saved state round-trips through local json and copyWith', () {
    final post = TravelPost.fromServerTrip(tripItem(savedByMe: true));
    final restored = TravelPost.fromJson(post.toJson());
    expect(restored.savedByMe, isTrue);
    expect(post.copyWith(savedByMe: false).savedByMe, isFalse);
  });

  test('local-only post cannot be bookmarked', () {
    final post = TravelPost.fromJson({
      'id': 'local-1',
      'title': 'Local',
      'visibility': 'private',
      'createdAt': '2026-12-29T01:00:00.000Z',
      'mode': 'walk',
    });
    expect(post.canSave, isFalse);
  });

  test('401 is unauthorized with a Burmese login prompt, not raw text', () {
    final error = ApiException(
      ApiClient.sessionExpiredMessage,
      statusCode: 401,
      code: 'SESSION_EXPIRED',
    );
    expect(error.isUnauthorized, isTrue);
    expect(error.message, isNot(contains('Unauthorized')));
    expect(ApiException('x', statusCode: 500).isUnauthorized, isFalse);
  });
}
