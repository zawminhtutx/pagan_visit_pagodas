import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:bagan_pilgrimage/models/user_journey.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/free_trip_service.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/network_status.dart';
import 'package:bagan_pilgrimage/services/social_service.dart';
import 'package:bagan_pilgrimage/services/trip_moment_sync.dart';
import 'package:bagan_pilgrimage/services/video_job_service.dart';

class JourneySync extends ChangeNotifier with WidgetsBindingObserver {
  JourneySync._();
  static final JourneySync instance = JourneySync._();

  static Timer? _timer;
  static bool _syncing = false;
  static bool _wasOnline = true;
  static String? lastError;

  /// Connectivity lives in [NetworkStatus] (so the API layer and
  /// the offline banner can use it without a circular import);
  /// this getter keeps the existing call sites working.
  static bool get online => NetworkStatus.instance.online;

  static void schedule(AppUserData data) {
    if (!AppSettings.instance.isLoggedIn) return;
    // The snapshot belongs to the account that wrote it. If the user
    // signs up / switches account within the debounce window, pushing
    // the old account's snapshot would write its profile and trips into
    // the new account, so drop it instead.
    final ownerId = AppSettings.instance.authUserId;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 6), () {
      if (AppSettings.instance.authUserId != ownerId) return;
      unawaited(syncNow(snapshot: data));
    });
  }

  static Future<void> start() async {
    WidgetsBinding.instance.addObserver(instance);
    // Offline media queue left by a previous session: show the
    // pending badge and resume its backoff timer immediately.
    TripMomentSync.armRetryTimer();
    await NetworkStatus.instance.start();
    _wasOnline = online;
    NetworkStatus.instance.removeListener(_onNetworkChanged);
    NetworkStatus.instance.addListener(_onNetworkChanged);
    if (AppSettings.instance.isLoggedIn && online) {
      unawaited(syncNow());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshConnectivity());
      if (online && AppSettings.instance.isLoggedIn) unawaited(syncNow());
    }
  }

  static void _onNetworkChanged() {
    final nowOnline = online;
    instance.notifyListeners();
    if (!_wasOnline && nowOnline) unawaited(syncNow());
    _wasOnline = nowOnline;
  }

  static Future<bool> refreshOnline() => NetworkStatus.instance.refresh();

  static Future<void> _refreshConnectivity() async {
    await NetworkStatus.instance.refresh();
  }

  static Future<void> push([AppUserData? data]) async {
    if (!AppSettings.instance.isLoggedIn) {
      throw ApiException('အကောင့် ဝင်ထားရန် လိုပါသည်။');
    }
    final payload = data ?? await JourneyStore.loadApp();
    await ApiClient.instance.putJourney(payload);
  }

  static Future<AppUserData> pull() async {
    if (!AppSettings.instance.isLoggedIn) {
      throw ApiException('အကောင့် ဝင်ထားရန် လိုပါသည်။');
    }
    final result = await ApiClient.instance.getJourney();
    final raw = result['data'];
    if (raw is! Map) {
      throw ApiException('Server တွင် မှတ်တမ်း မရှိသေးပါ။');
    }
    return JourneyStore.replaceFromServer(
      AppUserData.fromJson(Map<String, dynamic>.from(raw)),
    );
  }

  static Future<bool> syncNow({AppUserData? snapshot}) async {
    if (_syncing || !AppSettings.instance.isLoggedIn) return false;
    _syncing = true;
    lastError = null;
    try {
      await _refreshConnectivity();
      if (!online) {
        lastError = 'offline';
        return false;
      }
      try {
        await push(snapshot);
      } catch (error) {
        lastError = error.toString();
      }
      try {
        final places = await ApiClient.instance.myPlaces();
        await JourneyStore.mergeServerPlaces(places);
      } catch (_) {}
      try {
        final routes = await ApiClient.instance.myRoutes();
        await JourneyStore.mergeServerRoutes(routes);
      } catch (_) {}
      try {
        // Want-to-go / visited marks: push every local mark (legacy marks
        // carry an epoch clock, so they only fill gaps), then merge the
        // server list back — union, newest edit per flag wins. This is
        // what makes the marks survive a phone change and lets friends
        // coordinate; it also runs on start/login via syncNow.
        final app = await JourneyStore.loadApp();
        final entries = JourneyStore.placeStateEntries(app);
        if (entries.isEmpty) {
          final states = await ApiClient.instance.myPlaceStates();
          await JourneyStore.mergeServerPlaceStates(states);
        } else {
          for (var start = 0; start < entries.length; start += 1000) {
            final end = start + 1000 > entries.length
                ? entries.length
                : start + 1000;
            final states = await ApiClient.instance.syncPlaceStates(
              entries.sublist(start, end),
            );
            await JourneyStore.mergeServerPlaceStates(states);
          }
        }
      } catch (_) {}
      try {
        // Start-from-here trips: retry queued start/finish/cancel sync,
        // then import a server active trip this device does not know.
        await FreeTripService.retryPending();
        await FreeTripService.reconcileActive();
        // Photo/video moments queued while offline / logged out.
        await TripMomentSync.retryPending();
        // Create-video requests queued offline: send them for the
        // same trip now that connectivity is back (syncNow runs on
        // start, reconnect and app resume). After trip sync above,
        // so a trip finished offline has its server id by now.
        await VideoJobService.instance.retryPending();
      } catch (_) {}
      await SocialService.instance.syncPosts();
      await SocialService.instance.loadProfile();
      await AppSettings.instance.setLastSyncAt(DateTime.now());
      instance.notifyListeners();
      return lastError == null;
    } catch (error) {
      lastError = error.toString();
      instance.notifyListeners();
      return false;
    } finally {
      _syncing = false;
    }
  }
}
