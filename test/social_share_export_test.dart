import 'package:bagan_pilgrimage/services/social_share_export.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats cover reels, square, landscape, portrait', () {
    expect(SocialShareFormat.vertical.aspectRatio, closeTo(9 / 16, 0.001));
    expect(SocialShareFormat.square.aspectRatio, 1);
    expect(SocialShareFormat.landscape.aspectRatio, closeTo(16 / 9, 0.001));
    expect(SocialShareFormat.portrait.aspectRatio, closeTo(4 / 5, 0.001));
  });

  test('premium is full HD with no watermark', () {
    expect(
      SocialShareExport.exportSize(
        SocialShareFormat.vertical,
        isPremium: true,
      ),
      (width: 1080, height: 1920),
    );
    expect(SocialShareExport.showWatermark(isPremium: true), isFalse);
  });

  test('free is capped at 720 short edge with watermark', () {
    expect(
      SocialShareExport.exportSize(
        SocialShareFormat.vertical,
        isPremium: false,
      ),
      (width: 720, height: 1280),
    );
    expect(
      SocialShareExport.exportSize(
        SocialShareFormat.landscape,
        isPremium: false,
      ),
      (width: 1280, height: 720),
    );
    expect(SocialShareExport.showWatermark(isPremium: false), isTrue);
  });

  test('pixel ratio yields the export width', () {
    expect(
      SocialShareExport.pixelRatio(
        SocialShareFormat.vertical,
        isPremium: true,
        logicalWidth: 360,
      ),
      3,
    );
    expect(
      SocialShareExport.fileName(
        'abc',
        SocialShareFormat.square,
        isPremium: false,
      ),
      'travelnote-trip-abc-square-720x720.png',
    );
  });
}
