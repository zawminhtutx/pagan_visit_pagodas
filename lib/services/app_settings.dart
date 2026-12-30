import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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
  static const _voiceGuidanceKey = 'voice_guidance_enabled';
  static const _blogTemplateKey = 'trip_blog_template';
  static const _blogMusicKey = 'trip_blog_music';
  static const _apiUrlKey = 'api_base_url';
  static const _tokenKey = 'auth_token';
  static const _refreshTokenKey = 'auth_refresh_token';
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
  static const _localDataOwnerKey = 'local_data_owner_id';
  static const _pushEnabledKey = 'push_notifications_enabled';
  static const _pushAskedKey = 'push_permission_asked';
  static const _pushTokenKey = 'push_fcm_token';
  static const _pushDeviceIdKey = 'push_device_id';
  static const _defaultVisibilityKey = 'default_post_visibility';
  static const defaultApiBaseUrl =
      'https://travel-note-4cr8.onrender.com/api/v1';

  SharedPreferences? _prefs;
  // Access/refresh tokens + saved-account tokens live in platform
  // secure storage (Android Keystore), never plain SharedPreferences.
  final _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  String _authToken = '';
  String _refreshToken = '';
  List<SavedAccount> _savedAccounts = const [];

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    try {
      _authToken = await _secure.read(key: _tokenKey) ?? '';
      _refreshToken = await _secure.read(key: _refreshTokenKey) ?? '';
      final storedAccounts = await _secure.read(key: _accountsKey);
      _savedAccounts = _parseAccounts(storedAccounts);
      // Clean duplicates saved by older builds out of secure storage,
      // not just out of the in-memory list.
      if (storedAccounts != null &&
          storedAccounts.isNotEmpty &&
          jsonEncode([for (final a in _savedAccounts) a.toJson()]) !=
              storedAccounts) {
        await _secure.write(
          key: _accountsKey,
          value: jsonEncode([for (final a in _savedAccounts) a.toJson()]),
        );
      }
      // One-time migration from plain SharedPreferences, then erase.
      final legacyToken = _prefs?.getString(_tokenKey) ?? '';
      if (_authToken.isEmpty && legacyToken.isNotEmpty) {
        _authToken = legacyToken;
        await _secure.write(key: _tokenKey, value: legacyToken);
      }
      final legacyAccounts = _prefs?.getString(_accountsKey);
      if (_savedAccounts.isEmpty && legacyAccounts != null) {
        _savedAccounts = _parseAccounts(legacyAccounts);
        if (_savedAccounts.isNotEmpty) {
          await _secure.write(key: _accountsKey, value: legacyAccounts);
        }
      }
    } catch (_) {
      // Secure storage unavailable: stay logged out rather than
      // falling back to plaintext token storage.
      _authToken = '';
      _refreshToken = '';
      _savedAccounts = const [];
    }
    await _prefs?.remove(_tokenKey);
    await _prefs?.remove(_accountsKey);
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

  /// Offline voice guidance during a trip (every 1 km + turns).
  /// On by default; the mute toggles on the live map / trip
  /// settings / Settings turn it off.
  bool get voiceGuidanceEnabled =>
      _prefs?.getBool(_voiceGuidanceKey) ?? true;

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

  String get apiBaseUrl {
    final stored = _prefs?.getString(_apiUrlKey) ?? defaultApiBaseUrl;
    // HTTPS only: a stored http:// base would send the auth token
    // in cleartext, so fall back to the default.
    return stored.toLowerCase().startsWith('https://')
        ? stored
        : defaultApiBaseUrl;
  }

  String get authToken => _authToken;

  String get refreshToken => _refreshToken;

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

  /// Stable per-account key for on-device data/photos. The server user
  /// id is preferred; when a session has no id (older/Google sessions
  /// whose token carries none), the email keys the data instead of
  /// falling back to the shared guest bucket — that fallback made every
  /// such account share one profile file and one photo file, so
  /// switching Gmail kept showing the previous account's photos.
  String get accountKey {
    if (!isLoggedIn) return '';
    if (authUserId.isNotEmpty) return authUserId;
    return authEmail.trim().toLowerCase();
  }

  String get authProvider => _prefs?.getString(_providerKey) ?? '';

  /// Who last wrote the on-device journey/profile data: a user id, '' for
  /// guest use, or null when it was never recorded (install from before
  /// per-account local data). JourneyStore uses this to decide whether
  /// guest data may be claimed by a newly signed-in account; data last
  /// written by a different account must never be claimed.
  String? get localDataOwnerId => _prefs?.getString(_localDataOwnerKey);

  Future<void> setLocalDataOwnerId(String userId) async {
    await _prefs?.setString(_localDataOwnerKey, userId);
  }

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

  Future<void> setVoiceGuidanceEnabled(bool value) async {
    await _prefs?.setBool(_voiceGuidanceKey, value);
    notifyListeners();
  }

  /// Trip-blog presentation choices (template / music track ids,
  /// see trip_blog_style.dart). Free defaults; premium ids are only
  /// stored after the upsell, never applied silently.
  String get blogTemplateId => _prefs?.getString(_blogTemplateKey) ?? '';

  String get blogMusicId => _prefs?.getString(_blogMusicKey) ?? '';

  Future<void> setBlogTemplateId(String id) async {
    await _prefs?.setString(_blogTemplateKey, id);
    notifyListeners();
  }

  Future<void> setBlogMusicId(String id) async {
    await _prefs?.setString(_blogMusicKey, id);
    notifyListeners();
  }

  Future<void> setHideAccountEmail(bool value) async {
    await _prefs?.setBool(_hideEmailKey, value);
    notifyListeners();
  }

  /// Push notification choice: null = never chosen (ask once after
  /// sign-in), true/false = the Settings toggle state.
  bool? get pushNotificationsChoice => _prefs?.getBool(_pushEnabledKey);

  bool get pushNotificationsEnabled => pushNotificationsChoice ?? false;

  Future<void> setPushNotificationsEnabled(bool value) async {
    await _prefs?.setBool(_pushEnabledKey, value);
    notifyListeners();
  }

  bool get pushPermissionAsked => _prefs?.getBool(_pushAskedKey) ?? false;

  Future<void> setPushPermissionAsked(bool value) async {
    await _prefs?.setBool(_pushAskedKey, value);
  }

  /// Last FCM token registered for this device (for unregistering on
  /// logout / toggle off, when Firebase may not hand it back).
  String get pushToken => _prefs?.getString(_pushTokenKey) ?? '';

  Future<void> setPushToken(String token) async {
    if (token.isEmpty) {
      await _prefs?.remove(_pushTokenKey);
    } else {
      await _prefs?.setString(_pushTokenKey, token);
    }
  }

  /// Stable per-install id sent with the device token so the backend
  /// can replace this device's token instead of piling up rows.
  String get pushDeviceId => _prefs?.getString(_pushDeviceIdKey) ?? '';

  Future<void> setPushDeviceId(String id) async {
    await _prefs?.setString(_pushDeviceIdKey, id);
  }

  /// Cached copy of the server-side default post visibility
  /// (PUBLIC/FRIENDS/PRIVATE) so the compose screen can apply it
  /// instantly; refreshed whenever account settings load/save.
  String get defaultPostVisibility {
    final stored = _prefs?.getString(_defaultVisibilityKey) ?? '';
    return const ['PUBLIC', 'FRIENDS', 'PRIVATE'].contains(stored)
        ? stored
        : 'PUBLIC';
  }

  Future<void> setDefaultPostVisibility(String value) async {
    await _prefs?.setString(_defaultVisibilityKey, value.toUpperCase());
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
    final trimmed = value.trim();
    if (!trimmed.toLowerCase().startsWith('https://')) return;
    await _prefs?.setString(_apiUrlKey, trimmed);
    notifyListeners();
  }

  List<SavedAccount> get savedAccounts => _savedAccounts;

  static List<SavedAccount> _parseAccounts(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return dedupeAccounts([
        for (final item in decoded)
          if (item is Map)
            SavedAccount.fromJson(Map<String, dynamic>.from(item)),
      ].where((item) => item.token.isNotEmpty).toList());
    } catch (_) {
      return const [];
    }
  }

  List<SavedAccount> get otherAccounts {
    return [
      for (final account in savedAccounts)
        if (!_isCurrentAccount(account)) account,
    ];
  }

  /// True when [account] is the signed-in account. Empty ids/emails never
  /// match: two accounts that both lack an id are not the same account,
  /// and matching on '' used to leak one account's saved avatar/name into
  /// another.
  bool _isCurrentAccount(SavedAccount account) =>
      _sameAccount(account, userId: authUserId, email: authEmail);

  static bool _sameAccount(
    SavedAccount account, {
    required String userId,
    required String email,
  }) {
    if (userId.isNotEmpty && account.userId == userId) return true;
    if (email.isNotEmpty &&
        account.email.toLowerCase() == email.toLowerCase()) {
      return true;
    }
    return false;
  }

  /// Collapses duplicate saved accounts, keeping the first (most
  /// recently remembered) entry and filling its empty fields from the
  /// duplicates it absorbs. Two entries are the same account when a
  /// user id, email or token matches, or when neither has an email
  /// and the name and avatar are identical — older/Google sessions
  /// could be remembered again under a fresh user id with no email,
  /// which piled the same account up in the switcher.
  static List<SavedAccount> dedupeAccounts(List<SavedAccount> accounts) {
    final result = <SavedAccount>[];
    for (final account in accounts) {
      final index = result.indexWhere(
        (kept) => _isDuplicateAccount(kept, account),
      );
      if (index < 0) {
        result.add(account);
      } else {
        result[index] = _mergeAccount(result[index], account);
      }
    }
    return result;
  }

  static bool _isDuplicateAccount(SavedAccount a, SavedAccount b) {
    if (a.userId.isNotEmpty && a.userId == b.userId) return true;
    if (a.email.isNotEmpty &&
        a.email.toLowerCase() == b.email.toLowerCase()) {
      return true;
    }
    if (a.token.isNotEmpty && a.token == b.token) return true;
    return a.email.isEmpty &&
        b.email.isEmpty &&
        a.name.trim().isNotEmpty &&
        a.name.trim().toLowerCase() == b.name.trim().toLowerCase() &&
        a.avatarUrl == b.avatarUrl;
  }

  static SavedAccount _mergeAccount(SavedAccount kept, SavedAccount dup) {
    String fill(String value, String fallback) =>
        value.isNotEmpty ? value : fallback;
    return SavedAccount(
      userId: fill(kept.userId, dup.userId),
      email: fill(kept.email, dup.email),
      name: fill(kept.name, dup.name),
      token: fill(kept.token, dup.token),
      refreshToken: fill(kept.refreshToken, dup.refreshToken),
      provider: fill(kept.provider, dup.provider),
      avatarUrl: fill(kept.avatarUrl, dup.avatarUrl),
    );
  }

  Future<void> setSession({
    required String token,
    required String email,
    String name = '',
    String? provider,
    String? userId,
    String avatarUrl = '',
    bool replaceAvatar = false,
    String refreshToken = '',
  }) async {
    // A different token/email means a different account is signing in
    // (sign-up, sign-in or account switch). The previous account's user
    // id/provider must not survive into the new session: callers that
    // only refresh the display name pass the same token/email and keep
    // them, but a new identity without an explicit userId derives it
    // from the new token instead of inheriting the old account's id.
    final identityChanged =
        token != authToken ||
        email.toLowerCase() != authEmail.toLowerCase();
    _authToken = token;
    if (refreshToken.isNotEmpty) _refreshToken = refreshToken;
    await _secure.write(key: _tokenKey, value: token);
    if (refreshToken.isNotEmpty) {
      await _secure.write(key: _refreshTokenKey, value: refreshToken);
    }
    await _prefs?.setString(_emailKey, email);
    await _prefs?.setString(_nameKey, name);
    if (provider != null) {
      await _prefs?.setString(_providerKey, provider);
    } else if (identityChanged) {
      await _prefs?.remove(_providerKey);
    }
    if (userId != null && userId.isNotEmpty) {
      await _prefs?.setString(_userIdKey, userId);
    } else if (identityChanged) {
      final derived = userIdFromToken(token);
      if (derived.isNotEmpty) {
        await _prefs?.setString(_userIdKey, derived);
      } else {
        await _prefs?.remove(_userIdKey);
      }
    }
    await _rememberCurrent(avatarUrl: avatarUrl, replaceAvatar: replaceAvatar);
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
      refreshToken: account.refreshToken,
    );
  }

  Future<void> rememberAccount({
    String avatarUrl = '',
    bool replaceAvatar = false,
  }) => _rememberCurrent(avatarUrl: avatarUrl, replaceAvatar: replaceAvatar);

  Future<void> clearSession({bool forgetCurrent = false}) async {
    if (forgetCurrent) {
      final id = authUserId;
      final email = authEmail.toLowerCase();
      await _writeAccounts([
        for (final account in savedAccounts)
          if (!_sameAccount(account, userId: id, email: email)) account,
      ]);
    }
    _authToken = '';
    _refreshToken = '';
    await _secure.delete(key: _tokenKey);
    await _secure.delete(key: _refreshTokenKey);
    await _prefs?.remove(_tokenKey);
    await _prefs?.remove(_emailKey);
    await _prefs?.remove(_nameKey);
    await _prefs?.remove(_userIdKey);
    await _prefs?.remove(_providerKey);
    await _prefs?.remove(_reactionsKey);
    notifyListeners();
  }

  Future<void> clearAllSessions() async {
    _savedAccounts = const [];
    await _secure.delete(key: _accountsKey);
    await _prefs?.remove(_accountsKey);
    await clearSession();
  }

  Future<void> _rememberCurrent({
    String avatarUrl = '',
    bool replaceAvatar = false,
  }) async {
    if (authToken.isEmpty) return;
    final id = authUserId;
    final email = authEmail;
    var photo = avatarUrl;
    // replaceAvatar: the caller refetched the profile from the server,
    // so an empty avatar really means this account has none — do not
    // resurrect the stale saved photo in the account switcher.
    if (photo.isEmpty && !replaceAvatar) {
      for (final account in savedAccounts) {
        if (_sameAccount(account, userId: id, email: email)) {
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
      refreshToken: _refreshToken,
      provider: authProvider,
      avatarUrl: photo,
    );
    await _writeAccounts([
      current,
      for (final account in savedAccounts)
        // replaceAvatar: the server said this account has no photo, so
        // drop its duplicates instead of letting the merge in
        // _writeAccounts resurrect the stale avatar from one of them.
        if (!replaceAvatar || !_isDuplicateAccount(current, account))
          account,
    ]);
  }

  Future<void> _writeAccounts(List<SavedAccount> accounts) async {
    accounts = dedupeAccounts(accounts);
    _savedAccounts = accounts;
    await _secure.write(
      key: _accountsKey,
      value: jsonEncode([for (final account in accounts) account.toJson()]),
    );
  }
}

class SavedAccount {
  const SavedAccount({
    required this.userId,
    required this.email,
    required this.name,
    required this.token,
    this.refreshToken = '',
    this.provider = '',
    this.avatarUrl = '',
  });

  final String userId;
  final String email;
  final String name;
  final String token;
  final String refreshToken;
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
    'refreshToken': refreshToken,
    'provider': provider,
    'avatarUrl': avatarUrl,
  };

  factory SavedAccount.fromJson(Map<String, dynamic> json) => SavedAccount(
    userId: json['userId']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    token: json['token']?.toString() ?? '',
    refreshToken: json['refreshToken']?.toString() ?? '',
    provider: json['provider']?.toString() ?? '',
    avatarUrl: json['avatarUrl']?.toString() ?? '',
  );
}
