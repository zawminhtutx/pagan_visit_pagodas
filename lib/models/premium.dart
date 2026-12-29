/// Premium plan config + status, from the travel_note backend:
///
/// - `GET /premium/config` ->
///   `{priceMmk, currency: "MMK", freePhotosPerTrip, freeVideosPerTrip}`
/// - `GET /me/premium` ->
///   `{isPremium, premiumUntil (ISO|null), config: {...}}`
///
/// The price and the free limits are admin-editable on the server at
/// any time, so the UI must always render the server (or last cached)
/// values — [PremiumConfig.fallback] is only the offline seed used
/// before the first successful fetch, never a price promise.
class PremiumConfig {
  const PremiumConfig({
    required this.priceMmk,
    this.currency = 'MMK',
    required this.freePhotosPerTrip,
    required this.freeVideosPerTrip,
  });

  /// Offline seed matching the backend defaults (25,000 MMK,
  /// 10 photos / 3 videos per free trip). Replaced by the server
  /// config on the first fetch and then cached; see PremiumService.
  static const fallback = PremiumConfig(
    priceMmk: 25000,
    freePhotosPerTrip: 10,
    freeVideosPerTrip: 3,
  );

  final int priceMmk;
  final String currency;
  final int freePhotosPerTrip;
  final int freeVideosPerTrip;

  factory PremiumConfig.fromJson(Map<String, dynamic> json) {
    // Tolerate a nested `{config: {...}}` / `{premium: {...}}` wrapper
    // so a backend shape tweak does not blank the Premium page.
    var root = json;
    for (final key in const ['config', 'premium', 'data']) {
      final nested = root[key];
      if (nested is Map && nested.isNotEmpty) {
        root = Map<String, dynamic>.from(nested);
        break;
      }
    }
    int pickInt(List<String> keys, int fallbackValue) {
      for (final key in keys) {
        final value = root[key];
        if (value is num) return value.round();
        final parsed = int.tryParse(value?.toString().trim() ?? '');
        if (parsed != null) return parsed;
      }
      return fallbackValue;
    }

    final currency = root['currency']?.toString().trim() ?? '';
    return PremiumConfig(
      priceMmk: pickInt(
        const ['priceMmk', 'price_mmk', 'price'],
        fallback.priceMmk,
      ),
      currency: currency.isEmpty ? 'MMK' : currency,
      freePhotosPerTrip: pickInt(
        const ['freePhotosPerTrip', 'free_photos_per_trip'],
        fallback.freePhotosPerTrip,
      ),
      freeVideosPerTrip: pickInt(
        const ['freeVideosPerTrip', 'free_videos_per_trip'],
        fallback.freeVideosPerTrip,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'priceMmk': priceMmk,
    'currency': currency,
    'freePhotosPerTrip': freePhotosPerTrip,
    'freeVideosPerTrip': freeVideosPerTrip,
  };

  /// `25,000 ကျပ် / လ` (my) / `25,000 MMK / month` (en). Grouping is
  /// done by hand so the model stays dependency-free and testable.
  String formattedPrice(String languageCode) {
    final amount = formatGrouped(priceMmk);
    return languageCode == 'my'
        ? '$amount ကျပ် / လ'
        : '$amount $currency / month';
  }

  static String formatGrouped(int value) {
    final negative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return negative ? '-$buffer' : buffer.toString();
  }
}

/// The signed-in user's Premium state (`GET /me/premium`).
class PremiumStatus {
  const PremiumStatus({
    required this.isPremium,
    this.premiumUntil,
    this.config = PremiumConfig.fallback,
  });

  static const free = PremiumStatus(isPremium: false);

  final bool isPremium;

  /// Expiry from the server; null for free users (and for a Premium
  /// grant with no expiry, if the admin ever issues one).
  final DateTime? premiumUntil;
  final PremiumConfig config;

  /// Cached status can outlive the grant while offline, so expiry is
  /// re-checked locally instead of trusting [isPremium] forever.
  bool isActiveAt(DateTime now) =>
      isPremium && (premiumUntil == null || premiumUntil!.isAfter(now));

  bool get isActive => isActiveAt(DateTime.now());

  factory PremiumStatus.fromJson(Map<String, dynamic> json) {
    var root = json;
    final nested = root['premium'] ?? root['data'];
    if (nested is Map && nested.isNotEmpty) {
      root = Map<String, dynamic>.from(nested);
    }
    final rawPremium = root['isPremium'] ?? root['is_premium'] ?? root['premium'];
    final untilRaw =
        root['premiumUntil'] ?? root['premium_until'] ?? root['until'];
    final configRaw = root['config'];
    return PremiumStatus(
      isPremium: rawPremium == true || rawPremium?.toString() == 'true',
      premiumUntil: untilRaw == null
          ? null
          : DateTime.tryParse(untilRaw.toString())?.toLocal(),
      config: configRaw is Map
          ? PremiumConfig.fromJson(Map<String, dynamic>.from(configRaw))
          : PremiumConfig.fallback,
    );
  }

  Map<String, dynamic> toJson() => {
    'isPremium': isPremium,
    'premiumUntil': premiumUntil?.toUtc().toIso8601String(),
    'config': config.toJson(),
  };
}

/// Pure per-trip free-limit decision, shared by the capture/attach/
/// auto-add guards and the tests. Premium is unlimited; free trips
/// may hold [PremiumConfig.freePhotosPerTrip] photos and
/// [PremiumConfig.freeVideosPerTrip] videos (server-enforced too).
abstract final class PremiumLimit {
  static bool canAdd({
    required bool isPremium,
    required PremiumConfig config,
    required int currentPhotos,
    required int currentVideos,
    required bool addingVideo,
  }) {
    if (isPremium) return true;
    return addingVideo
        ? currentVideos < config.freeVideosPerTrip
        : currentPhotos < config.freePhotosPerTrip;
  }

  /// True when a finished free trip holds more photos/videos than
  /// the per-trip limit (e.g. Premium expired, or the admin lowered
  /// the limit). The trip-detail screen then prompts Premium; if
  /// the user does not upgrade they remove media themselves until
  /// back within the limit. Premium is never over.
  static bool overLimit({
    required bool isPremium,
    required PremiumConfig config,
    required int photos,
    required int videos,
  }) {
    if (isPremium) return false;
    return photos > config.freePhotosPerTrip ||
        videos > config.freeVideosPerTrip;
  }

  /// How many more of one kind a free trip may still add (0 when the
  /// limit is already reached); null means unlimited (Premium).
  static int? remaining({
    required bool isPremium,
    required PremiumConfig config,
    required int currentCount,
    required bool video,
  }) {
    if (isPremium) return null;
    final limit = video
        ? config.freeVideosPerTrip
        : config.freePhotosPerTrip;
    final left = limit - currentCount;
    return left < 0 ? 0 : left;
  }
}

/// True when a server error is the Premium gate
/// (`PREMIUM_REQUIRED`-style code, in the error code or message), as
/// opposed to a generic upload failure. Pure, for tests.
bool isPremiumRequiredError({String? code, String? message}) {
  final haystack = '${code ?? ''} ${message ?? ''}'.toUpperCase();
  return haystack.contains('PREMIUM_REQUIRED') ||
      haystack.contains('PREMIUM REQUIRED');
}
