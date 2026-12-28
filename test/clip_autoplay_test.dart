import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/video/videos_page.dart';

TravelPost post(List<PostMedia> media) => TravelPost(
  id: 'p1',
  title: 'Bagan',
  visibility: PostVisibility.public,
  createdAt: DateTime(2026, 12, 28),
  mode: TransportMode.bicycle,
  media: media,
);

void main() {
  group('clip autoplay media selection', () {
    test('picks the first user video for autoplay', () {
      final item = post(const [
        PostMedia(url: 'https://example.com/a.jpg'),
        PostMedia(url: 'https://example.com/a.mp4', isVideo: true),
        PostMedia(url: 'https://example.com/b.mp4', isVideo: true),
      ]);
      expect(clipVideoUrl(item), 'https://example.com/a.mp4');
      expect(clipPosterUrl(item), 'https://example.com/a.jpg');
    });

    test('photo-only clip has no autoplay video', () {
      final item = post(const [PostMedia(url: 'https://example.com/a.jpg')]);
      expect(clipVideoUrl(item), isNull);
    });

    test('empty video url never autoplays', () {
      final item = post(const [PostMedia(url: '  ', isVideo: true)]);
      expect(clipVideoUrl(item), isNull);
      expect(clipPosterUrl(item), '');
    });
  });
}
