import 'dart:async';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/push_payload.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/social/friends_page.dart';
import 'package:bagan_pilgrimage/screens/social/notifications_page.dart';
import 'package:bagan_pilgrimage/screens/social/post_detail_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Background/terminated handler. The system tray shows the
/// notification payload itself; this only makes sure Firebase is
/// initialised in the background isolate. Must stay top-level.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Not configured (no google-services.json yet): nothing to do.
  }
}

enum PushEnableResult { enabled, permissionDenied, unavailable }

/// FCM push notifications (push အသိပေးချက်).
///
/// Graceful no-op until Firebase is configured: if
/// `android/app/google-services.json` is absent, [init] catches the
/// Firebase init failure and every entry point returns quietly, so
/// the app builds and runs exactly as before. See
/// docs/push-notifications-setup.md for the one-time setup.
///
/// Permission flow: never on a guest cold start. Signed-in users who
/// have never chosen are asked once, shortly after launch (or right
/// after signing in); afterwards the Settings toggle controls it.
/// Turning the toggle off unregisters the token on the backend and
/// deletes it locally; logout unregisters before the session clears.
class PushNotifications {
  PushNotifications._();
  static final PushNotifications instance = PushNotifications._();

  /// Wired into MaterialApp so taps/banners can navigate from
  /// outside the widget tree.
  static final navigatorKey = GlobalKey<NavigatorState>();
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  final _settings = AppSettings.instance;
  bool _available = false;
  bool _started = false;
  String _lastAccountKey = '';
  PushPayload? _pendingOpen;

  bool get isAvailable => _available;

