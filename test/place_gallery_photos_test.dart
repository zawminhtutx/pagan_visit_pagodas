import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/place_photo.dart';
import 'package:bagan_pilgrimage/models/recommended_place.dart';

void main() {
  group('PlacePhoto.listFromJson', () {
    test('parses the backend photos array with attribution', () {
      final photos = PlacePhoto.listFromJson({
        'photos': [
          {
            'url': 'https://upload.wikimedia.org/a.jpg',
            'attribution': 'Jane Doe',
            'license': 'CC BY-SA 4.0',
            'sourceUrl': 'https://commons.wikimedia.org/wiki/File:A.jpg',
          },
          {'url': 'https://upload.wikimedia.org/b.jpg', 'credit': 'John'},
        ],
        'photoUrl': 'https://upload.wikimedia.org/a.jpg',
      });
      expect(photos, hasLength(2));
      expect(photos.first.url, 'https://upload.wikimedia.org/a.jpg');
      expect(photos.first.credit, 'Jane Doe • CC BY-SA 4.0');
      expect(photos.last.attribution, 'John');
    });

    test('accepts string lists and the single-photo compat field', () {
      expect(
        PlacePhoto.listFromJson({
          'photoUrls': ['https://x/1.jpg', 'https://x/2.jpg'],
        }).map((photo) => photo.url),
        ['https://x/1.jpg', 'https://x/2.jpg'],
      );
      expect(
        PlacePhoto.listFromJson({'photoUrl': 'https://x/cover.jpg'})
            .single
            .url,
        'https://x/cover.jpg',
      );
      expect(PlacePhoto.listFromJson(const {}), isEmpty);
      expect(
        PlacePhoto.listFromJson({
          'photos': ['', {'attribution': 'no url'}, 42],
        }),
        isEmpty,
      );
    });

    test('credited entry wins over a bare string for the same URL', () {
      final photos = PlacePhoto.listFromJson({
        'photoUrls': ['https://upload.wikimedia.org/a.jpg'],
        'photos': [
          {'url': 'https://upload.wikimedia.org/a.jpg', 'author': 'Jane'},
        ],
      });
      expect(photos.single.attribution, 'Jane');
    });
  });

  group('RecommendedPlace photos', () {
    test('gallery, cover compat fields and cache round-trip', () {
      final place = RecommendedPlace.fromJson({
        'id': 'shwedagon',
        'cityId': 'city-yangon',
        'mmName': 'ရွှေတိဂုံ',
        'engName': 'Shwedagon Pagoda',
        'photos': [
          {'url': 'https://upload.wikimedia.org/s1.jpg', 'attribution': 'A'},
          {'url': 'https://upload.wikimedia.org/s2.jpg', 'attribution': 'B'},
        ],
        'photoUrl': 'https://upload.wikimedia.org/s1.jpg',
      });
      expect(place.photoUrl, 'https://upload.wikimedia.org/s1.jpg');
      expect(place.photoUrls, hasLength(2));
      expect(place.galleryPhotos.map((photo) => photo.attribution), [
        'A',
        'B',
      ]);
      // The offline cache stores toJson(); photos + credits survive.
      final cached = RecommendedPlace.fromJson(
        jsonDecode(jsonEncode(place.toJson())) as Map<String, dynamic>,
      );
      expect(cached.galleryPhotos, hasLength(2));
      expect(cached.galleryPhotos.last.attribution, 'B');
      // And the Pagoda bridge (Map pins / picker) keeps them.
      expect(place.toPagoda().galleryPhotos, hasLength(2));
      expect(place.toPagoda().images, place.photoUrls);
    });

    test('bundled single photoUrl still yields a credited gallery', () {
      const place = RecommendedPlace(
        id: 'lumbini-maya-devi-temple',
        cityId: 'city-lumbini',
        mmName: 'မာယာဒေဝီ',
        engName: 'Maya Devi Temple',
        photoUrl:
            'https://commons.wikimedia.org/wiki/Special:FilePath/'
            'Lumbini%20Maya%20Devi%20Temple%202.jpg?width=800',
      );
      expect(place.galleryPhotos, hasLength(1));
      expect(place.galleryPhotos.single.credit, 'Wikimedia Commons');
    });
  });
}
