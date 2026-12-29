import 'package:flutter_test/flutter_test.dart';

import 'package:bagan_pilgrimage/models/premium.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/trip_moment_sync.dart';

void main() {
  group('PremiumConfig parsing', () {
    test('server contract shape', () {
      final config = PremiumConfig.fromJson({
        'priceMmk': 25000,
        'currency': 'MMK',
        'freePhotosPerTrip': 10,
        'freeVideosPerTrip': 3,
      });
      expect(config.priceMmk, 25000);
      expect(config.currency, 'MMK');
      expect(config.freePhotosPerTrip, 10);
      expect(config.freeVideosPerTrip, 3);
    });

    test('admin-changed price/limits are honoured, not hardcoded', () {
      final config = PremiumConfig.fromJson({
        'priceMmk': 30000,
        'currency': 'MMK',
        'freePhotosPerTrip': 5,
        'freeVideosPerTrip': 1,
      });
      expect(config.priceMmk, 30000);
      expect(config.freePhotosPerTrip, 5);
      expect(config.freeVideosPerTrip, 1);
    });

    test('missing fields fall back to backend defaults', () {
      final config = PremiumConfig.fromJson({});
      expect(config.priceMmk, PremiumConfig.fallback.priceMmk);
      expect(config.freePhotosPerTrip, 10);
      expect(config.freeVideosPerTrip, 3);
    });

    test('nested config wrapper and string numbers parse', () {
      final config = PremiumConfig.fromJson({
        'config': {'priceMmk': '18000', 'freePhotosPerTrip': 8},
      });
      expect(config.priceMmk, 18000);
      expect(config.freePhotosPerTrip, 8);
    });

    test('toJson round-trips through the cache shape', () {
      const config = PremiumConfig(
        priceMmk: 27000,
        freePhotosPerTrip: 12,
        freeVideosPerTrip: 4,
      );
      final again = PremiumConfig.fromJson(config.toJson());
      expect(again.priceMmk, 27000);
      expect(again.freePhotosPerTrip, 12);
      expect(again.freeVideosPerTrip, 4);
    });
  });

  group('price formatting', () {
    test('my and en labels', () {
      expect(PremiumConfig.fallback.formattedPrice('my'), '25,000 ကျပ် / လ');
      expect(
        PremiumConfig.fallback.formattedPrice('en'),
        '25,000 MMK / month',
      );
    });

    test('grouping', () {
      expect(PremiumConfig.formatGrouped(0), '0');
      expect(PremiumConfig.formatGrouped(999), '999');
      expect(PremiumConfig.formatGrouped(1000), '1,000');
      expect(PremiumConfig.formatGrouped(1234567), '1,234,567');
    });
  });

  group('PremiumStatus parsing', () {
    test('premium with expiry and config', () {
      final status = PremiumStatus.fromJson({
        'isPremium': true,
        'premiumUntil': '2027-01-29T00:00:00.000Z',
        'config': {
          'priceMmk': 25000,
          'currency': 'MMK',
          'freePhotosPerTrip': 10,
          'freeVideosPerTrip': 3,
        },
      });
      expect(status.isPremium, isTrue);
      expect(status.premiumUntil, isNotNull);
      expect(status.config.priceMmk, 25000);
      expect(status.isActiveAt(DateTime.utc(2027, 1, 1)), isTrue);
      // Cached status must not stay Premium after expiry offline.
      expect(status.isActiveAt(DateTime.utc(2027, 2, 1)), isFalse);
    });

    test('free user', () {
      final status = PremiumStatus.fromJson({
        'isPremium': false,
        'premiumUntil': null,
        'config': {'priceMmk': 25000},
      });
      expect(status.isPremium, isFalse);
      expect(status.premiumUntil, isNull);
      expect(status.isActive, isFalse);
    });
  });

  group('PremiumLimit decision', () {
    const config = PremiumConfig.fallback;

    test('free photos up to the limit, then blocked', () {
      expect(
        PremiumLimit.canAdd(
          isPremium: false,
          config: config,
          currentPhotos: 9,
          currentVideos: 0,
          addingVideo: false,
        ),
        isTrue,
      );
      expect(
        PremiumLimit.canAdd(
          isPremium: false,
          config: config,
          currentPhotos: 10,
          currentVideos: 0,
          addingVideo: false,
        ),
        isFalse,
      );
    });

    test('free videos use their own limit', () {
      expect(
        PremiumLimit.canAdd(
          isPremium: false,
          config: config,
          currentPhotos: 10,
          currentVideos: 2,
          addingVideo: true,
        ),
        isTrue,
      );
      expect(
        PremiumLimit.canAdd(
          isPremium: false,
          config: config,
          currentPhotos: 0,
          currentVideos: 3,
          addingVideo: true,
        ),
        isFalse,
      );
    });

    test('premium is unlimited', () {
      expect(
        PremiumLimit.canAdd(
          isPremium: true,
          config: config,
          currentPhotos: 500,
          currentVideos: 500,
          addingVideo: true,
        ),
        isTrue,
      );
      expect(
        PremiumLimit.remaining(
          isPremium: true,
          config: config,
          currentCount: 500,
          video: false,
        ),
        isNull,
      );
    });

    test('remaining clamps at zero', () {
      expect(
        PremiumLimit.remaining(
          isPremium: false,
          config: config,
          currentCount: 12,
          video: false,
        ),
        0,
      );
    });
  });

  group('PremiumLimit.overLimit (finished trip)', () {
    const config = PremiumConfig.fallback;

    test('free trip over photo or video limit is over', () {
      expect(
        PremiumLimit.overLimit(
          isPremium: false,
          config: config,
          photos: 11,
          videos: 0,
        ),
        isTrue,
      );
      expect(
        PremiumLimit.overLimit(
          isPremium: false,
          config: config,
          photos: 0,
          videos: 4,
        ),
        isTrue,
      );
      expect(
        PremiumLimit.overLimit(
          isPremium: false,
          config: config,
          photos: 10,
          videos: 3,
        ),
        isFalse,
      );
    });

    test('premium is never over', () {
      expect(
        PremiumLimit.overLimit(
          isPremium: true,
          config: config,
          photos: 500,
          videos: 500,
        ),
        isFalse,
      );
    });
  });

  group('PREMIUM_REQUIRED handling', () {
    test('detects code and message forms', () {
      expect(isPremiumRequiredError(code: 'PREMIUM_REQUIRED'), isTrue);
      expect(
        isPremiumRequiredError(message: 'PREMIUM_REQUIRED: limit reached'),
        isTrue,
      );
      expect(isPremiumRequiredError(code: 'VALIDATION'), isFalse);
      expect(isPremiumRequiredError(message: 'Server error'), isFalse);
    });

    test('upload queue persists it as a blocked premiumRequired code', () {
      final error = ApiException(
        'Free limit reached',
        statusCode: 403,
        code: 'PREMIUM_REQUIRED',
      );
      expect(error.isPremiumRequired, isTrue);
      expect(TripMomentSync.errorCodeFor(error), 'premiumRequired');
    });
  });
}
