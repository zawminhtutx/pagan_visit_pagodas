import 'dart:async';
import 'dart:convert';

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
  static bool _syncQueued = false;
  static bool _wasOnline = true;
  static String? lastError;

  /// Server journey version/etag last seen for [_metaOwnerId], from
  /// a pull or a successful push. Sent back on the next push so a
  /// backend with optimistic concurrency can 409 a stale overwrite
  /// instead of accepting it. Null on an older backend that does
  /// not send them — pull-first merge still protects that case.
  static int? _serverVersion;
  static String? _serverEtag;
  static DateTime? _serverUpdatedAt;
  static String? _metaOwnerId;

  /// True when the last push was deliberately skipped because the
  /// local snapshot was empty (empty-push guard).
  static bool lastPushSkippedEmpty = false;

  static int? parseServerVersion(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static void _resetMetaIfOwnerChanged(String ownerId) {
    if (_metaOwnerId == ownerId) return;
    _metaOwnerId = ownerId;
    _serverVersion = null;
    _serverEtag = null;
    _serverUpdatedAt = null;
  }

  static void _rememberServerMeta(Map<String, dynamic> result) {
    final version = parseServerVersion(
      result['version'] ?? result['serverVersion'],
    );
    if (version != null) _serverVersion = version;
    final etag = (result['etag'] ?? result['eTag'])?.toString();
    if (etag != null && etag.isNotEmpty) _serverEtag = etag;
    final updatedAt = DateTime.tryParse(
      (result['updatedAt'] ?? result['serverUpdatedAt'])?.toString() ?? '',
    );
    if (updatedAt != null) _serverUpdatedAt = updatedAt;
  }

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

  /// Fetches the server journey. Returns null data when the server
  /// has no (or an empty) journey yet. Tolerates both the current
  /// `{data: {...}}` shape and a bare data map, and records any
  /// version/etag/updatedAt the backend sends.
  static Future<AppUserData?> _fetchServerJourney() async {
    final result = await ApiClient.instance.getJourney();
    _rememberServerMeta(result);
    final raw = result['data'];
    if (raw is Map && raw.isNotEmpty) {
      return AppUserData.fromJson(Map<String, dynamic>.from(raw));
    }
    if (result['cities'] is Map) {
      return AppUserData.fromJson(result);
    }
    return null;
  }

  static bool _sameData(AppUserData a, AppUserData b) =>
      jsonEncode(a.toJson()) == jsonEncode(b.toJson());

  /// Pull-first push (Critical 1): the local snapshot is never
  /// pushed blind. The server copy is fetched first and then:
  /// - local empty/corrupt-recovered + server has data: adopt the
  ///   server copy locally, push nothing;
  /// - server changed since our last sync and local did not: adopt
  ///   the server copy, push nothing;
  /// - both sides have data and either changed: union-merge, save
  ///   the merge locally, push the merge;
  /// - server empty/none + local empty: push nothing (empty-push
  ///   guard — an empty snapshot must never overwrite anything);
  /// - server empty/none + local has data: push local.
  /// A failed pull (offline/5xx/auth) aborts the push rather than
  /// risk overwriting a newer server copy unseen; only a 404 /
  /// empty server journey counts as "no server copy". A 409 from a
  /// version-aware backend triggers one pull-merge-retry.
  static Future<void> push([AppUserData? snapshot]) async {
    if (!AppSettings.instance.isLoggedIn) {
      throw ApiException('အကောင့် ဝင်ထားရန် လိုပါသည်။');
    }
    final ownerId = AppSettings.instance.authUserId;
    _resetMetaIfOwnerChanged(ownerId);
    lastPushSkippedEmpty = false;
    var local = await JourneyStore.loadApp();
    if (JourneyStore.isEmptyData(local) &&
        snapshot != null &&
        !JourneyStore.isEmptyData(snapshot)) {
      // In-memory snapshot from the write that scheduled this sync:
      // if the file has since become unreadable/empty, the snapshot
      // is the better local copy. It still goes through pull-merge.
      local = snapshot;
    }
    final wasCorrupt = JourneyStore.lastLoadWasCorrupt;
    final previousVersion = _serverVersion;
    final previousUpdatedAt = _serverUpdatedAt;

    AppUserData? server;
    try {
      server = await _fetchServerJourney();
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
      server = null;
    }
    if (AppSettings.instance.authUserId != ownerId) {
      throw ApiException('အကောင့် ပြောင်းသွားပါသည်။');
    }
    final serverHasData = server != null && !JourneyStore.isEmptyData(server);

    if (!serverHasData) {
      if (JourneyStore.isEmptyData(local)) {
        lastPushSkippedEmpty = true;
        return;
      }
      await _putWithConflictRetry(local, ownerId);
      return;
    }

    final serverData = server!;
    if (JourneyStore.isEmptyData(local)) {
      await JourneyStore.replaceFromServer(serverData);
      return;
    }

    final serverChanged = previousVersion != null && _serverVersion != null
        ? _serverVersion != previousVersion
        : (previousUpdatedAt != null && _serverUpdatedAt != null
              ? _serverUpdatedAt!.isAfter(previousUpdatedAt)
              : null);
    final lastSyncAt = AppSettings.instance.lastSyncAt;
    final modifiedAt = await JourneyStore.dataFileModifiedAt();
    final localChanged = lastSyncAt == null || modifiedAt == null
        ? null
        : modifiedAt.isAfter(lastSyncAt.add(const Duration(seconds: 2)));

    if (!wasCorrupt && _sameData(local, serverData)) {
      JourneyStore.clearCorruptFlag();
      return;
    }
    if (!wasCorrupt && serverChanged == true && localChanged == false) {
      await JourneyStore.replaceFromServer(serverData);
      return;
    }
    if (!wasCorrupt && serverChanged == false) {
      // Nothing changed on either side since the last sync: skip
      // the PUT entirely instead of bumping the server version
      // (and re-triggering sync via profile/feed saves) forever.
      if (localChanged == false) return;
      await _putWithConflictRetry(local, ownerId);
      return;
    }
    final merged = JourneyStore.mergeAppData(
      primary: local,
      secondary: serverData,
    );
    if (!_sameData(merged, local)) {
      await JourneyStore.saveMergedFromSync(merged);
    } else {
      JourneyStore.clearCorruptFlag();
    }
    if (JourneyStore.isEmptyData(merged)) {
      lastPushSkippedEmpty = true;
      return;
    }
    // Merge added nothing beyond what the server already has (or
    // local is unchanged since the last successful sync and the
    // merge found nothing new): no PUT needed.
    if (_sameData(merged, serverData)) return;
    if (localChanged == false && _sameData(merged, local)) return;
    await _putWithConflictRetry(merged, ownerId);
  }

  static Future<void> _putWithConflictRetry(
    AppUserData payload,
    String ownerId,
  ) async {
    if (JourneyStore.isEmptyData(payload)) {
      lastPushSkippedEmpty = true;
      return;
    }
    try {
      final result = await ApiClient.instance.putJourney(
        payload,
        baseVersion: _serverVersion,
        etag: _serverEtag,
      );
      _rememberServerMeta(result);
    } on ApiException catch (error) {
      if (!error.isConflict) rethrow;
      // Someone else pushed since our pull. Take the version/etag
      // (and data, when sent) from the conflict body, otherwise
      // pull again; merge and retry exactly once with the fresh
      // version. A second 409 surfaces as an error for the next
      // scheduled sync instead of looping.
      final details = error.details;
      if (details != null) _rememberServerMeta(details);
      AppUserData? server;
      final raw = details?['data'];
      if (raw is Map && raw.isNotEmpty) {
        server = AppUserData.fromJson(Map<String, dynamic>.from(raw));
      } else {
        server = await _fetchServerJourney();
      }
      if (AppSettings.instance.authUserId != ownerId) rethrow;
      final local = await JourneyStore.loadApp();
      final merged = server == null || JourneyStore.isEmptyData(server)
          ? (JourneyStore.isEmptyData(local) ? payload : local)
          : JourneyStore.mergeAppData(
              primary: JourneyStore.isEmptyData(local) ? payload : local,
              secondary: server,
            );
      if (JourneyStore.isEmptyData(merged)) {
        lastPushSkippedEmpty = true;
        return;
      }
      if (!_sameData(merged, local)) {
        await JourneyStore.saveMergedFromSync(merged);
      }
      final result = await ApiClient.instance.putJourney(
        merged,
        baseVersion: _serverVersion,
        etag: _serverEtag,
      );
      _rememberServerMeta(result);
    }
  }

  /// Explicit pull. Merges with local data instead of replacing it,
  /// and an empty/missing server journey never wipes a non-empty
  /// local copy.
  static Future<AppUserData> pull() async {
    if (!AppSettings.instance.isLoggedIn) {
      throw ApiException('အကောင့် ဝင်ထားရန် လိုပါသည်။');
    }
    final ownerId = AppSettings.instance.authUserId;
    _resetMetaIfOwnerChanged(ownerId);
    final local = await JourneyStore.loadApp();
    AppUserData? server;
    try {
      server = await _fetchServerJourney();
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
      server = null;
    }
    if (server == null || JourneyStore.isEmptyData(server)) {
      if (!JourneyStore.isEmptyData(local)) return local;
      throw ApiException('Server တွင် မှတ်တမ်း မရှိသေးပါ။');
    }
    if (JourneyStore.isEmptyData(local)) {
      return JourneyStore.replaceFromServer(server);
    }
    final merged = JourneyStore.mergeAppData(
      primary: local,
      secondary: server,
    );
    if (_sameData(merged, local)) {
      JourneyStore.clearCorruptFlag();
      return local;
    }
    return JourneyStore.saveMergedFromSync(merged);
  }

  static Future<bool> syncNow({AppUserData? snapshot}) async {
    if (!AppSettings.instance.isLoggedIn) return false;
    if (_syncing) {
      // An edit landed mid-sync and scheduled this run: queue one
      // rerun instead of dropping it until the next resume/reconnect.
      _syncQueued = true;
      return false;
    }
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
      // Only a fully successful sync may stamp lastSyncAt: push()
      // uses it to decide local is unchanged, so stamping a failed
      // push could let a later server copy replace unsynced edits.
      if (lastError == null) {
        await AppSettings.instance.setLastSyncAt(DateTime.now());
      }
      instance.notifyListeners();
      return lastError == null;
    } catch (error) {
      lastError = error.toString();
      instance.notifyListeners();
      return false;
    } finally {
      _syncing = false;
      if (_syncQueued) {
        _syncQueued = false;
        unawaited(syncNow());
      }
    }
  }
}
