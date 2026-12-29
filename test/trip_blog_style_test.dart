import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/trip_blog_style.dart';

TripMedia photo(
  String id,
  DateTime at, {
  String caption = '',
  int? sizeBytes,
}) => TripMedia(
  id: id,
  kind: TripMediaKind.photo,
  relativePath: '$id.jpg',
  capturedAt: at,
  caption: caption,
  sizeBytes: sizeBytes,
  latitude: 21.17,
  longitude: 94.86,
);

TripLog log({List<TripMedia> media = const []}) => TripLog(
  id: 'trip-1',
  routeId: '',
  routeName: 'Spontaneous Trip',
  mode: TransportMode.car,
  startedAt: DateTime(2026, 12, 28, 6),
  endedAt: DateTime(2026, 12, 28, 18),
  status: TripStatus.completed,
  distanceMeters: 620000,
  origin: TripOrigin.here,
  startPlaceName: 'ရန်ကုန်',
  endPlaceName: 'ပုဂံ',
  media: media,
);

void main() {
  group('TripBlogStyle cover selection', () {
    test('captioned golden-hour mid-trip photo beats first photo', () {
      final trip = log(
        media: [
          photo('first', DateTime(2026, 12, 28, 6, 5)),
          photo(
            'best',
            DateTime(2026, 12, 28, 17, 30),
            caption: 'နေဝင်ချိန်',
            sizeBytes: 3 * 1024 * 1024,
          ),
          photo('last', DateTime(2026, 12, 28, 17, 55)),
        ],
      );
      expect(TripBlogStyle.bestCover(trip)?.id, 'best');
      expect(
        TripBlogStyle.coverCandidates(trip).map((m) => m.id),
        containsAll(['first', 'best', 'last']),
      );
    });

    test('videos and pathless photos are not covers', () {
      final trip = log(
        media: [
          TripMedia(
            id: 'v1',
            kind: TripMediaKind.video,
            relativePath: 'v.mp4',
            capturedAt: DateTime(2026, 12, 28, 12),
          ),
        ],
      );
      expect(TripBlogStyle.bestCover(trip), isNull);
    });
  });

  group('hook caption', () {
    test('short Burmese hook has place, km and photo count', () {
      final hook = TripBlogStyle.hookCaption(
        log(media: [photo('a', DateTime(2026, 12, 28, 10))]),
      );
      expect(hook, contains('ပုဂံ'));
      expect(hook, contains('620 km'));
      expect(hook, contains('ဓာတ်ပုံ 1 ပုံ'));
      expect(hook.length, lessThan(60));
    });

    test('English hook', () {
      final hook = TripBlogStyle.hookCaption(log(), languageCode: 'en');
      expect(hook, contains('620 km'));
    });
  });

  group('templates and music premium flags', () {
    test('free defaults exist and premium styles are locked', () {
      expect(TripBlogTemplate.fromId('heritage').premium, isFalse);
      expect(TripBlogTemplate.fromId('sunset').premium, isTrue);
      expect(TripBlogTemplate.fromId('bogus'), TripBlogTemplate.heritage);
      expect(TripBlogMusicTrack.fromId('calm').premium, isFalse);
      expect(TripBlogMusicTrack.fromId('sunrise').premium, isTrue);
      expect(TripBlogStyle.premiumPriceMmk, 25000);
    });
  });

  group('synthesized music', () {
    test('calm track is a valid WAV loop', () {
      final wav = TripBlogMusic.synthesizeWav(TripBlogMusicTrack.calm);
      expect(wav.length, greaterThan(44));
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      // 4 chords x 4 notes x 1.6s at 22050 Hz, 16-bit mono.
      expect(wav.length, 44 + (4 * 4 * 1.6 * 22050).round() * 2);
    });

    test('no-music track synthesizes nothing', () {
      expect(
        TripBlogMusic.synthesizeWav(TripBlogMusicTrack.none),
        isEmpty,
      );
    });
  });
}
