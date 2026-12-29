import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/routes/routes_page.dart';
import 'package:flutter_test/flutter_test.dart';

TravelPost post(String id, String author, DateTime at, {String feedType = 'trip'}) =>
    TravelPost(
      id: id,
      title: id,
      visibility: PostVisibility.public,
      createdAt: at,
      mode: TransportMode.walk,
      authorId: author,
      fromServer: true,
      feedType: feedType,
    );

void main() {
  test('own shared trip posts only, newest first', () {
    final posts = [
      post('old', 'me', DateTime(2026, 12, 27)),
      post('other', 'someone', DateTime(2026, 12, 29)),
      post('new', 'me', DateTime(2026, 12, 28)),
      post('review', 'me', DateTime(2026, 12, 29), feedType: 'place_review'),
    ];
    expect(
      ownSharedTripPosts(posts, userId: 'me').map((p) => p.id),
      ['new', 'old'],
    );
  });
}
