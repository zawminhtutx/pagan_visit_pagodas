import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/account_settings.dart';
import 'package:bagan_pilgrimage/models/premium.dart';
import 'package:bagan_pilgrimage/models/business_place.dart';
import 'package:bagan_pilgrimage/models/app_notification.dart';
import 'package:bagan_pilgrimage/models/pagoda.dart';
import 'package:bagan_pilgrimage/models/city_catalog.dart';
import 'package:bagan_pilgrimage/models/country_catalog.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/models/ybs.dart';
import 'package:bagan_pilgrimage/models/transit.dart';
import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/models/community.dart';
import 'package:bagan_pilgrimage/models/feedback.dart';
import 'package:bagan_pilgrimage/models/place_duplicate.dart';
import 'package:bagan_pilgrimage/models/place_submission.dart';
import 'package:bagan_pilgrimage/models/place_review.dart';
import 'package:bagan_pilgrimage/models/place_state.dart';
import 'package:bagan_pilgrimage/models/personal_transit.dart';
import 'package:bagan_pilgrimage/models/social.dart';
import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/models/travel_stats.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/trip_video_job.dart';
import 'package:bagan_pilgrimage/models/user_journey.dart';
import 'package:bagan_pilgrimage/models/user_profile.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/network_status.dart';

class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
    this.isOffline = false,
    this.code,
    this.details,
  });
  final String message;
  final int? statusCode;

  /// Full decoded error body when the server sent one. Journey sync
  /// reads the server's current version/etag (and data, when sent)
  /// from a 409 conflict body to pull-merge and retry once.
  final Map<String, dynamic>? details;

  bool get isConflict => statusCode == 409;

  /// Machine-readable server error code when sent (e.g.
  /// `PREMIUM_REQUIRED` when a free trip passes its media limit).
  final String? code;

  bool get isPremiumRequired =>
      isPremiumRequiredError(code: code, message: message);

  /// True when the server rejected the stored session (401):
  /// expired/revoked token, or a pre-refresh legacy token the
  /// server no longer accepts. Callers show a login prompt
  /// instead of the raw server "Unauthorized" text.
  bool get isUnauthorized => statusCode == 401;

  /// True when the failure is simply "no internet": [message] is
  /// the localized internet-required notice, safe to show as-is
  /// for any online-only action (post, friend, like/comment,
  /// account, shared place, correction).
  final bool isOffline;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  final _settings = AppSettings.instance;
  final _http = http.Client();

  bool get isLoggedIn => _settings.authToken.isNotEmpty;

  /// Online-only actions fail fast with a clear notice instead of
  /// hanging on a 50s timeout or a generic server error when the
  /// device has no network. Background sync/queues already treat
  /// any [ApiException] as "retry later", so this is safe there.
  Future<void> _ensureOnline() async {
    // Re-check before blocking, so a stale offline reading never
    // refuses an action the network could actually serve.
    if (NetworkStatus.instance.offline &&
        !await NetworkStatus.instance.refresh()) {
      throw ApiException(l10n.internetRequired, isOffline: true);
    }
  }

  /// A request that died on the wire while the device is offline
  /// is reported as internet-required; otherwise it stays a
  /// server-connection error.
  Future<ApiException> _connectionError(String fallback) async {
    if (!await NetworkStatus.instance.refresh()) {
      return ApiException(l10n.internetRequired, isOffline: true);
    }
    return ApiException(fallback);
  }

  Uri _uri(String path) {
    final base = _settings.apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) {
      throw ApiException('Settings တွင် server လိပ်စာ ထည့်ပါ။');
    }
    final suffix = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$base$suffix');
  }

  /// Makes a server media URL loadable: backends may return a
  /// relative path (`/uploads/...`) instead of an absolute URL, and
  /// every image/video widget only renders http(s) URLs — a relative
  /// moment URL therefore looked like the photo/video was gone.
  /// Resolved against the API origin (scheme + host + port).
  String resolveMediaUrl(String raw) {
    final url = raw.trim();
    if (url.isEmpty || url.startsWith('http://') || url.startsWith('https://') || url.startsWith('data:') || url.startsWith('file:')) {
      return url;
    }
    final base = Uri.tryParse(_settings.apiBaseUrl);
    if (base == null || base.host.isEmpty) return url;
    final path = url.startsWith('/') ? url : '/$url';
    return '${base.scheme}://${base.host}${base.hasPort ? ':${base.port}' : ''}$path';
  }

  TripMedia _withResolvedUrl(TripMedia moment) =>
      moment.remoteUrl.isEmpty
          ? moment
          : moment.copyWith(remoteUrl: resolveMediaUrl(moment.remoteUrl));

  Map<String, String> _headers({
    bool auth = true,
    bool jsonBody = false,
    Map<String, String>? extra,
  }) => {
    if (jsonBody) 'Content-Type': 'application/json',
    'Accept': 'application/json',
    'User-Agent': 'com.baganpilgrimage.bagan_pilgrimage',
    if (auth && _settings.authToken.isNotEmpty)
      'Authorization': 'Bearer ${_settings.authToken}',
    ...?extra,
  };

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    String? name,
  }) => _auth('/auth/register', {
    'email': email,
    'password': password,
    if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
  });

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) => _auth('/auth/login', {'email': email, 'password': password});

  Future<Map<String, dynamic>> loginGoogle({
    String? idToken,
    String? accessToken,
  }) => _auth('/auth/google', {
    if (idToken != null && idToken.isNotEmpty) 'idToken': idToken,
    if (accessToken != null && accessToken.isNotEmpty) 'accessToken': accessToken,
  });

  Future<void> logout() async {
    // Unregister push first, while the auth token still works.
    try {
      await unregisterDeviceToken();
    } catch (_) {}
    try {
      await _send(
        'POST',
        '/auth/logout',
        body: {'refreshToken': _settings.refreshToken},
      );
    } catch (_) {}
    await _settings.clearSession();
  }

  Future<bool>? _refreshing;

  /// Rotates the refresh token once (shared by concurrent 401s).
  Future<bool> _refreshSession() {
    return _refreshing ??= () async {
      try {
        final refresh = _settings.refreshToken;
        if (refresh.isEmpty) return false;
        final response = await _http
            .post(
              _uri('/auth/refresh'),
              headers: _headers(auth: false, jsonBody: true),
              body: jsonEncode({'refreshToken': refresh}),
            )
            .timeout(const Duration(seconds: 50));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          return false;
        }
        final decoded = jsonDecode(response.body);
        if (decoded is! Map) return false;
        final token = decoded['token']?.toString() ?? '';
        if (token.isEmpty) return false;
        await _settings.setSession(
          token: token,
          refreshToken: decoded['refreshToken']?.toString() ?? '',
          email: _settings.authEmail,
          name: _settings.authName,
          provider: _settings.authProvider,
          userId: _settings.authUserId,
        );
        return true;
      } catch (_) {
        return false;
      } finally {
        _refreshing = null;
      }
    }();
  }

  static const sessionExpiredMessage =
      'Login သက်တမ်းကုန်သွားပါပြီ။ login ပြန်ဝင်ပါ။';

  /// A 401 on an authenticated request that refresh could not
  /// rescue means the stored token is dead (expired, revoked, or
  /// a legacy token from before refresh tokens existed). Clear
  /// it so the app stops claiming to be logged in, and surface
  /// a Burmese login prompt instead of raw "Unauthorized" —
  /// Saved Trips showed exactly that after the JWT-expiry
  /// security change rejected old tokens.
  Future<ApiException> _sessionExpiredError() async {
    if (_settings.authToken.isNotEmpty) {
      await _settings.clearSession();
    }
    return ApiException(
      sessionExpiredMessage,
      statusCode: 401,
      code: 'SESSION_EXPIRED',
    );
  }

  /// Multipart uploads cannot be replayed after a refresh (the
  /// file body is consumed), so on 401: refresh once — success
  /// means the next manual retry works with the new token;
  /// failure means the session is dead and is cleared.
  Future<void> _throwIfUnauthorized(int statusCode) async {
    if (statusCode != 401) return;
    if (await _refreshSession()) {
      throw ApiException(
        'Login သက်တမ်း အသစ်လဲပြီးပါပြီ။ နောက်တစ်ခါ ကြိုးစားပါ။',
        statusCode: 401,
        code: 'SESSION_REFRESHED',
      );
    }
    throw await _sessionExpiredError();
  }

  /// Register this device's FCM token for push notifications.
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
    required String deviceId,
  }) async {
    if (token.isEmpty || !isLoggedIn) return;
    await _send(
      'POST',
      '/me/device-tokens',
      body: {'token': token, 'platform': platform, 'deviceId': deviceId},
    );
  }

  /// Remove this device's FCM token (logout / push toggle off).
  /// Defaults to the stored token; no-op when there is none.
  Future<void> unregisterDeviceToken([String? token]) async {
    final value = (token == null || token.isEmpty)
        ? _settings.pushToken
        : token;
    if (value.isEmpty || !isLoggedIn) return;
    await _send(
      'DELETE',
      '/me/device-tokens',
      body: {'token': value, 'deviceId': _settings.pushDeviceId},
    );
  }


  Future<Map<String, dynamic>> getJourney() async {
    final decoded = await _send('GET', '/me/journey');
    return decoded;
  }

  /// Pushes the journey snapshot. When the server provided a
  /// [baseVersion]/[etag] on the preceding pull, they are sent back
  /// (body `baseVersion`, `X-Journey-Version`, and `If-Match` for a
  /// server-issued etag) so a backend with optimistic concurrency
  /// can answer 409 instead of silently overwriting a newer copy
  /// from another device. An older backend ignores the extra
  /// field/headers, so this is safe before that backend ships.
  Future<Map<String, dynamic>> putJourney(
    AppUserData data, {
    int? baseVersion,
    String? etag,
  }) async {
    return _send(
      'PUT',
      '/me/journey',
      body: {
        'data': data.toJson(),
        'clientUpdatedAt': DateTime.now().toUtc().toIso8601String(),
        if (baseVersion != null) 'baseVersion': baseVersion,
      },
      extraHeaders: {
        if (baseVersion != null) 'X-Journey-Version': '$baseVersion',
        if (etag != null && etag.isNotEmpty) 'If-Match': etag,
      },
    );
  }

  Future<List<Map<String, dynamic>>> myPlaces({String cityId = ''}) async {
    final suffix = cityId.isEmpty
        ? '/me/places'
        : '/me/places?cityId=${Uri.encodeQueryComponent(cityId)}';
    return _sendList('GET', suffix);
  }

  Future<Map<String, dynamic>> upsertUserPlace(Map<String, dynamic> place) {
    final body = {
      'clientId': place['id']?.toString() ?? place['clientId']?.toString() ?? '',
      'cityId': place['cityId']?.toString() ?? '',
      'mmName': place['mmName']?.toString() ?? '',
      'engName': place['engName']?.toString() ?? '',
      'kind': place['kind']?.toString() ?? 'other',
      'description': place['description']?.toString() ?? '',
      'latitude': place['latitude'],
      'longitude': place['longitude'],
      if (place['images'] is List) 'images': place['images'],
    };
    return _send('POST', '/me/places', body: body);
  }

  Future<void> deleteUserPlace(String id) async {
    if (id.isEmpty) return;
    await _send('DELETE', '/me/places/$id');
  }

  Future<List<Map<String, dynamic>>> sharedPlaces({
    String cityId = '',
    String kind = '',
    String q = '',
  }) async {
    final params = <String, String>{
      if (cityId.isNotEmpty) 'cityId': cityId,
      if (kind.isNotEmpty) 'kind': kind,
      if (q.isNotEmpty) 'q': q,
    };
    final query = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    return _sendList('GET', '/places$query', auth: isLoggedIn);
  }

  Future<Map<String, dynamic>?> publishSharedPlaceIfVisible(
    Map<String, dynamic> place,
  ) async {
    // Trip points belong to their trip unit, never published as
    // individual shared places.
    if (Pagoda.fromLocalJson(place).isTripPoint) return null;
    final visibility = place['visibility']?.toString() ?? '';
    if (visibility != 'PUBLIC' && visibility != 'FRIENDS') return null;
    if (!isLoggedIn) return null;
    return publishSharedPlace(place);
  }

  /// Publish a shared place. The response may include a
  /// `possibleDuplicates` array (same shape as [checkPlaceDuplicates]) —
  /// warning only, the place is already published.
  Future<Map<String, dynamic>> publishSharedPlace(Map<String, dynamic> place) {
    return _send(
      'POST',
      '/places',
      body: {
        'clientId':
            place['id']?.toString() ?? place['clientId']?.toString() ?? '',
        'cityId': place['cityId']?.toString() ?? '',
        'mmName': place['mmName']?.toString() ?? '',
        'engName': place['engName']?.toString() ?? '',
        'kind': place['kind']?.toString() ?? 'other',
        'description': place['description']?.toString() ?? '',
        'latitude': place['latitude'],
        'longitude': place['longitude'],
        'visibility': place['visibility']?.toString() ?? 'PUBLIC',
        if (place['images'] is List) 'images': place['images'],
      },
    );
  }

  Future<Map<String, dynamic>> updateSharedPlace(
    String id,
    Map<String, dynamic> place,
  ) {
    return _send('PATCH', '/places/$id', body: {
      'mmName': place['mmName']?.toString() ?? '',
      'engName': place['engName']?.toString() ?? '',
      'kind': place['kind']?.toString() ?? 'other',
      'description': place['description']?.toString() ?? '',
      'latitude': place['latitude'],
      'longitude': place['longitude'],
      'visibility': place['visibility'] ?? 'PUBLIC',
      if (place['images'] is List) 'images': place['images'],
    });
  }

  Future<void> deleteSharedPlace(String id) async {
    if (id.isEmpty) return;
    await _send('DELETE', '/places/$id');
  }

  /// Post/share a personal transit line to friends or public.
  /// Online + login only; re-sharing the same line updates the same
  /// server copy (upsert by clientId). [visibility] is 'FRIENDS' or
  /// 'PUBLIC' (all logged-in users, never guests).
  Future<SharedTransitLine> publishSharedTransitLine(
    PersonalTransitLine line,
    String visibility,
  ) async {
    final decoded = await _send(
      'POST',
      '/transit-lines',
      body: {
        'clientId': line.id,
        'cityId': line.cityId,
        'name': line.name,
        'mode': line.mode,
        if (line.colorValue != null) 'colorValue': line.colorValue,
        'stops': [for (final stop in line.stops) stop.toJson()],
        'visibility': visibility,
      },
    );
    return SharedTransitLine.fromJson(decoded);
  }

  /// Shared transit lines visible to me in [cityId]: public lines,
  /// friends' FRIENDS lines, and my own. Login required.
  Future<List<SharedTransitLine>> sharedTransitLines({
    String cityId = '',
    String q = '',
  }) async {
    final params = <String, String>{
      if (cityId.isNotEmpty) 'cityId': cityId,
      if (q.isNotEmpty) 'q': q,
    };
    final query = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    final rows = await _sendList('GET', '/transit-lines$query');
    return [for (final row in rows) SharedTransitLine.fromJson(row)];
  }

  /// Withdraw a share (visibility PRIVATE) without deleting the
  /// personal line on this device.
  Future<void> unshareTransitLine(String sharedId) async {
    if (sharedId.isEmpty) return;
    await _send(
      'PATCH',
      '/transit-lines/${Uri.encodeComponent(sharedId)}',
      body: {'visibility': 'PRIVATE'},
    );
  }

  /// Delete the server copy of a shared line entirely.
  Future<void> deleteSharedTransitLine(String sharedId) async {
    if (sharedId.isEmpty) return;
    await _send('DELETE', '/transit-lines/${Uri.encodeComponent(sharedId)}');
  }

  /// One shared place by server id (notification deep link fallback).
  Future<Pagoda> sharedPlaceById(String id) async {
    final decoded = await _send('GET', '/places/$id', auth: isLoggedIn);
    if ((decoded['id']?.toString() ?? '').isEmpty) {
      throw ApiException('နေရာကို ရှာမတွေ့ပါ။');
    }
    return Pagoda.fromSharedJson(decoded);
  }

  /// Possible duplicates of a place about to be published (နေရာထပ်မထပ်
  /// စစ်ရန်, roadmap item 7). Warning only: callers must not block
  /// publishing when this throws (old backend, offline, ...).
  Future<List<PlaceDuplicate>> checkPlaceDuplicates({
    required String cityId,
    required double lat,
    required double lng,
    required String name,
  }) async {
    final params = <String, String>{
      if (cityId.isNotEmpty) 'cityId': cityId,
      'lat': lat.toString(),
      'lng': lng.toString(),
      if (name.isNotEmpty) 'name': name,
    };
    final query = Uri(queryParameters: params).query;
    final raw = await _request(
      'GET',
      '/places/duplicates?$query',
      auth: isLoggedIn,
    );
    if (raw is Map) return PlaceDuplicate.listFrom(raw['duplicates']);
    return PlaceDuplicate.listFrom(raw);
  }

  /// Report a shared place (နေရာ တိုင်ကြားရန်). Login required.
  /// [reason] is a [PlaceReportReason.apiValue]; [detail] is optional.
  Future<void> reportPlace(String id, String reason, [String? detail]) async {
    await _send(
      'POST',
      '/places/${Uri.encodeComponent(id)}/report',
      body: {
        'reason': reason,
        if (detail != null && detail.trim().isNotEmpty)
          'detail': detail.trim(),
      },
    );
  }

  // Add Location submissions (နေရာအသစ် တင်သွင်းမှု). Login required.
  // PRIVATE/FRIENDS publish immediately to that audience; PUBLIC is
  // PENDING until an admin approves it. Paths are relative to the
  // /api/v1 base, i.e. POST /api/v1/place-submissions etc.
  Future<PlaceSubmission> submitPlaceSubmission(
    Map<String, dynamic> body,
  ) async {
    final raw = await _request('POST', '/place-submissions', body: body);
    if (raw is Map) {
      return PlaceSubmission.fromJson(Map<String, dynamic>.from(raw));
    }
    throw ApiException('Server တုံ့ပြန်ချက် ပုံစံမမှန်ပါ။');
  }

  Future<List<PlaceSubmission>> myPlaceSubmissions() async {
    final raw = await _request('GET', '/place-submissions/mine');
    return _resolvedSubmissions(raw);
  }

  /// Submissions visible to me (audience-filtered by the server:
  /// my PRIVATE, friends' FRIENDS, approved PUBLIC).
  Future<List<PlaceSubmission>> approvedPlaceSubmissions({
    String cityId = '',
  }) async {
    final suffix = cityId.isEmpty
        ? '/place-submissions/approved'
        : '/place-submissions/approved?cityId=${Uri.encodeQueryComponent(cityId)}';
    final raw = await _request('GET', suffix);
    return _resolvedSubmissions(raw);
  }

  List<PlaceSubmission> _resolvedSubmissions(dynamic raw) => [
    for (final item in PlaceSubmission.listFrom(raw))
      PlaceSubmission(
        id: item.id,
        name: item.name,
        engName: item.engName,
        kind: item.kind,
        cityId: item.cityId,
        cityName: item.cityName,
        countryId: item.countryId,
        latitude: item.latitude,
        longitude: item.longitude,
        description: item.description,
        address: item.address,
        phone: item.phone,
        openingHours: item.openingHours,
        photoUrls: [for (final url in item.photoUrls) resolveMediaUrl(url)],
        videoUrls: [for (final url in item.videoUrls) resolveMediaUrl(url)],
        visibility: item.visibility,
        status: item.status,
        adminNote: item.adminNote,
        authorId: item.authorId,
        authorName: item.authorName,
      ),
  ];

  /// Upload one Add Location photo/video and return its public URL.
  /// Reuses the existing media upload (the story-media multipart
  /// endpoint is the app's generic file->URL upload; there is no
  /// presigned flow), so place media lands in the same R2 storage.
  Future<String> uploadPlaceMedia({
    required String filePath,
    required bool isVideo,
  }) async {
    final uploaded = await uploadStoryMedia(
      filePath: filePath,
      isVideo: isVideo,
    );
    return resolveMediaUrl(uploaded.mediaUrl);
  }

  /// In-app notifications, newest first (သူငယ်ချင်း နေရာမျှဝေမှု အပါအဝင်).
  Future<List<AppNotification>> notifications() async {
    final rows = await _sendList('GET', '/notifications');
    return [for (final row in rows) AppNotification.fromJson(row)];
  }

  Future<int> notificationUnreadCount() async {
    if (!isLoggedIn) return 0;
    final decoded = await _send('GET', '/notifications/unread-count');
    final count = decoded['unreadCount'];
    return count is num ? count.toInt() : 0;
  }

  Future<void> markNotificationRead(String id) async {
    if (id.isEmpty) return;
    await _send('POST', '/notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _send('POST', '/notifications/read-all');
  }

  /// My want-to-go / visited marks from the server (roadmap item 5).
  Future<List<PlaceState>> myPlaceStates({
    String cityId = '',
    PlaceStateKind? state,
  }) async {
    final params = <String, String>{
      if (cityId.isNotEmpty) 'cityId': cityId,
      if (state != null) 'state': state.apiValue,
    };
    final query = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    final rows = await _sendList('GET', '/me/place-states$query');
    return [for (final row in rows) PlaceState.fromJson(row)];
  }

  /// Set or unset one mark. Unsetting sends value:false; the server keeps a
  /// tombstone so a stale device cannot resurrect the mark on sync.
  Future<PlaceState?> setPlaceState({
    required String cityId,
    required String placeId,
    required PlaceStateKind state,
    required bool value,
    String sharedPlaceId = '',
    DateTime? clientUpdatedAt,
  }) async {
    final decoded = await _send(
      'PUT',
      '/me/place-states',
      body: {
        'cityId': cityId,
        'placeId': placeId,
        'state': state.apiValue,
        'value': value,
        if (sharedPlaceId.isNotEmpty) 'sharedPlaceId': sharedPlaceId,
        if (clientUpdatedAt != null)
          'clientUpdatedAt': clientUpdatedAt.toUtc().toIso8601String(),
      },
    );
    final row = decoded['state'];
    return row is Map
        ? PlaceState.fromJson(Map<String, dynamic>.from(row))
        : null;
  }

  /// Bulk-push local marks and get my full server list back for merging.
  /// Each entry is {cityId, placeId, state, value, clientUpdatedAt}.
  Future<List<PlaceState>> syncPlaceStates(
    List<Map<String, dynamic>> entries,
  ) async {
    final decoded = await _send(
      'POST',
      '/me/place-states/sync',
      body: {'states': entries},
    );
    final rows = decoded['states'];
    return [
      for (final row in rows as List? ?? const [])
        if (row is Map) PlaceState.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// Accepted friends' marks — for one place when [placeId] is given
  /// ("သူငယ်ချင်း ဘယ်သူတွေ သွားချင် / ရောက်ပြီးလဲ"), otherwise a list.
  /// Blocked users and non-visible shared places are excluded server-side.
  Future<List<PlaceState>> friendPlaceStates({
    String cityId = '',
    String placeId = '',
    PlaceStateKind? state,
  }) async {
    final params = <String, String>{
      if (cityId.isNotEmpty) 'cityId': cityId,
      if (placeId.isNotEmpty) 'placeId': placeId,
      if (state != null) 'state': state.apiValue,
    };
    final query = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    final rows = await _sendList('GET', '/friend-place-states$query');
    return [for (final row in rows) PlaceState.fromJson(row)];
  }

  Future<List<Map<String, dynamic>>> myRoutes({String cityId = ''}) async {
    final suffix = cityId.isEmpty
        ? '/me/routes'
        : '/me/routes?cityId=${Uri.encodeQueryComponent(cityId)}';
    return _sendList('GET', suffix);
  }

  Future<Map<String, dynamic>> upsertUserRoute(Map<String, dynamic> route) {
    return _send(
      'POST',
      '/me/routes',
      body: {
        'clientId':
            route['id']?.toString() ?? route['clientId']?.toString() ?? '',
        'cityId': route['cityId']?.toString() ?? '',
        'name': route['name']?.toString() ?? '',
        'description': route['description']?.toString() ?? '',
        'placeIds': [
          for (final id in route['placeIds'] as List? ?? const []) id.toString(),
        ],
        // The trip unit: embedded start/middle/end points sync with
        // the route, not as individual places.
        if (route['waypoints'] is List) 'waypoints': route['waypoints'],
        if ((route['sourcePostId']?.toString() ?? '').isNotEmpty)
          'sourcePostId': route['sourcePostId'].toString(),
      },
    );
  }

  Future<void> deleteUserRoute(String id) async {
    if (id.isEmpty) return;
    await _send('DELETE', '/me/routes/$id');
  }

  Future<UserProfileData> getProfile() async {
    final decoded = await _send('GET', '/me/profile');
    return UserProfileData.fromJson(decoded);
  }

  /// Premium plan config (`GET /premium/config`): admin-editable
  /// price + free per-trip limits. Public, but the auth header is
  /// sent when signed in like every other call. Callers cache the
  /// result (PremiumService) — never hardcode the price in UI.
  Future<PremiumConfig> premiumConfig() async {
    final decoded = await _send('GET', '/premium/config');
    return PremiumConfig.fromJson(decoded);
  }

  /// The signed-in user's Premium status (`GET /me/premium`),
  /// including the current config. Requires auth.
  Future<PremiumStatus> myPremium() async {
    final decoded = await _send('GET', '/me/premium');
    return PremiumStatus.fromJson(decoded);
  }

  /// Sponsored business listings (`GET /business-places?city=`):
  /// active, unexpired paid listings only, login-required. Callers
  /// go through BusinessPlacesService, which turns guest/offline/
  /// old-backend failures into an empty list.
  Future<List<BusinessPlace>> businessPlaces({String city = ''}) async {
    final query = city.trim().isEmpty
        ? ''
        : '?${Uri(queryParameters: {'city': city.trim()}).query}';
    final decoded = await _send('GET', '/business-places$query');
    return BusinessPlace.parseList(decoded)
        .map(
          (place) => place.hasPhoto
              ? BusinessPlace(
                  id: place.id,
                  name: place.name,
                  category: place.category,
                  latitude: place.latitude,
                  longitude: place.longitude,
                  city: place.city,
                  country: place.country,
                  phone: place.phone,
                  photoUrl: resolveMediaUrl(place.photoUrl),
                  description: place.description,
                  paidUntil: place.paidUntil,
                  active: place.active,
                )
              : place,
        )
        .toList();
  }

  /// Redeem an admin-issued Premium package code (1/2/3 months).
  /// Returns the new status incl. expiry; throws [ApiException]
  /// (PACKAGE_CODE_INVALID / _USED / _REVOKED) for a bad code.
  Future<PremiumStatus> redeemPremiumCode(String code) async {
    final decoded = await _send(
      'POST',
      '/me/premium/redeem',
      body: {'code': code.trim()},
    );
    return PremiumStatus.fromJson(decoded);
  }

  /// Send a Premium purchase request: package [months] (1/2/3),
  /// paid by transfer to the admin KPay/WavePay number. The admin
  /// approves it in admin-web, which activates Premium. Throws
  /// [ApiException] PURCHASE_REQUEST_PENDING if one is pending.
  Future<PremiumPurchaseRequest> createPremiumPurchaseRequest({
    required int months,
    required String paymentMethod,
    String? payerPhone,
    String? transactionRef,
  }) async {
    final decoded = await _send(
      'POST',
      '/me/premium/purchase-requests',
      body: {
        'months': months,
        'paymentMethod': paymentMethod,
        if (payerPhone != null && payerPhone.trim().isNotEmpty)
          'payerPhone': payerPhone.trim(),
        if (transactionRef != null && transactionRef.trim().isNotEmpty)
          'transactionRef': transactionRef.trim(),
      },
    );
    return PremiumPurchaseRequest.fromJson(decoded);
  }

  /// Cancel my still-pending purchase request.
  Future<void> cancelPremiumPurchaseRequest(String id) async {
    await _send('DELETE', '/me/premium/purchase-requests/$id');
  }

  Future<UserProfileData> patchProfile(UserProfileData profile) async {
    final decoded = await _send('PATCH', '/me/profile', body: profile.toApiBody());
    return UserProfileData.fromJson(decoded);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _send(
      'POST',
      '/me/password',
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
  }

  /// Server-side privacy + notification preferences.
  Future<AccountSettingsData> getAccountSettings() async {
    final decoded = await _send('GET', '/me/settings');
    final data = AccountSettingsData.fromJson(decoded);
    await _settings.setDefaultPostVisibility(data.defaultPostVisibility);
    return data;
  }

  Future<AccountSettingsData> patchAccountSettings(
    Map<String, dynamic> patch,
  ) async {
    final decoded = await _send('PATCH', '/me/settings', body: patch);
    final data = decoded.isEmpty
        ? AccountSettingsData.fromJson(patch)
        : AccountSettingsData.fromJson(decoded);
    await _settings.setDefaultPostVisibility(data.defaultPostVisibility);
    return data;
  }

  /// Users I have blocked.
  Future<List<SocialUser>> blockedUsers() async {
    final raw = await _request('GET', '/me/blocked');
    final rows = raw is List
        ? raw
        : raw is Map
        ? (raw['blocked'] ?? raw['users'] ?? raw['items'] ?? const [])
        : const [];
    return [
      for (final row in rows as List)
        if (row is Map) SocialUser.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  Future<void> unblockUser(String userId) async {
    await _send('DELETE', '/me/blocks/${Uri.encodeComponent(userId)}');
  }

  /// Full export of my data as JSON (download/share from Settings).
  Future<Map<String, dynamic>> exportMyData() => _send('GET', '/me/export');

  Future<void> deactivateAccount() async {
    await _send('POST', '/me/deactivate');
  }

  Future<void> deleteAccount() async {
    await _send('DELETE', '/me/account');
  }

  /// Developer-team feedback. [screenshotDataUri] is an optional
  /// `data:image/jpeg;base64,...` screenshot from the gallery, the same
  /// media shape posts already use.
  Future<Map<String, dynamic>> submitFeedback({
    required FeedbackCategory category,
    required String message,
    String? screenshotDataUri,
    required String appVersion,
    required String platform,
    required String deviceInfo,
  }) {
    return _send('POST', '/feedback', body: {
      'category': category.apiValue,
      'message': message,
      if (screenshotDataUri != null && screenshotDataUri.isNotEmpty)
        'screenshot': screenshotDataUri,
      'appVersion': appVersion,
      'platform': platform,
      'deviceInfo': deviceInfo,
    });
  }

  /// Feedback the signed-in user already sent, newest first as returned.
  Future<List<FeedbackItem>> myFeedback() async {
    final items = await _sendList('GET', '/me/feedback');
    return [for (final item in items) FeedbackItem.fromJson(item)];
  }

  Future<List<CityCatalog>> catalogs({String countryId = ''}) async {
    final suffix = countryId.isEmpty
        ? '/catalogs'
        : '/catalogs?countryId=${Uri.encodeQueryComponent(countryId)}';
    final items = await _sendList('GET', suffix);
    return [for (final item in items) CityCatalog.fromJson(item)];
  }

  /// Travel countries for the country -> city picker (နိုင်ငံ ရွေးရန်).
  /// Throws on an old backend without the endpoint; callers fall back to
  /// the built-in Myanmar-only list.
  Future<List<TravelCountry>> countries() async {
    final items = await _sendList('GET', '/countries');
    return [
      for (final item in items)
        if ((item['id']?.toString() ?? '').isNotEmpty)
          TravelCountry.fromJson(item),
    ];
  }

  /// Lightweight city summaries of one country for the picker.
  Future<List<TripCity>> citiesByCountry(String countryId) async {
    final items = await _sendList(
      'GET',
      '/countries/${Uri.encodeComponent(countryId)}/cities',
    );
    return [
      for (final item in items)
        if ((item['id']?.toString() ?? '').isNotEmpty)
          TripCity(
            id: item['id'].toString(),
            mmName: item['mmName']?.toString() ?? '',
            engName: item['engName']?.toString() ?? '',
            latitude: (item['latitude'] as num?)?.toDouble() ?? 0,
            longitude: (item['longitude'] as num?)?.toDouble() ?? 0,
            countryId: item['countryId']?.toString().isNotEmpty == true
                ? item['countryId'].toString()
                : countryId,
            available: true,
          ),
    ];
  }

  Future<Map<String, dynamic>> ybsVersion() async {
    return _send('GET', '/cities/yangon/ybs/version', auth: true);
  }

  /// Yangon YBS bus routes — any logged-in user can read; login required.
  Future<List<YbsRouteSummary>> ybsRoutes({String query = ''}) async {
    final suffix = query.trim().isEmpty
        ? '/cities/yangon/ybs/routes'
        : '/cities/yangon/ybs/routes?q=${Uri.encodeQueryComponent(query.trim())}';
    final decoded = await _send('GET', suffix, auth: true);
    return [
      for (final raw in decoded['routes'] as List? ?? const [])
        if (raw is Map)
          YbsRouteSummary.fromJson(Map<String, dynamic>.from(raw)),
    ];
  }

  Future<YbsRouteDetail> ybsRoute(int id) async {
    final decoded = await _send(
      'GET',
      '/cities/yangon/ybs/routes/$id',
      auth: true,
    );
    final route = decoded['route'];
    if (route is! Map) throw ApiException('YBS route not found');
    return YbsRouteDetail.fromJson(Map<String, dynamic>.from(route));
  }

  Future<List<YbsStop>> ybsStops({String query = '', int? routeId}) async {
    final params = <String>[
      if (query.trim().isNotEmpty)
        'q=${Uri.encodeQueryComponent(query.trim())}',
      if (routeId != null) 'routeId=$routeId',
    ];
    final suffix = params.isEmpty
        ? '/cities/yangon/ybs/stops'
        : '/cities/yangon/ybs/stops?${params.join('&')}';
    final decoded = await _send('GET', suffix, auth: true);
    return [
      for (final raw in decoded['stops'] as List? ?? const [])
        if (raw is Map) YbsStop.fromJson(Map<String, dynamic>.from(raw)),
    ];
  }

  /// Cities that have admin transit lines (`GET /transit/cities`),
  /// so a newly added city (e.g. Mandalay) surfaces without an app
  /// update. Login required like every transit endpoint; callers
  /// fall back to the seeded Yangon/Bangkok/Prague cards on any
  /// failure (guest, offline, old backend without the endpoint).
  Future<List<TransitCityIndexEntry>> transitCities() async {
    final decoded = await _send('GET', '/transit/cities', auth: true);
    return parseTransitCityIndex(decoded);
  }

  /// Bangkok / Prague public-transport lines — any logged-in user can
  /// read; login required (401 for guests), like Yangon YBS. Callers
  /// fail soft while the backend transit endpoints roll out.
  Future<Map<String, dynamic>> transitVersion(String cityId) async {
    final decoded = await _send(
      'GET',
      '/cities/${Uri.encodeComponent(cityId)}/transit/version',
      auth: true,
    );
    return decoded;
  }

  Future<List<TransitRouteSummary>> transitRoutes(
    String cityId, {
    String query = '',
  }) async {
    final base = '/cities/${Uri.encodeComponent(cityId)}/transit/routes';
    final suffix = query.trim().isEmpty
        ? base
        : '$base?q=${Uri.encodeQueryComponent(query.trim())}';
    final raw = await _request('GET', suffix, auth: true);
    final list = raw is Map ? raw['routes'] : raw;
    return [
      for (final item in list as List? ?? const [])
        if (item is Map)
          TransitRouteSummary.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Future<TransitRouteDetail> transitRoute(String cityId, String id) async {
    final raw = await _request(
      'GET',
      '/cities/${Uri.encodeComponent(cityId)}/transit/routes/'
      '${Uri.encodeComponent(id)}',
      auth: true,
    );
    final route = raw is Map ? (raw['route'] ?? raw) : null;
    if (route is! Map) throw ApiException('Transit route not found');
    return TransitRouteDetail.fromJson(Map<String, dynamic>.from(route));
  }

  Future<List<TransitStop>> transitStops(
    String cityId, {
    String query = '',
    String routeId = '',
  }) async {
    final params = <String>[
      if (query.trim().isNotEmpty)
        'q=${Uri.encodeQueryComponent(query.trim())}',
      if (routeId.isNotEmpty)
        'routeId=${Uri.encodeQueryComponent(routeId)}',
    ];
    final base = '/cities/${Uri.encodeComponent(cityId)}/transit/stops';
    final suffix = params.isEmpty ? base : '$base?${params.join('&')}';
    final raw = await _request('GET', suffix, auth: true);
    final list = raw is Map ? raw['stops'] : raw;
    return [
      for (final item in list as List? ?? const [])
        if (item is Map)
          TransitStop.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  /// Recommended Myanmar places — login required for every endpoint;
  /// guests never call these (Explore shows a login prompt instead).
  Future<RecommendedVersion> recommendedPlacesVersion() async {
    final decoded = await _send(
      'GET',
      '/recommended-places/version',
      auth: true,
    );
    return RecommendedVersion.fromJson(decoded);
  }

  Future<List<RecommendedCity>> recommendedCities() async {
    final raw = await _request(
      'GET',
      '/recommended-places/cities',
      auth: true,
    );
    return RecommendedCity.listFrom(raw);
  }

  Future<List<RecommendedPlace>> recommendedPlaces({
    String cityId = '',
    String query = '',
  }) async {
    final params = <String, String>{
      if (cityId.isNotEmpty) 'cityId': cityId,
      if (query.trim().isNotEmpty) 'q': query.trim(),
    };
    final suffix = params.isEmpty
        ? '/recommended-places'
        : '/recommended-places?${Uri(queryParameters: params).query}';
    final raw = await _request('GET', suffix, auth: true);
    return RecommendedPlace.listFrom(raw);
  }

  Future<RecommendedPlace> recommendedPlace(String id) async {
    final raw = await _request(
      'GET',
      '/recommended-places/${Uri.encodeComponent(id)}',
      auth: true,
    );
    final place = RecommendedPlace.fromResponse(raw);
    if (place == null) throw ApiException('Recommended place not found');
    return place;
  }

  // Community corrections / ratings / comments / recommendations.
  // Login required (any logged-in user). Callers fail soft with empty
  // states while the backend endpoints roll out.
  String _communityQuery(String targetType, String targetId) =>
      'targetType=${Uri.encodeQueryComponent(targetType)}'
      '&targetId=${Uri.encodeQueryComponent(targetId)}';

  Future<RatingSummary> communityRating(
    String targetType,
    String targetId,
  ) async {
    final decoded = await _send(
      'GET',
      '/ratings?${_communityQuery(targetType, targetId)}',
    );
    return RatingSummary.fromJson(decoded);
  }

  Future<RatingSummary> rateCommunityTarget(
    String targetType,
    String targetId,
    int stars,
  ) async {
    final decoded = await _send(
      'PUT',
      '/ratings',
      body: {'targetType': targetType, 'targetId': targetId, 'stars': stars},
    );
    return RatingSummary.fromJson(decoded);
  }

  Future<List<CommunityComment>> communityComments(
    String targetType,
    String targetId,
  ) async {
    final raw = await _request(
      'GET',
      '/comments?${_communityQuery(targetType, targetId)}',
    );
    return [
      for (final item in communityListFrom(raw, const ['comments']))
        CommunityComment.fromJson(item, myUserId: _settings.authUserId),
    ];
  }

  Future<CommunityComment> addCommunityComment(
    String targetType,
    String targetId,
    String text,
  ) async {
    final decoded = await _send(
      'POST',
      '/comments',
      body: {'targetType': targetType, 'targetId': targetId, 'text': text},
    );
    final body = decoded['comment'] is Map
        ? Map<String, dynamic>.from(decoded['comment'] as Map)
        : decoded;
    return CommunityComment.fromJson(body, myUserId: _settings.authUserId);
  }

  Future<void> deleteCommunityComment(String commentId) async {
    await _send(
      'DELETE',
      '/comments/${Uri.encodeComponent(commentId)}',
    );
  }

  Future<List<UserRecommendation>> communityRecommendations(
    String targetType,
    String targetId,
  ) async {
    final raw = await _request(
      'GET',
      '/recommendations?${_communityQuery(targetType, targetId)}',
    );
    return [
      for (final item in communityListFrom(raw, const ['recommendations']))
        UserRecommendation.fromJson(item),
    ];
  }

  /// Propose a correction to a recommended place/city or a YBS route.
  /// The admin approves it on the backend; only then does it become
  /// the official data.
  Future<CorrectionProposal> proposeCorrection({
    required String targetType,
    required String targetId,
    required Map<String, dynamic> changes,
    required String reason,
  }) async {
    final decoded = await _send(
      'POST',
      '/corrections',
      body: {
        'targetType': targetType,
        'targetId': targetId,
        'changes': changes,
        'reason': reason,
      },
    );
    final body = decoded['correction'] is Map
        ? Map<String, dynamic>.from(decoded['correction'] as Map)
        : decoded;
    return CorrectionProposal.fromJson(body);
  }

  Future<List<CorrectionProposal>> myCorrections() async {
    final raw = await _request('GET', '/me/corrections');
    return [
      for (final item in communityListFrom(raw, const ['corrections']))
        CorrectionProposal.fromJson(item),
    ];
  }

  Future<List<TravelPost>> publicFeed() async {
    final items = await _sendList(
      'GET',
      '/feed/public?include=place_reviews,reshares',
      auth: isLoggedIn,
    );
    return _parseFeedItems(items);
  }

  Future<List<TravelPost>> friendsFeed() async {
    final items = await _sendList(
      'GET',
      '/feed/friends?include=place_reviews,reshares',
    );
    return _parseFeedItems(items);
  }

  /// Attached blog-video URLs may arrive relative, like moment URLs.
  TravelPost _withResolvedBlogVideo(TravelPost post) =>
      post.blogVideoUrl.isEmpty
      ? post
      : post.copyWith(blogVideoUrl: resolveMediaUrl(post.blogVideoUrl));

  /// Feed items are trips (type 'trip' or absent, existing shape) merged
  /// with place posts (type 'place_review') and auto trip-replay clips
  /// (type 'clip' / kind 'trip_replay'). Unknown types are skipped so a
  /// future backend item kind cannot break the feed on older builds.
  List<TravelPost> _parseFeedItems(List<Map<String, dynamic>> items) => [
    for (final item in items)
      if (item['type'] == null ||
          item['type'].toString().isEmpty ||
          item['type'].toString() == 'trip' ||
          item['type'].toString() == 'place_review' ||
          item['type'].toString() == 'trip_reshare' ||
          item['type'].toString() == 'clip' ||
          item['type'].toString() == 'trip_replay' ||
          item['kind']?.toString() == 'trip_replay')
        _withResolvedBlogVideo(TravelPost.fromFeedItem(item)),
  ];

  Future<List<TravelPost>> myTrips() async {
    final items = await _sendList('GET', '/trips');
    return [
      for (final item in items)
        _withResolvedBlogVideo(TravelPost.fromServerTrip(item)),
    ];
  }

  /// One server trip/post by id (notification tap opens the post).
  Future<TravelPost> tripPostById(String tripId) async {
    final decoded = await _send('GET', '/trips/$tripId');
    final body = decoded['trip'] is Map
        ? Map<String, dynamic>.from(decoded['trip'] as Map)
        : decoded;
    if ((body['id']?.toString() ?? '').isEmpty) {
      throw ApiException('Post ကို ရှာမတွေ့ပါ။');
    }
    return _withResolvedBlogVideo(TravelPost.fromServerTrip(body));
  }

  Future<void> likeTrip(String tripId) async {
    await _send('POST', '/trips/$tripId/like');
  }

  Future<void> unlikeTrip(String tripId) async {
    await _send('DELETE', '/trips/$tripId/like');
  }

  /// One emoji per user per post, enforced on the server: tapping the
  /// same emoji again removes it, a different emoji replaces it.
  Future<({bool liked, String reaction, int likeCount})> reactTrip(
    String tripId,
    String reaction,
  ) async {
    final decoded = await _send(
      'POST',
      '/trips/$tripId/like',
      body: {'reaction': reaction},
    );
    return (
      liked: decoded['liked'] == true,
      reaction: decoded['reaction']?.toString() ?? '',
      likeCount: (decoded['likeCount'] as num?)?.toInt() ?? 0,
    );
  }

  /// Facebook-style reshare: reference the original trip post on my
  /// timeline/friends/public. The server enforces that the chosen
  /// audience is never wider than the original post's visibility.
  /// Returns the new share count.
  Future<int> reshareTrip(
    String tripId, {
    required PostVisibility visibility,
    String caption = '',
  }) async {
    final decoded = await _send(
      'POST',
      '/trips/$tripId/reshare',
      body: {
        'visibility': visibility.apiValue,
        if (caption.trim().isNotEmpty) 'caption': caption.trim(),
      },
    );
    return (decoded['shareCount'] as num?)?.toInt() ?? 0;
  }

  Future<int> unshareTrip(String tripId) async {
    final decoded = await _send('DELETE', '/trips/$tripId/reshare');
    return (decoded['shareCount'] as num?)?.toInt() ?? 0;
  }

  /// Saved Trips bookmark: reference to the original post (a
  /// friend's shared post or my own), never a copy.
  Future<void> saveTrip(String tripId) async {
    await _send('POST', '/trips/$tripId/save');
  }

  Future<void> unsaveTrip(String tripId) async {
    await _send('DELETE', '/trips/$tripId/save');
  }

  /// My bookmarked trip posts, newest save first. The server
  /// re-checks visibility, so a post made private afterwards (or
  /// an unfriended/blocked author) drops out of the list.
  Future<List<TravelPost>> savedTrips() async {
    final items = await _sendList('GET', '/me/saved-trips');
    return _parseFeedItems(items);
  }

  Future<void> updatePost({
    required String tripId,
    String? title,
    String? caption,
    String? visibility,
  }) async {
    await _send(
      'PATCH',
      '/trips/$tripId/post',
      body: {
        if (title != null) 'title': title,
        if (caption != null) 'caption': caption,
        if (visibility != null) 'visibility': visibility,
      },
    );
  }

  Future<void> deleteTrip(String tripId) async {
    await _send('DELETE', '/trips/$tripId');
  }

  Future<void> addTripMedia(String tripId, PostMedia media) async {
    await _send(
      'POST',
      '/trips/$tripId/media',
      body: {
        'url': media.url,
        'type': media.isVideo ? 'VIDEO' : 'IMAGE',
      },
    );
  }

  // Trip photo/video moments ("replay moments") contract:
  //   POST   /trips/:id/media          multipart file + metadata fields
  //   GET    /trips/:id/media          list of moments
  //   DELETE /trips/:id/media/:mediaId
  // Moment fields: id, clientId, type (photo|video), url, capturedAt,
  // lat, lng, caption, durationSec. The older addTripMedia above is the
  // post-publishing flow (JSON url, IMAGE|VIDEO) and stays as is.
  // Responses are read tolerantly (bare object/list or wrapped under
  // media/data/items) so the app keeps working while the backend
  // shape settles; failures leave moments queued locally.

  /// Uploads one moment file with its metadata. Returns the server
  /// moment (id/url filled in). [clientId] inside the fields makes a
  /// retry after a lost response idempotent on the server side.
  Future<TripMedia> uploadTripMoment({
    required String serverTripId,
    required TripMedia moment,
    required String filePath,
  }) async {
    await _ensureOnline();
    final uri = _uri('/trips/$serverTripId/media');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(_headers());
    request.fields.addAll(moment.toServerFields());
    // Keep the real extension: a gallery .mov sent as moment.mp4 can
    // be rejected/misread by the server's type detection.
    final dot = filePath.lastIndexOf('.');
    final ext = dot >= 0 ? filePath.substring(dot + 1).toLowerCase() : '';
    final safeExt = RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext)
        ? ext
        : (moment.isVideo ? 'mp4' : 'jpg');
    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        filePath,
        filename: 'moment.$safeExt',
        contentType: MediaType(
          moment.isVideo ? 'video' : 'image',
          switch (safeExt) {
            'jpg' || 'jpeg' => 'jpeg',
            'mov' => 'quicktime',
            _ => safeExt,
          },
        ),
      ),
    );
    late http.Response response;
    try {
      // Timeout scales with file size (~100 KB/s floor, so a 40 MiB
      // video on a slow link gets ~7 min instead of dying at 3 min
      // and restarting from zero on every retry).
      final sizeMb = (moment.sizeBytes ?? 0) / (1024 * 1024);
      final timeoutSec = (60 + sizeMb * 10).clamp(180, 600).round();
      final streamed = await request.send().timeout(
        Duration(seconds: timeoutSec),
      );
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      throw await _connectionError(
        'Server ချိတ်ဆက်မရပါ။ လိပ်စာနှင့် ကွန်ရက်ကို စစ်ပါ။',
      );
    }
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        throw ApiException('Server တုံ့ပြန်ချက် ပုံစံမမှန်ပါ။');
      }
    }
    await _throwIfUnauthorized(response.statusCode);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiError(decoded, response.statusCode);
    }
    final map = _momentMapFrom(decoded);
    if (map.isEmpty) {
      // Upload accepted but nothing usable came back: mark synced with
      // what we know rather than re-uploading the file forever. The
      // next GET fills in id/url.
      return moment.copyWith(syncPending: false);
    }
    final server = _withResolvedUrl(TripMedia.fromServerJson(map));
    return moment.mergedWithServer(
      server.copyWith(
        serverId: server.serverId,
        remoteUrl: server.remoteUrl,
      ),
    );
  }

  Future<List<TripMedia>> tripMoments(String serverTripId) async {
    final raw = await _request('GET', '/trips/$serverTripId/media');
    final List<dynamic> items = switch (raw) {
      final List<dynamic> list => list,
      final Map map =>
        (map['media'] ?? map['items'] ?? map['data']) as List<dynamic>? ??
            const <dynamic>[],
      _ => const <dynamic>[],
    };
    return [
      for (final item in items)
        if (item is Map)
          _withResolvedUrl(
            TripMedia.fromServerJson(Map<String, dynamic>.from(item)),
          ),
    ];
  }

  Future<void> deleteTripMoment(String serverTripId, String mediaId) async {
    await _send('DELETE', '/trips/$serverTripId/media/$mediaId');
  }

  // Server-rendered trip video ("Create Video") contract:
  //   POST /trips/:tripId/video-jobs {style: standard|premium}
  //        -> 201 {job}; premium style is 403 when not Premium
  //   GET  /trips/:tripId/video-jobs -> {jobs: [...]}
  //   GET  /video-jobs/:id           -> {job}
  // Paths are relative to the /api/v1 base like every other call,
  // and go through _request, so auth + 401 refresh + the offline
  // fast-fail (ApiException.isOffline) apply unchanged.

  TripVideoJob _videoJobFrom(dynamic raw) {
    final map = raw is Map ? (raw['job'] ?? raw) : null;
    if (map is! Map) throw ApiException('Server တုံ့ပြန်ချက် ပုံစံမမှန်ပါ။');
    final job = TripVideoJob.fromJson(Map<String, dynamic>.from(map));
    return job.videoUrl.isEmpty
        ? job
        : job.copyWith(videoUrl: resolveMediaUrl(job.videoUrl));
  }

  Future<TripVideoJob> createTripVideoJob(
    String serverTripId, {
    required String style,
  }) async {
    final raw = await _request(
      'POST',
      '/trips/${Uri.encodeComponent(serverTripId)}/video-jobs',
      body: {'style': style},
    );
    return _videoJobFrom(raw);
  }

  Future<List<TripVideoJob>> tripVideoJobs(String serverTripId) async {
    final raw = await _request(
      'GET',
      '/trips/${Uri.encodeComponent(serverTripId)}/video-jobs',
    );
    final List<dynamic> items = switch (raw) {
      final List<dynamic> list => list,
      final Map map => (map['jobs'] ?? map['items']) as List<dynamic>? ??
          const <dynamic>[],
      _ => const <dynamic>[],
    };
    final jobs = [
      for (final item in items)
        if (item is Map) _videoJobFrom(item),
    ];
    // Newest first, whatever order the server used.
    jobs.sort(
      (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
        a.createdAt ?? DateTime(0),
      ),
    );
    return jobs;
  }

  Future<TripVideoJob> videoJob(String jobId) async {
    final raw = await _request(
      'GET',
      '/video-jobs/${Uri.encodeComponent(jobId)}',
    );
    return _videoJobFrom(raw);
  }

  // Auto trip-replay Clips + travel stats contract (backend in
  // flight, read defensively):
  //   GET    /clips            public + own clips (kind trip_replay)
  //   GET    /clips/friends    friends-scope clips
  //   GET    /me/clips         own clips (profile)
  //   DELETE /clips/:id        delete own clip (trip stays)
  //   GET    /me/stats         {totalKm, citiesVisited,
  //                             countriesVisited, tripCount}
  // The backend auto-creates a clip when a trip finishes, mirroring
  // the trip visibility; the app never creates one itself, it only
  // refreshes Clips after finish sync. Every call here may 404 on an
  // older backend — callers treat that as "no clips / local stats".

  Future<List<TravelPost>> clips({required bool following}) async {
    final paths = following
        ? const ['/clips/friends', '/clips?scope=friends']
        : const ['/clips', '/clips/public'];
    return _clipsFromPaths(paths, auth: isLoggedIn);
  }

  Future<List<TravelPost>> myClips() =>
      _clipsFromPaths(const ['/me/clips', '/clips/mine'], auth: true);

  Future<List<TravelPost>> _clipsFromPaths(
    List<String> paths, {
    required bool auth,
  }) async {
    Object? lastError;
    for (final path in paths) {
      try {
        final raw = await _request('GET', path, auth: auth);
        final List<dynamic> items = switch (raw) {
          final List<dynamic> list => list,
          final Map map =>
            (map['clips'] ?? map['items'] ?? map['data']) as List<dynamic>? ??
                const <dynamic>[],
          _ => const <dynamic>[],
        };
        return [
          for (final item in items)
            if (item is Map)
              TravelPost.fromClipJson(Map<String, dynamic>.from(item)),
        ];
      } on ApiException catch (error) {
        lastError = error;
        // Only a missing endpoint is worth trying the next spelling;
        // auth/network failures would fail the same way.
        if (error.statusCode != 404) rethrow;
      }
    }
    throw lastError ?? ApiException('Clips မရရှိပါ။');
  }

  Future<void> deleteClip(TravelPost post) async {
    final clipId = post.clipId;
    if (clipId.isNotEmpty) {
      try {
        await _send('DELETE', '/clips/$clipId');
        return;
      } on ApiException catch (error) {
        if (error.statusCode != 404) rethrow;
      }
    }
    final tripId = post.clipTripId.isNotEmpty
        ? post.clipTripId
        : (post.serverTripId ?? '');
    if (tripId.isEmpty) throw ApiException('Clip ID မရှိပါ။');
    await _send('DELETE', '/trips/$tripId/clip');
  }

  /// Server travel totals, or null when the endpoint is absent /
  /// returns nothing usable. Throws only on network/auth failure;
  /// callers fall back to locally computed stats either way.
  Future<TravelStats?> myStats() async {
    try {
      final raw = await _send('GET', '/me/stats');
      return TravelStats.fromServerJson(raw);
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Uploads the recorded track (with timestamps) for a server trip,
  /// in batches, so replay works on other devices / for other
  /// viewers the trip visibility allows. Points are sampled to at
  /// most 1000, always keeping the first and last.
  Future<void> uploadTrackPoints(
    String serverTripId,
    List<TripTrackPoint> track,
  ) async {
    final valid = [
      for (final point in track)
        if (point.isValid) point,
    ]..sort((a, b) => a.at.compareTo(b.at));
    if (valid.isEmpty) return;
    final sampled = valid.length <= 1000
        ? valid
        : [
            for (var i = 0; i < 1000; i++)
              valid[((i * (valid.length - 1)) / 999).round()],
          ];
    for (var start = 0; start < sampled.length; start += 200) {
      final end = start + 200 > sampled.length
          ? sampled.length
          : start + 200;
      await _send(
        'POST',
        '/trips/$serverTripId/track-points/batch',
        body: {
          'points': [
            for (final point in sampled.sublist(start, end))
              point.toServerJson(),
          ],
        },
      );
    }
  }

  /// Server track points for replaying a trip that is not on this
  /// device. Privacy is the backend's call: a trip the viewer may
  /// not see answers 403/404 and this returns empty (the caller then
  /// replays moments only, never a guessed route).
  Future<List<TripTrackPoint>> tripTrackPoints(String serverTripId) async {
    if (serverTripId.isEmpty) return const [];
    for (final path in [
      '/trips/$serverTripId/track-points',
      '/trips/$serverTripId',
    ]) {
      try {
        final raw = await _request('GET', path, auth: isLoggedIn);
        final List<dynamic> items = switch (raw) {
          final List<dynamic> list => list,
          final Map map =>
            (map['trackPoints'] ??
                    map['points'] ??
                    map['items'] ??
                    map['data'] ??
                    (map['trip'] is Map
                        ? (map['trip'] as Map)['trackPoints']
                        : null))
                as List<dynamic>? ??
                const <dynamic>[],
          _ => const <dynamic>[],
        };
        final points = [
          for (final item in items)
            if (item is Map)
              TripTrackPoint.fromJson(Map<String, dynamic>.from(item)),
        ].where((point) => point.isValid).toList()
          ..sort((a, b) => a.at.compareTo(b.at));
        if (points.isNotEmpty) return points;
      } on ApiException catch (error) {
        if (error.statusCode == 403 || error.statusCode == 404) continue;
        rethrow;
      }
    }
    return const [];
  }

  static Map<String, dynamic> _momentMapFrom(dynamic decoded) {
    if (decoded is! Map) return {};
    final map = Map<String, dynamic>.from(decoded);
    for (final key in const ['media', 'data', 'moment']) {
      final nested = map[key];
      if (nested is Map) return Map<String, dynamic>.from(nested);
    }
    return map;
  }

  StoryItem _withResolvedStoryUrl(StoryItem story) {
    final resolved = resolveMediaUrl(story.mediaUrl);
    if (resolved == story.mediaUrl) return story;
    return StoryItem(
      id: story.id,
      user: story.user,
      mediaUrl: resolved,
      caption: story.caption,
      isVideo: story.isVideo,
      seen: story.seen,
      mine: story.mine,
      visibility: story.visibility,
      createdAt: story.createdAt,
      expiresAt: story.expiresAt,
    );
  }

  Future<List<StoryItem>> stories() async {
    final items = await _sendList('GET', '/stories');
    // Story media may come back as a relative path; image/video
    // widgets only render http(s), so an unresolved URL looked
    // like a static, never-autoplaying cover.
    // Drop expired/empty stories: their media is purged on the
    // server after 24h, so keeping them (e.g. in a long-lived
    // feed state) shows covers that never autoplay or open.
    return [
      for (final item in items)
        _withResolvedStoryUrl(StoryItem.fromJson(item)),
    ].where((story) => story.isPlayable).toList();
  }

  Future<({String mediaUrl, bool isVideo})> uploadStoryMedia({
    required String filePath,
    required bool isVideo,
  }) async {
    await _ensureOnline();
    final uri = _uri('/stories/media');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(_headers());
    request.fields['type'] = isVideo ? 'VIDEO' : 'IMAGE';
    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        filePath,
        filename: isVideo ? 'story.mp4' : 'story.jpg',
        contentType: MediaType(
          isVideo ? 'video' : 'image',
          isVideo ? 'mp4' : 'jpeg',
        ),
      ),
    );
    late http.Response response;
    try {
      final streamed = await request.send().timeout(const Duration(seconds: 120));
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      throw await _connectionError('Story တင်ရန် server ချိတ်ဆက်မရပါ။');
    }
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        throw ApiException('Server တုံ့ပြန်ချက် ပုံစံမမှန်ပါ။');
      }
    }
    await _throwIfUnauthorized(response.statusCode);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map ? decoded['error']?.toString() : null;
      throw ApiException(
        message ?? 'Story တင်မရပါ (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
    final url = decoded is Map ? decoded['mediaUrl']?.toString() ?? '' : '';
    if (url.isEmpty) throw ApiException('Story URL မရရှိပါ။');
    final type = decoded is Map ? decoded['type']?.toString() ?? '' : '';
    return (
      mediaUrl: url,
      isVideo: type == 'VIDEO' || (type != 'IMAGE' && isVideo),
    );
  }

  Future<StoryItem> createStory({
    required String mediaUrl,
    required bool isVideo,
    String caption = '',
    String visibility = 'FRIENDS',
  }) async {
    final decoded = await _send(
      'POST',
      '/stories',
      body: {
        'mediaUrl': mediaUrl,
        'type': isVideo ? 'VIDEO' : 'IMAGE',
        'caption': caption,
        'visibility': visibility,
      },
    );
    return _withResolvedStoryUrl(StoryItem.fromJson(decoded));
  }

  Future<void> viewStory(String storyId) async {
    await _send('POST', '/stories/$storyId/view');
  }

  Future<void> deleteStory(String storyId) async {
    await _send('DELETE', '/stories/$storyId');
  }

  Future<void> followUser(String userId) async {
    await _send('POST', '/follow/$userId');
  }

  Future<void> unfollowUser(String userId) async {
    await _send('DELETE', '/follow/$userId');
  }

  Future<List<SocialUser>> following() async {
    final items = await _sendList('GET', '/following');
    return [for (final item in items) SocialUser.fromJson(item)];
  }

  Future<List<TripComment>> tripComments(String tripId) async {
    final items = await _sendList(
      'GET',
      '/trips/$tripId/comments',
      auth: isLoggedIn,
    );
    return [for (final item in items) TripComment.fromJson(item)];
  }

  Future<TripComment> addComment(String tripId, String text) async {
    final decoded = await _send(
      'POST',
      '/trips/$tripId/comments',
      body: {'text': text},
    );
    return TripComment.fromJson(decoded);
  }


  // Place posts / reviews (နေရာပို့စ်) on a shared place.
  Future<List<PlaceReview>> placeReviews(String placeId) async {
    final items = await _sendList(
      'GET',
      '/places/$placeId/reviews',
      auth: isLoggedIn,
    );
    return [for (final item in items) PlaceReview.fromJson(item)];
  }

  Future<PlaceReview> createPlaceReview(
    String placeId, {
    required String text,
    List<String> images = const [],
    int? rating,
  }) async {
    final decoded = await _send(
      'POST',
      '/places/$placeId/reviews',
      body: {
        'text': text,
        'images': images,
        if (rating != null) 'rating': rating,
      },
    );
    return PlaceReview.fromJson(decoded);
  }

  Future<void> deletePlaceReview(String placeId, String reviewId) async {
    await _send('DELETE', '/places/$placeId/reviews/$reviewId');
  }

  Future<({bool liked, String reaction, int likeCount})> setPlaceReviewLike(
    String placeId,
    String reviewId, {
    required bool liked,
    String? reaction,
  }) async {
    // With a reaction the server toggles: same emoji unlikes, a
    // different emoji replaces it. Without one, plain like/unlike.
    final decoded = await _send(
      liked || reaction != null ? 'POST' : 'DELETE',
      '/places/$placeId/reviews/$reviewId/like',
      body: reaction == null ? null : {'reaction': reaction},
    );
    return (
      liked: decoded['liked'] == true,
      reaction: decoded['reaction']?.toString() ?? '',
      likeCount: (decoded['likeCount'] as num?)?.toInt() ?? 0,
    );
  }

  Future<List<PlaceReviewComment>> placeReviewComments(
    String placeId,
    String reviewId,
  ) async {
    final items = await _sendList(
      'GET',
      '/places/$placeId/reviews/$reviewId/comments',
      auth: isLoggedIn,
    );
    return [for (final item in items) PlaceReviewComment.fromJson(item)];
  }

  Future<PlaceReviewComment> addPlaceReviewComment(
    String placeId,
    String reviewId,
    String text,
  ) async {
    final decoded = await _send(
      'POST',
      '/places/$placeId/reviews/$reviewId/comments',
      body: {'text': text},
    );
    return PlaceReviewComment.fromJson(decoded);
  }

  Future<void> deletePlaceReviewComment(
    String placeId,
    String reviewId,
    String commentId,
  ) async {
    await _send(
      'DELETE',
      '/places/$placeId/reviews/$reviewId/comments/$commentId',
    );
  }

  Future<List<SocialUser>> searchPeople(String query) async {
    final items = await _sendList(
      'GET',
      '/friends/search?q=${Uri.encodeQueryComponent(query)}',
    );
    return [for (final item in items) SocialUser.fromJson(item)];
  }

  Future<List<FriendRequest>> friendRequests() async {
    final items = await _sendList('GET', '/friends/requests');
    return [for (final item in items) FriendRequest.fromJson(item)];
  }

  Future<List<Friendship>> friends() async {
    final items = await _sendList('GET', '/friends');
    return [
      for (final item in items)
        Friendship.fromJson(
          item,
          myId: _settings.authUserId,
          myEmail: _settings.authEmail,
        ),
    ];
  }

  Future<void> sendFriendRequest(String userId) async {
    await _send('POST', '/friends/request', body: {'userId': userId});
  }

  Future<void> acceptFriendRequest(String requestId) async {
    await _send('POST', '/friends/requests/$requestId/accept');
  }

  Future<void> declineFriendRequest(String requestId) async {
    await _send('POST', '/friends/requests/$requestId/decline');
  }

  /// Requests I sent and can still cancel.
  Future<List<FriendRequest>> sentFriendRequests() async {
    final items = await _sendList('GET', '/friends/requests/sent');
    return [for (final item in items) FriendRequest.fromJson(item)];
  }

  Future<void> cancelFriendRequest(String requestId) async {
    await _send('DELETE', '/friends/requests/$requestId');
  }

  /// Incoming pending count for the friends badge. Best-effort: an
  /// older backend without the endpoint just shows no badge.
  Future<int> friendRequestCount() async {
    try {
      final decoded = await _send('GET', '/friends/requests/count');
      final count = decoded['incoming'] ?? decoded['pendingCount'];
      return count is num ? count.toInt() : 0;
    } catch (_) {
      return 0;
    }
  }

  /// Contact suggestions. Only SHA-256 hashes (computed on-device)
  /// are sent; see contact_suggestions.dart for the privacy model.
  Future<List<SocialUser>> contactMatches({
    required List<String> emailHashes,
    required List<String> phoneHashes,
  }) async {
    final items = await _sendList(
      'POST',
      '/friends/contact-matches',
      body: {'emailHashes': emailHashes, 'phoneHashes': phoneHashes},
    );
    return [for (final item in items) SocialUser.fromJson(item)];
  }

  /// Own discovery settings: phone (for contact matching), private
  /// profile, discoverable-by-contacts opt-out.
  Future<Map<String, dynamic>> friendDiscoverySettings() =>
      _send('GET', '/me/profile');

  Future<Map<String, dynamic>> updateFriendDiscoverySettings({
    String? phone,
    bool? isPrivate,
    bool? discoverableByContacts,
  }) => _send(
    'PATCH',
    '/me/profile',
    body: {
      if (phone != null) 'phone': phone,
      if (isPrivate != null) 'isPrivate': isPrivate,
      if (discoverableByContacts != null)
        'discoverableByContacts': discoverableByContacts,
    },
  );

  Future<String> createTrip({
    required String title,
    required String mode,
  }) async {
    final created = await _send(
      'POST',
      '/trips',
      body: {'title': title, 'mode': mode},
    );
    final id = created['id']?.toString() ?? '';
    if (id.isEmpty) throw ApiException('ခရီးစဉ် ID မရရှိပါ။');
    return id;
  }

  Future<void> startTrip(String tripId) async {
    await _send('POST', '/trips/$tripId/start');
  }

  // "Start a trip from here" contract. Paths are relative to the API base
  // URL, which already ends in /api/v1, so these are
  // POST /api/v1/trips/start, POST /api/v1/trips/:id/finish,
  // POST /api/v1/trips/:id/cancel and GET /api/v1/me/trips/active.
  // Note this is distinct from the older POST /trips/:id/start above,
  // which starts a trip that was already created with POST /trips.

  /// Creates and starts a trip in one call. [clientId] is the local trip
  /// id, so retrying after a lost response does not duplicate the trip.
  /// Returns the server trip id from the response.
  Future<String> startTripFromHere({
    required String clientId,
    required String title,
    required DateTime startedAt,
    double? startLat,
    double? startLng,
    String startPlaceName = '',
    String visibility = 'PRIVATE',
    String? mode,
  }) async {
    final created = await _send(
      'POST',
      '/trips/start',
      body: {
        'clientId': clientId,
        'title': title,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'startLat': ?startLat,
        'startLng': ?startLng,
        'startPlaceName': startPlaceName,
        'visibility': visibility,
        // Backend TravelMode value; omitted only by old callers, in
        // which case the server default applies.
        'mode': ?mode,
      },
    );
    final id = serverTripIdFrom(created);
    if (id.isEmpty) throw ApiException('ခရီးစဉ် ID မရရှိပါ။');
    return id;
  }

  Future<void> finishTripFromHere(
    String serverTripId, {
    required DateTime endedAt,
    double? endLat,
    double? endLng,
    String endPlaceName = '',
    String? visibility,
  }) async {
    await _send(
      'POST',
      '/trips/$serverTripId/finish',
      body: {
        'endedAt': endedAt.toUtc().toIso8601String(),
        'endLat': ?endLat,
        'endLng': ?endLng,
        'endPlaceName': endPlaceName,
        // Confirmed at the finish share prompt; applied by the
        // backend in the same update that completes the trip,
        // before the auto Clip is created.
        'visibility': ?visibility,
      },
    );
  }

  Future<void> cancelTripFromHere(String serverTripId) async {
    await _send('POST', '/trips/$serverTripId/cancel', body: const {});
  }

  /// The server's active trip for this user, or an empty map when there
  /// is none. The trip may be the body itself or nested under a
  /// trip/data/active key; callers normalise with [activeTripFrom].
  Future<Map<String, dynamic>> activeTripFromHere() {
    return _send('GET', '/me/trips/active');
  }

  /// Extracts a server trip id from a start/active response, tolerating
  /// `{id}`, `{tripId}`, `{trip: {id}}` and `{data: {id}}` shapes.
  static String serverTripIdFrom(Map<String, dynamic> response) {
    final trip = activeTripFrom(response);
    return trip['id']?.toString() ?? trip['tripId']?.toString() ?? '';
  }

  /// Normalises an active-trip response to the trip map itself.
  static Map<String, dynamic> activeTripFrom(Map<String, dynamic> response) {
    for (final key in const ['trip', 'data', 'active']) {
      final nested = response[key];
      if (nested is Map) return Map<String, dynamic>.from(nested);
    }
    return response;
  }

  Future<Map<String, dynamic>> startLiveBroadcast({
    required String tripId,
    required PostVisibility visibility,
    double? latitude,
    double? longitude,
  }) {
    return _send(
      'POST',
      '/trips/$tripId/live/broadcast',
      body: {
        'visibility': visibility.apiValue == 'FRIENDS' ? 'FRIENDS' : 'PUBLIC',
        'latitude': ?latitude,
        'longitude': ?longitude,
      },
    );
  }

  Future<void> updateLiveLocation({
    required String sessionId,
    required double latitude,
    required double longitude,
  }) async {
    await _send(
      'PATCH',
      '/live/$sessionId/location',
      body: {'latitude': latitude, 'longitude': longitude},
    );
  }

  Future<void> endLive(String sessionId) async {
    await _send('POST', '/live/$sessionId/end');
  }

  Future<List<LiveSharePoint>> publicLive() async {
    final items = await _sendList('GET', '/live/public', auth: true);
    return [for (final item in items) LiveSharePoint.fromJson(item)];
  }

  Future<List<LiveSharePoint>> friendsLive() async {
    final items = await _sendList('GET', '/live/friends');
    return [for (final item in items) LiveSharePoint.fromJson(item)];
  }

  Future<String> publishTrip(TravelPost post) async {
    final created = await _send(
      'POST',
      '/trips',
      body: {
        'title': post.title,
        'mode': post.apiMode,
        'caption': post.caption,
      },
    );
    final id = created['id']?.toString() ?? '';
    if (id.isEmpty) throw ApiException('ခရီးစဉ် ID မရရှိပါ။');
    await _send(
      'POST',
      '/trips/$id/finish',
      body: {
        'distanceM': post.distanceMeters,
        'durationSec': post.durationSec,
      },
    );
    await _send(
      'PATCH',
      '/trips/$id/visibility',
      body: {'visibility': post.visibility.apiValue},
    );
    for (final stop in post.stops.take(12)) {
      final name = stop.name.trim();
      if (name.isEmpty) continue;
      try {
        await _send('POST', '/trips/$id/tags', body: {'name': name});
      } catch (_) {}
    }
    final track = [
      for (final point in PostPathPoint.sample(post.displayPath, max: 500))
        if (point.isValid) point,
    ];
    if (track.isNotEmpty) {
      try {
        await _send(
          'POST',
          '/trips/$id/track-points/batch',
          body: {
            'points': [
              for (final point in track)
                {
                  'latitude': point.latitude,
                  'longitude': point.longitude,
                  'lat': point.latitude,
                  'lng': point.longitude,
                  if (point.recordedAt != null) ...{
                    'recordedAt': point.recordedAt!.toUtc().toIso8601String(),
                    'at': point.recordedAt!.toUtc().toIso8601String(),
                  },
                },
            ],
          },
        );
      } catch (_) {}
    }
    for (final item in post.media.take(8)) {
      if (item.url.isEmpty) continue;
      try {
        await addTripMedia(id, item);
      } catch (_) {}
    }
    return id;
  }

  Future<Map<String, dynamic>> _auth(
    String path,
    Map<String, dynamic> body,
  ) async {
    final decoded = await _send('POST', path, body: body, auth: true);
    final token = decoded['token']?.toString() ?? '';
    if (token.isEmpty) throw ApiException('Token မရရှိပါ။');
    final user = decoded['user'] is Map
        ? Map<String, dynamic>.from(decoded['user'] as Map)
        : <String, dynamic>{};
    await _settings.setSession(
      token: token,
      email: user['email']?.toString() ?? body['email']?.toString() ?? '',
      name: user['name']?.toString() ?? '',
      userId: user['id']?.toString() ?? '',
      refreshToken: decoded['refreshToken']?.toString() ?? '',
      provider: body.containsKey('idToken') || body.containsKey('accessToken')
          ? 'google'
          : 'email',
    );
    return decoded;
  }

  /// Builds an [ApiException] from an error body, tolerating
  /// `{error: "msg", code: "PREMIUM_REQUIRED"}`,
  /// `{error: {code, message}}` and `{message, errorCode}` shapes.
  ApiException _apiError(dynamic decoded, int statusCode) {
    String? message;
    String? code;
    if (decoded is Map) {
      final error = decoded['error'];
      if (error is Map) {
        message = error['message']?.toString();
        code = error['code']?.toString();
      } else if (error != null) {
        message = error.toString();
      }
      message ??= decoded['message']?.toString();
      code ??=
          decoded['code']?.toString() ?? decoded['errorCode']?.toString();
    }
    if (message == null || message.isEmpty) {
      message = 'Server အမှား ($statusCode)';
    }
    return ApiException(
      message,
      statusCode: statusCode,
      code: code,
      details: decoded is Map ? Map<String, dynamic>.from(decoded) : null,
    );
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    Map<String, String>? extraHeaders,
  }) async {
    final raw = await _request(
      method,
      path,
      body: body,
      auth: auth,
      extraHeaders: extraHeaders,
    );
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return {};
  }

  Future<List<Map<String, dynamic>>> _sendList(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    final raw = await _request(method, path, body: body, auth: auth);
    if (raw is List) {
      return [
        for (final item in raw)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
    }
    return [];
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    bool retried = false,
    Map<String, String>? extraHeaders,
  }) async {
    await _ensureOnline();
    final uri = _uri(path);
    late http.Response response;
    try {
      final encoded = body == null ? null : jsonEncode(body);
      final headers = _headers(
        auth: auth,
        jsonBody: encoded != null,
        extra: extraHeaders,
      );
      response = switch (method) {
        'GET' => await _http.get(uri, headers: headers).timeout(
          const Duration(seconds: 50),
        ),
        'PUT' => await _http
            .put(uri, headers: headers, body: encoded)
            .timeout(const Duration(seconds: 50)),
        'PATCH' => await _http
            .patch(uri, headers: headers, body: encoded)
            .timeout(const Duration(seconds: 50)),
        'DELETE' => await _http
            .delete(uri, headers: headers)
            .timeout(const Duration(seconds: 50)),
        _ => await _http
            .post(uri, headers: headers, body: encoded)
            .timeout(const Duration(seconds: 50)),
      };
    } catch (_) {
      throw await _connectionError(
        'Server ချိတ်ဆက်မရပါ။ လိပ်စာနှင့် ကွန်ရက်ကို စစ်ပါ။',
      );
    }
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw ApiException(
            'Server အမှား (${response.statusCode})',
            statusCode: response.statusCode,
          );
        }
        throw ApiException('Server တုံ့ပြန်ချက် ပုံစံမမှန်ပါ။');
      }
    }
    if (response.statusCode == 401 &&
        auth &&
        !path.startsWith('/auth/')) {
      if (!retried && await _refreshSession()) {
        return _request(
          method,
          path,
          body: body,
          auth: auth,
          retried: true,
          extraHeaders: extraHeaders,
        );
      }
      throw await _sessionExpiredError();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiError(decoded, response.statusCode);
    }
    return decoded;
  }
}
