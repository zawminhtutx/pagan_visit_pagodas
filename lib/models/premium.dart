/// Premium plan config + status, from the travel_note backend:
///
/// - `GET /premium/config` ->
///   `{priceMmk, price2MonthsMmk, price3MonthsMmk, currency: "MMK",
///     freePhotosPerTrip, freeVideosPerTrip,
///     premiumPhotosPerTrip, premiumVideosPerTrip}`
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
    this.price2MonthsMmk = 50000,
    this.price3MonthsMmk = 75000,
    this.currency = 'MMK',
    required this.freePhotosPerTrip,
    required this.freeVideosPerTrip,
    this.premiumPhotosPerTrip = 50,
    this.premiumVideosPerTrip = 10,
    this.kpayPhone = '092053454',
    this.wavePayPhone = '092053454',
    this.merchantAutoEnabled = false,
  });

  /// Offline seed matching the backend defaults (packages
  /// 25,000 / 50,000 / 75,000 MMK for 1 / 2 / 3 months; Free
  /// 10 photos / 1 video, Premium 50 photos / 10 videos per trip).
  /// Replaced by the server config on the first fetch and then
  /// cached; see PremiumService.
  static const fallback = PremiumConfig(
    priceMmk: 25000,
    freePhotosPerTrip: 10,
    freeVideosPerTrip: 1,
  );

  /// 1-month package price.
  final int priceMmk;
  final int price2MonthsMmk;
  final int price3MonthsMmk;
  final String currency;
  final int freePhotosPerTrip;
  final int freeVideosPerTrip;
  final int premiumPhotosPerTrip;
  final int premiumVideosPerTrip;

  /// Manual payment numbers (admin-configurable on the server):
  /// buyers transfer the package price to the KPay / WavePay
  /// number, then send a purchase request for admin approval.
  final String kpayPhone;
  final String wavePayPhone;

  /// Placeholder for a later merchant auto-connect (auto-verify).
  final bool merchantAutoEnabled;

  String paymentPhone(String method) =>
      method == 'WAVEPAY' ? wavePayPhone : kpayPhone;

  /// Package price for [months] (1, 2 or 3).
  int packagePriceMmk(int months) => switch (months) {
    2 => price2MonthsMmk,
    3 => price3MonthsMmk,
    _ => priceMmk,
  };

  String formattedPackagePrice(int months, String languageCode) {
    final amount = formatGrouped(packagePriceMmk(months));
    return languageCode == 'my' ? '$amount ကျပ်' : '$amount $currency';
  }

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
    String pickPhone(String key) {
      final value = root[key]?.toString().trim() ?? '';
      return value.isEmpty ? '092053454' : value;
    }
    return PremiumConfig(
      priceMmk: pickInt(
        const ['priceMmk', 'price_mmk', 'price'],
        fallback.priceMmk,
      ),
      price2MonthsMmk: pickInt(
        const ['price2MonthsMmk', 'price_2_months_mmk'],
        fallback.price2MonthsMmk,
      ),
      price3MonthsMmk: pickInt(
        const ['price3MonthsMmk', 'price_3_months_mmk'],
        fallback.price3MonthsMmk,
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
      premiumPhotosPerTrip: pickInt(
        const ['premiumPhotosPerTrip', 'premium_photos_per_trip'],
        fallback.premiumPhotosPerTrip,
      ),
      premiumVideosPerTrip: pickInt(
        const ['premiumVideosPerTrip', 'premium_videos_per_trip'],
        fallback.premiumVideosPerTrip,
      ),
      kpayPhone: pickPhone('kpayPhone'),
      wavePayPhone: pickPhone('wavePayPhone'),
      merchantAutoEnabled: root['merchantAutoEnabled'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'priceMmk': priceMmk,
    'price2MonthsMmk': price2MonthsMmk,
    'price3MonthsMmk': price3MonthsMmk,
    'currency': currency,
    'freePhotosPerTrip': freePhotosPerTrip,
    'freeVideosPerTrip': freeVideosPerTrip,
    'premiumPhotosPerTrip': premiumPhotosPerTrip,
    'premiumVideosPerTrip': premiumVideosPerTrip,
    'kpayPhone': kpayPhone,
    'wavePayPhone': wavePayPhone,
    'merchantAutoEnabled': merchantAutoEnabled,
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

/// One in-app Premium purchase request: the user picked a 1/2/3
/// month package, transferred to the admin KPay/WavePay number, and
/// the admin approves (Premium activates) or rejects it.
class PremiumPurchaseRequest {
  const PremiumPurchaseRequest({
    required this.id,
    required this.months,
    required this.priceMmk,
    required this.paymentMethod,
    required this.status,
    this.payerPhone,
    this.transactionRef,
    this.adminNote,
    this.premiumUntil,
    this.createdAt,
  });

  final String id;
  final int months;
  final int priceMmk;

  /// 'KPAY' or 'WAVEPAY'.
  final String paymentMethod;

  /// 'PENDING', 'APPROVED', 'REJECTED' or 'CANCELLED'.
  final String status;
  final String? payerPhone;
  final String? transactionRef;
  final String? adminNote;
  final DateTime? premiumUntil;
  final DateTime? createdAt;

  bool get isPending => status == 'PENDING';
  bool get isApproved => status == 'APPROVED';
  bool get isRejected => status == 'REJECTED';

  String get methodLabel => paymentMethod == 'WAVEPAY' ? 'WavePay' : 'KPay';

  factory PremiumPurchaseRequest.fromJson(Map<String, dynamic> json) {
    var root = json;
    final nested = root['request'] ?? root['data'];
    if (nested is Map && nested.isNotEmpty) {
      root = Map<String, dynamic>.from(nested);
    }
    int pickInt(String key) {
      final value = root[key];
      if (value is num) return value.round();
      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    String? pickText(String key) {
      final value = root[key]?.toString().trim() ?? '';
      return value.isEmpty ? null : value;
    }

    DateTime? pickDate(String key) => root[key] == null
        ? null
        : DateTime.tryParse(root[key].toString())?.toLocal();
    return PremiumPurchaseRequest(
      id: root['id']?.toString() ?? '',
      months: pickInt('months'),
      priceMmk: pickInt('priceMmk'),
      paymentMethod: root['paymentMethod']?.toString() ?? 'KPAY',
      status: root['status']?.toString() ?? 'PENDING',
      payerPhone: pickText('payerPhone'),
      transactionRef: pickText('transactionRef'),
      adminNote: pickText('adminNote'),
      premiumUntil: pickDate('premiumUntil'),
      createdAt: pickDate('createdAt'),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'months': months,
    'priceMmk': priceMmk,
    'paymentMethod': paymentMethod,
    'status': status,
    'payerPhone': payerPhone,
    'transactionRef': transactionRef,
    'adminNote': adminNote,
    'premiumUntil': premiumUntil?.toUtc().toIso8601String(),
    'createdAt': createdAt?.toUtc().toIso8601String(),
  };
}

/// The signed-in user's Premium state (`GET /me/premium`).
class PremiumStatus {
  const PremiumStatus({
    required this.isPremium,
    this.premiumUntil,
    this.config = PremiumConfig.fallback,
    this.purchaseRequest,
  });

  static const free = PremiumStatus(isPremium: false);

  final bool isPremium;

  /// Expiry from the server; null for free users (and for a Premium
  /// grant with no expiry, if the admin ever issues one).
  final DateTime? premiumUntil;
  final PremiumConfig config;

  /// Latest purchase request (pending/approved/rejected), if any.
  final PremiumPurchaseRequest? purchaseRequest;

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
      purchaseRequest: root['purchaseRequest'] is Map
          ? PremiumPurchaseRequest.fromJson(
              Map<String, dynamic>.from(root['purchaseRequest'] as Map),
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'isPremium': isPremium,
    'premiumUntil': premiumUntil?.toUtc().toIso8601String(),
    'config': config.toJson(),
    'purchaseRequest': purchaseRequest?.toJson(),
  };
}

/// Pure per-trip limit decision, shared by the capture/attach/
/// auto-add guards and the tests. BOTH plans are capped (Free
/// 10 photos / 1 video, Premium 50 photos / 10 videos by default;
/// Premium is not unlimited), server-enforced too.
abstract final class PremiumLimit {
  static int limitFor({
    required bool isPremium,
    required PremiumConfig config,
    required bool video,
  }) => isPremium
      ? (video ? config.premiumVideosPerTrip : config.premiumPhotosPerTrip)
      : (video ? config.freeVideosPerTrip : config.freePhotosPerTrip);

  static bool canAdd({
    required bool isPremium,
    required PremiumConfig config,
    required int currentPhotos,
    required int currentVideos,
    required bool addingVideo,
  }) {
    final current = addingVideo ? currentVideos : currentPhotos;
    return current <
        limitFor(isPremium: isPremium, config: config, video: addingVideo);
  }

  /// True when a finished trip holds more photos/videos than the
  /// current plan's per-trip limit (e.g. Premium expired, or the
  /// admin lowered the limit). The trip-detail screen then prompts
  /// Premium (free) or asks the user to remove media themselves
  /// until back within the limit.
  static bool overLimit({
    required bool isPremium,
    required PremiumConfig config,
    required int photos,
    required int videos,
  }) {
    return photos >
            limitFor(isPremium: isPremium, config: config, video: false) ||
        videos > limitFor(isPremium: isPremium, config: config, video: true);
  }

  /// How many more of one kind a trip may still add (0 when the
  /// limit is already reached).
  static int remaining({
    required bool isPremium,
    required PremiumConfig config,
    required int currentCount,
    required bool video,
  }) {
    final left =
        limitFor(isPremium: isPremium, config: config, video: video) -
        currentCount;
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