  Future<void> init() async {
    if (_started) return;
    _started = true;
    _lastAccountKey = _settings.accountKey;
    try {
      await Firebase.initializeApp();
      _available = true;
    } catch (_) {
      // No google-services.json / GoogleService-Info.plist yet.
      _available = false;
      return;
    }
    try {
      FirebaseMessaging.onBackgroundMessage(
        firebaseMessagingBackgroundHandler,
      );
      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => _open(_payloadOf(message)),
      );
      FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
        await _settings.setPushToken(token);
        await _registerToken(token);
      });
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        _pendingOpen = _payloadOf(initial);
        // Navigator may not exist yet on a cold start from a tap.
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          final pending = _pendingOpen;
          _pendingOpen = null;
          if (pending != null) _open(pending);
        });
      }
    } catch (_) {
      _available = false;
      return;
    }
    _settings.addListener(_onSettingsChanged);
    if (_settings.isLoggedIn) {
      if (_settings.pushNotificationsEnabled) {
        unawaited(_registerCurrent());
      } else if (_settings.pushNotificationsChoice == null &&
          !_settings.pushPermissionAsked) {
        // Already signed in and never asked: ask once, after the
        // home screen has had a moment to appear — not a guest
        // cold-start prompt.
        Future<void>.delayed(const Duration(seconds: 3), () {
          if (_settings.isLoggedIn &&
              _settings.pushNotificationsChoice == null &&
              !_settings.pushPermissionAsked) {
            unawaited(_promptAndRegister());
          }
        });
      }
    }
  }

  PushPayload _payloadOf(RemoteMessage message) => PushPayload.fromData(
    message.data,
    title: message.notification?.title ?? '',
    body: message.notification?.body ?? '',
  );

  void _onSettingsChanged() {
    final accountKey = _settings.accountKey;
    if (accountKey == _lastAccountKey) return;
    final wasLoggedIn = _lastAccountKey.isNotEmpty;
    _lastAccountKey = accountKey;
    if (accountKey.isEmpty) {
      // Logout: the token was already unregistered before the
      // session cleared (ApiClient.logout / GoogleAuth.signOut).
      return;
    }
    if (_settings.pushNotificationsEnabled) {
      // Sign-in or account switch: (re)register this device token
      // against the now-current account.
      unawaited(_registerCurrent());
    } else if (!wasLoggedIn &&
        _settings.pushNotificationsChoice == null &&
        !_settings.pushPermissionAsked) {
      // Just signed in and never chose: ask once, in context.
      unawaited(_promptAndRegister());
    }
  }

  Future<PushEnableResult> _promptAndRegister() async {
    if (!_available) return PushEnableResult.unavailable;
    try {
      final result = await FirebaseMessaging.instance.requestPermission();
      await _settings.setPushPermissionAsked(true);
      if (!_granted(result.authorizationStatus)) {
        await _settings.setPushNotificationsEnabled(false);
        return PushEnableResult.permissionDenied;
      }
      await _settings.setPushNotificationsEnabled(true);
      await _registerCurrent();
      return PushEnableResult.enabled;
    } catch (_) {
      return PushEnableResult.unavailable;
    }
  }

  bool _granted(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized ||
      status == AuthorizationStatus.provisional;

  /// Settings toggle on: request permission, then register.
  Future<PushEnableResult> enableFromSettings() => _promptAndRegister();

  /// Settings toggle off: unregister on the backend and delete the
  /// local token so no further pushes can target this device.
  Future<void> disableFromSettings() async {
    await _settings.setPushNotificationsEnabled(false);
    try {
      await ApiClient.instance.unregisterDeviceToken();
    } catch (_) {
      // Best effort: the preference is off, so we never re-register;
      // a stale backend row is cleaned up on its next send failure.
    }
    await _settings.setPushToken('');
    if (_available) {
      try {
        await FirebaseMessaging.instance.deleteToken();
      } catch (_) {}
    }
  }

  Future<void> _registerCurrent() async {
    if (!_available ||
        !_settings.isLoggedIn ||
        !_settings.pushNotificationsEnabled) {
      return;
    }
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      if (!_granted(settings.authorizationStatus)) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await _settings.setPushToken(token);
      await _registerToken(token);
    } catch (_) {
      // Offline / backend not deployed yet: retried on next launch,
      // sign-in, account switch, or token refresh.
    }
  }

  Future<void> _registerToken(String token) async {
    if (!_settings.isLoggedIn || !_settings.pushNotificationsEnabled) {
      return;
    }
    try {
      await ApiClient.instance.registerDeviceToken(
        token: token,
        platform: _platformName(),
        deviceId: await _deviceId(),
      );
    } catch (_) {}
  }

  String _platformName() => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    _ => defaultTargetPlatform.name,
  };

  Future<String> _deviceId() async {
    final stored = _settings.pushDeviceId;
    if (stored.isNotEmpty) return stored;
    final random = Random.secure();
    final suffix = List.generate(
      16,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    final id = 'dev-${DateTime.now().millisecondsSinceEpoch}-$suffix';
    await _settings.setPushDeviceId(id);
    return id;
  }

  void _onForeground(RemoteMessage message) {
    final payload = _payloadOf(message);
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    final title = payload.title.isNotEmpty
        ? payload.title
        : l10n.pushNotificationTitle;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: Brand.terracotta,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.notifications_active_outlined,
                  color: Brand.gold,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Brand.cream,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (payload.body.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                payload.body,
                style: const TextStyle(color: Brand.cream),
              ),
            ],
          ],
        ),
        action: SnackBarAction(
          label: 'Open',
          textColor: Brand.gold,
          onPressed: () => _open(payload),
        ),
      ),
    );
  }

  Future<void> _markRead(String notificationId) async {
    try {
      await ApiClient.instance.markNotificationRead(notificationId);
    } catch (_) {}
  }

  Future<void> _open(PushPayload payload) async {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      _pendingOpen = payload;
      return;
    }
    if (payload.notificationId.isNotEmpty) {
      unawaited(_markRead(payload.notificationId));
    }
    switch (payload.route) {
      case PushRouteKind.friends:
        await navigator.push(
          MaterialPageRoute(builder: (_) => const FriendsPage()),
        );
      case PushRouteKind.place:
        try {
          final place = await ApiClient.instance.sharedPlaceById(
            payload.placeId,
          );
          await navigator.push(
            MaterialPageRoute(builder: (_) => PlaceDetailPage(place: place)),
          );
        } catch (_) {
          await navigator.push(
            MaterialPageRoute(builder: (_) => const NotificationsPage()),
          );
        }
      case PushRouteKind.post:
        try {
          final post = await ApiClient.instance.tripPostById(payload.tripId);
          await navigator.push(
            MaterialPageRoute(builder: (_) => PostDetailPage(post: post)),
          );
        } catch (_) {
          await navigator.push(
            MaterialPageRoute(builder: (_) => const NotificationsPage()),
          );
        }
      case PushRouteKind.notifications:
        await navigator.push(
          MaterialPageRoute(builder: (_) => const NotificationsPage()),
        );
    }
  }
}
