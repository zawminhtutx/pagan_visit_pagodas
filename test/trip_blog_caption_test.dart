import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/trip_blog_caption.dart';
import 'package:bagan_pilgrimage/services/trip_summary.dart';

TripLog log({
  String id = 'trip-1',
  String startPlaceName = 'ရန်ကုန်',
  String endPlaceName = 'ပုဂံ',
  double distanceMeters = 620000,
  TransportMode mode = TransportMode.car,
  List<TripMedia> media = const [],
}) => TripLog(
  id: id,
  routeId: '',
  routeName: 'Spontaneous Trip',
  mode: mode,
  startedAt: DateTime(2026, 12, 28, 6),
  endedAt: DateTime(2026, 12, 28, 16, 30),
  status: TripStatus.completed,
  distanceMeters: distanceMeters,
  origin: TripOrigin.here,
  startPlaceName: startPlaceName,
  endPlaceName: endPlaceName,
  media: media,
);

TripVisitedPlace place(String mm, String en) =>
    TripVisitedPlace(id: mm, mmName: mm, engName: en);

void main() {
  group('TripBlogCaption', () {
    test('Burmese caption has route, km, transport and places', () {
      final caption = TripBlogCaption.generate(
        log(
          media: [
            TripMedia(
              id: 'm1',
              kind: TripMediaKind.photo,
              relativePath: 'a.jpg',
              capturedAt: DateTime(2026, 12, 28, 10),
            ),
            TripMedia(
              id: 'm2',
              kind: TripMediaKind.photo,
              relativePath: 'b.jpg',
              capturedAt: DateTime(2026, 12, 28, 11),
            ),
          ],
        ),
        visited: [
          place('ရွှေစည်းခုံ', 'Shwezigon'),
          place('အာနန္ဒာ', 'Ananda'),
          place('ဓမ္မရံကြီး', 'Dhammayangyi'),
          place('သဗ္ဗညု', 'Thatbyinnyu'),
          place('ဗူးဘုရား', 'Bupaya'),
        ],
      );
      expect(caption, contains('ရန်ကုန်'));
      expect(caption, contains('ပုဂံ'));
      expect(caption, contains('620 km'));
      expect(caption, contains('ကား'));
      expect(caption, contains('နေရာ 5 ခု'));
      expect(caption, contains('ဓာတ်ပုံ 2 ပုံ'));
    });

    test('English caption uses English names and mode', () {
      final caption = TripBlogCaption.generate(
        log(startPlaceName: 'Yangon', endPlaceName: 'Bagan'),
        visited: [place('အာနန္ဒာ', 'Ananda Temple')],
        languageCode: 'en',
      );
      expect(caption, contains('Yangon'));
      expect(caption, contains('Bagan'));
      expect(caption, contains('620 km'));
      expect(caption, contains('by car'));
      expect(caption, contains('Ananda Temple'));
    });

    test('offline local trip with no places still gets a caption', () {
      final caption = TripBlogCaption.generate(
        log(
          startPlaceName: '',
          endPlaceName: '',
          distanceMeters: 3500,
          mode: TransportMode.bicycle,
        ),
      );
      expect(caption, isNotEmpty);
      expect(caption, contains('3.5 km'));
      expect(caption, contains('စက်ဘီး'));
    });

    test('same trip regenerates the same variant', () {
      final a = TripBlogCaption.generate(log());
      final b = TripBlogCaption.generate(log());
      expect(a, b);
    });

    test('different trips can get different templates', () {
      final captions = {
        for (var i = 0; i < 12; i++)
          TripBlogCaption.generate(log(id: 'trip-$i')),
      };
      expect(captions.length, greaterThan(1));
    });

    test('caption persists on TripLog json round-trip', () {
      final trip = log().copyWith(caption: 'ရန်ကုန်ကနေ ပုဂံ၊ 620 km');
      final restored = TripLog.fromJson(trip.toJson());
      expect(restored.caption, 'ရန်ကုန်ကနေ ပုဂံ၊ 620 km');
    });
  });
}
