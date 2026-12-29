import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:bagan_pilgrimage/models/premium.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';

/// Last-known Premium config/status, cached on-device.
///
/// The price and free limits are admin-editable on the server, so the
/// app fetches them (`GET /premium/config`, `GET /me/premium`) and
/// caches the result: the Premium page and the trip-media guard keep
/// showing the last known price/status offline instead of a hardcoded
/// price. Status is cached per account (keyed by
/// [AppSettings.accountKey]) so switching accounts never shows the
/// previous account's Premium state; config is account-independent.
///
/// The guard reads the in-memory cache synchronously after
/// [loadCached] — trip recording itself is never blocked waiting on
/// the network, only adding a moment past the free limit is.
class PremiumService {
  PremiumService._();

  static const _configKey = 'premium_config_json';
  static const _statusKeyPrefix = 'premium_status_json_';

  static PremiumConfig _config = PremiumConfig.fallback;
  static PremiumStatus? _status;
  static bool _cacheLoaded = false;
  static String _cacheAccountKey = '';
  static DateTime? _lastRefreshAttempt;

  /// Last known config (server, cached, or the offline fallback).
  static PremiumConfig get config => _config;

  /// Last known status for the signed-in account; null for guests or
  /// before the first successful fetch for this account.
  static PremiumStatus? get status => _status;

  static bool get isPremium => _status?.isActive ?? false;

  static bool get hasCachedStatus => _status != null;

  /// Loads the cached config/status into memory. Cheap and offline;
  /// safe to call before every guard decision.
  static Future<void> loadCached() async {
    final accountKey = AppSettings.instance.accountKey;
    if (_cacheLoaded && _cacheAccountKey == accountKey) return;
    _cacheLoaded = true;
    _cacheAccountKey = accountKey;
    // A different account must not inherit the previous status while
    // its own cache entry is read.
    _status = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawConfig = prefs.getString(_configKey);
      if (rawConfig != null && rawConfig.isNotEmpty) {
        final decoded = jsonDecode(rawConfig);
        if (decoded is Map) {
          _config = PremiumConfig.fromJson(
            Map<String, dynamic>.from(decoded),
          );
        }
      }
      if (accountKey.isNotEmpty) {
        final rawStatus = prefs.getString('$_statusKeyPrefix$accountKey');
        if (rawStatus != null && rawStatus.isNotEmpty) {
          final decoded = jsonDecode(rawStatus);
          if (decoded is Map) {
            _status = PremiumStatus.fromJson(
              Map<String, dynamic>.from(decoded),
            );
            _config = _status!.config;
          }
        }
      }
    } catch (_) {
      // Corrupt cache: keep the fallback/last in-memory values; the
      // next successful refresh rewrites the cache.
    }
  }

  /// Fetches fresh config/status from the server and caches them.
  /// Returns true when fresh data landed; false offline/on error, in
  /// which case the cached values stay in effect (never throws).
  static Future<bool> refresh({
    Duration timeout = const Duration(seconds: 15),
    bool force = false,
  }) async {
    await loadCached();
    // Capture/attach call sites refresh opportunistically; do not
    // hit the server more than once a minute for that. An explicit
    // Premium-page open still shows cached data instantly and this
    // throttle only delays a re-check by seconds.
    final now = DateTime.now();
    final last = _lastRefreshAttempt;
    if (!force &&
        last != null &&
        now.difference(last) < const Duration(minutes: 1)) {
      return false;
    }
    _lastRefreshAttempt = now;
    try {
      if (ApiClient.instance.isLoggedIn) {
        final fresh = await ApiClient.instance.myPremium().timeout(timeout);
        _status = fresh;
        _config = fresh.config;
        await _persist();
      } else {
        _status = null;
        _config = await ApiClient.instance.premiumConfig().timeout(timeout);
        await _persist();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Redeem a package code, cache the new status/expiry, and return
  /// it. Throws on an invalid/used code or offline (caller shows
  /// the error); the cached status is left untouched on failure.
  static Future<PremiumStatus> redeemCode(String code) async {
    await loadCached();
    final fresh = await ApiClient.instance.redeemPremiumCode(code);
    _status = fresh;
    _config = fresh.config;
    _lastRefreshAttempt = DateTime.now();
    await _persist();
    return fresh;
  }

  /// Send a purchase request for [months] paid via [paymentMethod]
  /// ('KPAY'/'WAVEPAY'), then refresh so the pending status shows.
  /// Throws on offline / already-pending (caller shows the error).
  static Future<PremiumPurchaseRequest> sendPurchaseRequest({
    required int months,
    required String paymentMethod,
    String? payerPhone,
    String? transactionRef,
  }) async {
    final request = await ApiClient.instance.createPremiumPurchaseRequest(
      months: months,
      paymentMethod: paymentMethod,
      payerPhone: payerPhone,
      transactionRef: transactionRef,
    );
    await refresh(force: true);
    return request;
  }

  /// Cancel the pending purchase request, then refresh status.
  static Future<void> cancelPurchaseRequest(String id) async {
    await ApiClient.instance.cancelPremiumPurchaseRequest(id);
    await refresh(force: true);
  }

  /// Fire-and-forget refresh for capture/settings entry points.
  static void refreshInBackground() {
    unawaited(refresh());
  }

  /// Guard decision for adding one trip moment. Uses the cache; when
  /// this account has never fetched its status (e.g. Premium was
  /// activated while the app was closed) one short refresh is tried
  /// first so a Premium user is not wrongly blocked. Offline, the
  /// cached status decides and recording continues either way.
  static Future<bool> canAddTripMoment({
    required int currentPhotos,
    required int currentVideos,
    required bool addingVideo,
  }) async {
    await loadCached();
    if (ApiClient.instance.isLoggedIn && _status == null) {
      await refresh(timeout: const Duration(seconds: 5), force: true);
    } else {
      refreshInBackground();
    }
    return PremiumLimit.canAdd(
      isPremium: isPremium,
      config: _config,
      currentPhotos: currentPhotos,
      currentVideos: currentVideos,
      addingVideo: addingVideo,
    );
  }

  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_configKey, jsonEncode(_config.toJson()));
      final accountKey = AppSettings.instance.accountKey;
      if (accountKey.isNotEmpty && _status != null) {
        await prefs.setString(
          '$_statusKeyPrefix$accountKey',
          jsonEncode(_status!.toJson()),
        );
      }
    } catch (_) {
      // Cache write failure only loses the offline copy.
    }
  }
}
