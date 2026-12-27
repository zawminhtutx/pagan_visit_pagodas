import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bagan_pilgrimage/l10n/app_locales.dart';
import 'package:bagan_pilgrimage/l10n/generated/app_localizations.dart';
import 'package:bagan_pilgrimage/models/country_catalog.dart';
import 'package:bagan_pilgrimage/models/transport_mode.dart';

class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  static const _modeKey = 'last_transport_mode';
  static const _autoPauseKey = 'auto_pause';
  static const _keepAwakeKey = 'keep_awake';
  static const _apiUrlKey = 'api_base_url';
  static const _tokenKey = 'auth_token';
  static const _emailKey = 'auth_email';
  static const _nameKey = 'auth_name';
  static const _userIdKey = 'auth_user_id';
  static const _syncAtKey = 'last_sync_at';
  static const _providerKey = 'auth_provider';
  static const _reactionsKey = 'post_reactions';
  static const _hideEmailKey = 'hide_account_email';
  static const _accountsKey = 'saved_accounts';
  static const _countryKey = 'selected_country_id';
  static const _autoDetectLocationKey = 'auto_detect_location';
  static const _manualCountryCityKey = 'manual_country_city_selection';
  static const _localeKey = 'locale_code';
  static const defaultApiBaseUrl =
      'https://travel-note-4cr8.onrender.com/api/v1';

  SharedPreferences? _prefs;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final stored = _prefs?.getString(_apiUrlKey) ?? '';
    if (stored.isEmpty || isLegacyLocalUrl(stored)) {
      await _prefs?.setString(_apiUrlKey, defaultApiBaseUrl);
    }
    notifyListeners();
  }

  static bool isLegacyLocalUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('10.0.2.2') ||
        lower.contains('localhost') ||
        lower.contains('127.0.0.1');
  }

  TransportMode get lastMode =>
      TransportMode.fromId(_prefs?.getString(_modeKey));

  bool get autoPause => _prefs?.getBool(_autoPauseKey) ?? true;

  bool get keepAwake => _prefs?.getBool(_keepAwakeKey) ?? true;

  bool get hideAccountEmail => _prefs?.getBool(_hideEmailKey) ?? false;

  /// Selected travel country (ခရီးသွားနိုင်ငံ); Myanmar until changed.
  String get selectedCountryId {
    final stored = _prefs?.getString(_countryKey) ?? '';
    return stored.isEmpty ? TravelCountry.defaultCountryId : stored;
  }

  Future<void> setSelectedCountryId(String countryId) async {
    await _prefs?.setString(
      _countryKey,
      countryId.isEmpty ? TravelCountry.defaultCountryId : countryId,
    );
    notifyListeners();
  }

  /// Whether a country was ever persisted (vs. the Myanmar default).
  /// Used to tell pre-auto-detect users, who chose manually, apart from
  /// fresh installs that have never chosen anything.
  bool get hasStoredCountrySelection =>
      (_prefs?.getString(_countryKey) ?? '').isNotEmpty;

  /// GPS auto-detect of country + nearest city on launch. On by default;
  /// it never overrides a manual country/city choice (see
  /// [manualCountryCitySelection]).
  bool get autoDetectLocation =>
      _prefs?.getBool(_autoDetectLocationKey) ?? true;

  Future<void> setAutoDetectLocation(bool value) async {
    await _prefs?.setBool(_autoDetectLocationKey, value);
    if (value) {
      // Turning auto-detect on is an explicit opt-in, so clear any manual
      // lock: detection may select again from the next launch. Turning it
      // off leaves the manual flag untouched.
      await _prefs?.setBool(_manualCountryCityKey, false);
    }
    notifyListeners();
  }

  /// Tri-state: true = user picked a country/city by hand (auto-detect
  /// must not override it), false = current selection came from
  /// auto-detect or the user re-enabled auto-detect, null = never
  /// recorded (install from before auto-detect existed).
  bool? get manualCountryCitySelection =>
      _prefs?.getBool(_manualCountryCityKey);

  Future<void> setManualCountryCitySelection(bool value) async {
    await _prefs?.setBool(_manualCountryCityKey, value);
    notifyListeners();
  }

  /// App language code ('my' or 'en'); Burmese until changed in Settings.
  String get localeCode {
    final stored = _prefs?.getString(_localeKey) ?? '';
    return AppLocales.isSupported(stored) ? stored : AppLocales.defaultCode;
  }

  Future<void> setLocaleCode(String code) async {
    await _prefs?.setString(
      _localeKey,
      AppLocales.isSupported(code) ? code : AppLocales.defaultCode,
    );
    notifyListeners();
  }

  String get apiBaseUrl =>
      _prefs?.getString(_apiUrlKey) ?? defaultApiBaseUrl;

  String get authToken => _prefs?.getString(_tokenKey) ?? '';

  String get authEmail => _prefs?.getString(_emailKey) ?? '';

  String get authName => _prefs?.getString(_nameKey) ?? '';

  String get authUserId {
    final stored = _prefs?.getString(_userIdKey) ?? '';
    if (stored.isNotEmpty) return stored;
    return userIdFromToken(authToken);
  }

  static String userIdFromToken(String token) {
    if (token.isEmpty) return '';
    try {
      final parts = token.split('.');
      if (parts.length < 2) return '';
      var payload = parts[1];
      final pad = payload.length % 4;
      if (pad != 0) payload += '=' * (4 - pad);
      final decoded = utf8.decode(base64Url.decode(payload));
      final json = jsonDecode(decoded);
      if (json is! Map) return '';
      return json['sub']?.toString() ?? json['userId']?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  bool get isLoggedIn => authToken.isNotEmpty;

  String get authProvider => _prefs?.getString(_providerKey) ?? '';

  bool get isGoogleAccount => authProvider == 'google';

  DateTime? get lastSyncAt {
    final raw = _prefs?.getString(_syncAtKey);
    return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
  }

  Future<void> setLastSyncAt(DateTime value) async {
    await _prefs?.setString(_syncAtKey, value.toUtc().toIso8601String());
    notifyListeners();
  }

  Future<void> setLastMode(TransportMode mode) async {
    await _prefs?.setString(_modeKey, mode.id);
    notifyListeners();
  }

  Future<void> setAutoPause(bool value) async {
    await _prefs?.setBool(_autoPauseKey, value);
    notifyListeners();
  }

  Future<void> setKeepAwake(bool value) async {
    await _prefs?.setBool(_keepAwakeKey, value);
    notifyListeners();
  }

  Future<void> setHideAccountEmail(bool value) async {
    await _prefs?.setBool(_hideEmailKey, value);
    notifyListeners();
  }

  /// Post id → reaction emoji. Empty value means this user unliked.
  Map<String, String> get postReactions {
    final raw = _prefs?.getString(_reactionsKey);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {
        for (final entry in decoded.entries)
          entry.key.toString(): entry.value?.toString() ?? '',
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> setPostReaction(String postId, String reaction) async {
    if (postId.isEmpty) return;
    final next = Map<String, String>.from(postReactions);
    next[postId] = reaction;
    await _prefs?.setString(_reactionsKey, jsonEncode(next));
    notifyListeners();
  }

  Future<void> setApiBaseUrl(String value) async {
    await _prefs?.setString(_apiUrlKey, value.trim());
    notifyListeners();
  }

  List<SavedAccount> get savedAccounts {
    final raw = _prefs?.getString(_accountsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map)
            SavedAccount.fromJson(Map<String, dynamic>.from(item)),
      ].where((item) => item.token.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  List<SavedAccount> get otherAccounts {
    final currentId = authUserId;
    final currentEmail = authEmail.toLowerCase();
    return [
      for (final account in savedAccounts)
        if (account.userId != currentId &&
            account.email.toLowerCase() != currentEmail)
          account,
    ];
  }

  Future<void> setSession({
    required String token,
    required String email,
    String name = '',
    String? provider,
    String? userId,
    String avatarUrl = '',
  }) async {
    await _prefs?.setString(_tokenKey, token);
    await _prefs?.setString(_emailKey, email);
    await _prefs?.setString(_nameKey, name);
    if (provider != null) await _prefs?.setString(_providerKey, provider);
    if (userId != null && userId.isNotEmpty) {
      await _prefs?.setString(_userIdKey, userId);
    }
    await _rememberCurrent(avatarUrl: avatarUrl);
    notifyListeners();
  }

  Future<void> setAuthProvider(String provider) async {
    await _prefs?.setString(_providerKey, provider);
    notifyListeners();
  }

  Future<void> switchAccount(SavedAccount account) async {
    await setSession(
      token: account.token,
      email: account.email,
      name: account.name,
      provider: account.provider,
      userId: account.userId,
      avatarUrl: account.avatarUrl,
    );
  }

  Future<void> rememberAccount({String avatarUrl = ''}) =>
      _rememberCurrent(avatarUrl: avatarUrl);

  Future<void> clearSession({bool forgetCurrent = false}) async {
    if (forgetCurrent) {
      final id = authUserId;
      final email = authEmail.toLowerCase();
      await _writeAccounts([
        for (final account in savedAccounts)
          if (account.userId != id && account.email.toLowerCase() != email)
            account,
      ]);
    }
    await _prefs?.remove(_tokenKey);
    await _prefs?.remove(_emailKey);
    await _prefs?.remove(_nameKey);
    await _prefs?.remove(_userIdKey);
    await _prefs?.remove(_providerKey);
    await _prefs?.remove(_reactionsKey);
    notifyListeners();
  }

  Future<void> clearAllSessions() async {
    await _prefs?.remove(_accountsKey);
    await clearSession();
  }

  Future<void> _rememberCurrent({String avatarUrl = ''}) async {
    if (authToken.isEmpty) return;
    final id = authUserId;
    final email = authEmail;
    var photo = avatarUrl;
    if (photo.isEmpty) {
      for (final account in savedAccounts) {
        if (account.userId == id ||
            account.email.toLowerCase() == email.toLowerCase()) {
          photo = account.avatarUrl;
          break;
        }
      }
    }
    final current = SavedAccount(
      userId: id,
      email: email,
      name: authName,
      token: authToken,
      provider: authProvider,
      avatarUrl: photo,
    );
    await _writeAccounts([
      current,
      for (final account in savedAccounts)
        if (account.userId != current.userId &&
            account.email.toLowerCase() != current.email.toLowerCase())
          account,
    ]);
  }

  Future<void> _writeAccounts(List<SavedAccount> accounts) async {
    await _prefs?.setString(
      _accountsKey,
      jsonEncode([for (final account in accounts) account.toJson()]),
    );
  }
}

class SavedAccount {
  const SavedAccount({
    required this.userId,
    required this.email,
    required this.name,
    required this.token,
    this.provider = '',
    this.avatarUrl = '',
  });

  final String userId;
  final String email;
  final String name;
  final String token;
  final String provider;
  final String avatarUrl;

  String get displayName =>
      name.trim().isNotEmpty
          ? name.trim()
          : (email.isNotEmpty
                ? email
                : lookupAppLocalizations(
                    AppLocales.localeOf(AppSettings.instance.localeCode),
                  ).account);

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'email': email,
    'name': name,
    'token': token,
    'provider': provider,
    'avatarUrl': avatarUrl,
  };

  factory SavedAccount.fromJson(Map<String, dynamic> json) => SavedAccount(
    userId: json['userId']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    token: json['token']?.toString() ?? '',
    provider: json['provider']?.toString() ?? '',
    avatarUrl: json['avatarUrl']?.toString() ?? '',
  );
}
