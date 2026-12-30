import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('attached blog video url is read from flat and nested shapes', () {
    expect(
      TravelPost.blogVideoUrlFrom({'blogVideoUrl': 'https://x/v.mp4'}),
      'https://x/v.mp4',
    );
    expect(
      TravelPost.blogVideoUrlFrom({
        'latestVideoJob': {'status': 'ready', 'videoUrl': 'https://x/a.mp4'},
      }),
      'https://x/a.mp4',
    );
    expect(
      TravelPost.blogVideoUrlFrom({
        'trip': {'videoUrl': '/uploads/v.mp4'},
      }),
      '/uploads/v.mp4',
    );
    expect(TravelPost.blogVideoUrlFrom({'title': 'Bagan'}), '');
    // A nested non-video link is not mistaken for the render.
    expect(
      TravelPost.blogVideoUrlFrom({
        'blogVideo': {'url': 'https://x/page'},
      }),
      '',
    );
  });

  test('server trip payload carries the attached video onto the post', () {
    final post = TravelPost.fromServerTrip({
      'id': 'trip1',
      'title': 'Bagan',
      'visibility': 'public',
      'blogVideoUrl': 'https://x/v.mp4',
    });
    expect(post.blogVideoUrl, 'https://x/v.mp4');
    expect(post.toJson()['blogVideoUrl'], 'https://x/v.mp4');
    expect(
      TravelPost.fromJson(post.toJson()).blogVideoUrl,
      'https://x/v.mp4',
    );
  });
}
