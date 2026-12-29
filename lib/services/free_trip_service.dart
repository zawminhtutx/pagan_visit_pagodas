import 'dart:async';

import 'package:geocoding/geocoding.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/clips_signal.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/live_trip_tracker.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/services/trip_engine.dart';
import 'package:bagan_pilgrimage/services/trip_moment_sync.dart';

/// "Start a trip from here, finish manually" on top of the existing
/// route-trip machinery: the trip is a [TripLog] with
/// [TripOrigin.here], recorded by [LiveTripTracker] (GPS stream +
/// keep-alive foreground service) and persisted by [JourneyStore], so it
/// survives restarts and shows in the same history as route trips. It
/// ends only when the user taps finish (or cancels); auto-pause may pause
/// the moving clock while still, but never ends the trip.
///
/// Backend sync is local-first: starting/finishing always succeeds
/// locally first, then syncs when logged in via
/// POST /api/v1/trips/start, POST /api/v1/trips/:id/finish and
/// GET /api/v1/me/trips/active (see [ApiClient.startTripFromHere] and
/// friends). A failed sync leaves the log in a pending
/// [TripSyncState]; [retryPending] (called from JourneySync and the
/// trips screen) retries it, and a finish whose start never synced
/// sends start-then-finish, using the local trip id as the idempotent
/// `clientId`.
///
/// Cancelling is different: a cancelled trip is deleted, never saved
/// as a private/public post or timeline entry. When the server may
/// already hold the trip, a hidden pending-cancel tombstone queues a
/// server DELETE and is purged locally once that lands; a trip that
/// never reached the server is purged locally at once.
class FreeTripService {
  FreeTripService._();

  /// Defaults for a trip started straight from the Start Trip
  /// button, with no settings dialog in between: private (Only me)
  /// and live share off. Transport type defaults to the last-used
  /// one; title/visibility stay editable after the trip, activity
  /// and live share during it.
  static const defaultVisibility = 'PRIVATE';
  static const defaultLiveShare = false;

  static const _location = LocationService();
  static bool _retrying = false;

  /// Current GPS point, or null when permission is denied / location is
  /// off / there is no fix in time. Never throws: starting a trip must
  /// not be blocked by GPS.
  static Future<LatLng?> currentPointOrNull() async {
    try {
      return await _location.currentOrNull().timeout(
        const Duration(seconds: 15),
        onTimeout: () => null,
      );
    } catch (_) {
      return null;
    }
  }

  /// Reverse-geocoded place name for [point], '' when unavailable.
  static Future<String> placeNameFor(LatLng? point) async {
    if (point == null) return '';
    try {
      final placemarks = await placemarkFromCoordinates(
        point.latitude,
        point.longitude,
      ).timeout(const Duration(seconds: 5));
      if (placemarks.isEmpty) return '';
      final mark = placemarks.first;
      return placeNameFromParts(
        name: mark.name,
        locality: mark.locality,
        subLocality: mark.subLocality,
        subAdministrativeArea: mark.subAdministrativeArea,
        administrativeArea: mark.administrativeArea,
        country: mark.country,
      );
    } catch (_) {
      return '';
    }
  }

  /// Builds a short place name from reverse-geocode parts, e.g.
  /// "Yangon, Yangon Region". Pure, for tests.
  static String placeNameFromParts({
    String? name,
    String? locality,
    String? subLocality,
    String? subAdministrativeArea,
    String? administrativeArea,
    String? country,
  }) {
    String clean(String? value) => (value ?? '').trim();
    final primary = [
      clean(locality),
      clean(subLocality),
      clean(subAdministrativeArea),
      clean(administrativeArea),
      // Placemark.name is often a street or a bare number; only use it
      // when nothing better exists and it is not just digits/punctuation.
      if (RegExp(r'[A-Za-z\u1000-\u109F]').hasMatch(clean(name)))
        clean(name),
      clean(country),
    ].firstWhere((part) => part.isNotEmpty, orElse: () => '');
    if (primary.isEmpty) return '';
    final region = clean(administrativeArea);
    if (region.isNotEmpty &&
        region.toLowerCase() != primary.toLowerCase() &&
        !primary.toLowerCase().contains(region.toLowerCase())) {
      return '$primary, $region';
    }
    return primary;
  }

  static String dateLabel(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  /// Creates the ongoing trip, starts GPS recording through the existing
  /// tracker, and kicks off the server start sync without blocking on
  /// the network. Throws [StateError] if a trip is already ongoing.
  static Future<TripLog> startHere({
    required JourneyStore store,
    required String title,
    LatLng? startPoint,
    String startPlaceName = '',
    String visibility = defaultVisibility,
    TransportMode? mode,
  }) async {
    final chosenMode = mode ?? AppSettings.instance.lastMode;
    if (mode != null) {
      await AppSettings.instance.setLastMode(mode);
    }
    final log = await store.startHereTrip(
      title: title,
      mode: chosenMode,
      startPoint: startPoint,
      startPlaceName: startPlaceName,
      visibility: visibility,
      syncPending: ApiClient.instance.isLoggedIn,
    );
    final tracker = LiveTripTracker.instance;
    try {
      await tracker.prepare(log, cityId: store.cityId);
      await tracker.begin();
    } catch (_) {
      // The trip is persisted and ongoing either way; opening it from
      // the trips screen attaches the tracker again.
    }
    if (log.syncState == TripSyncState.pendingStart) {
      unawaited(syncStart(log, store));
    }
    return tracker.log?.id == log.id ? tracker.log! : log;
  }

  /// Starts a trip immediately from the current GPS location with
  /// defaults — no settings dialog/sheet and no second Start tap.
  /// Defaults: private (Only me), last-used transport type, live
  /// share off, and a default title built by [titleFor] from the
  /// start place name ('' when unknown) and today's date label.
  /// Settings stay editable during the trip (tracking screen
  /// settings: activity, live share, voice) and after it (trip
  /// detail / post title and visibility). The current GPS location
  /// is authoritative: the trip is filed under the city the fix is
  /// actually in, never the selected browsing city. GPS denied/off
  /// still starts, exactly as before. Throws [StateError] if a trip
  /// is already ongoing.
  static Future<({TripLog log, String cityId})> startDirectly({
    required String Function(String placeName, String date) titleFor,
  }) async {
    final point = await currentPointOrNull();
    if (point != null) TripSession.here = point;
    var placeName = await placeNameFor(point);
    if (placeName.isEmpty && point != null) {
      // GPS-derived name only (nearest known city to the fix).
      final city = TripSession.nearestKnownCity(point);
      if (city != null) {
        placeName = AppSettings.instance.localeCode == 'en'
            ? city.engName
            : city.mmName;
      }
    }
    final store = JourneyStore(TripSession.authoritativeCityId(point));
    final log = await startHere(
      store: store,
      title: titleFor(placeName, dateLabel(DateTime.now())),
      startPoint: point,
      startPlaceName: placeName,
      visibility: defaultVisibility,
      // mode defaults to the last-used
      // transport type inside startHere; live share stays off until
      // the user turns it on from the tracking screen.
    );
    await LiveTripTracker.instance.attach(log, cityId: store.cityId);
    return (log: log, cityId: store.cityId);
  }

  /// Finishes the ongoing trip at the current/last known location.
  /// Local completion is persisted before any network sync is attempted.
  /// [visibility] is the finish-time share choice (PUBLIC / FRIENDS /
  /// PRIVATE). It replaces the trip-settings visibility before any
  /// sync, so the auto Clip/feed post can only ever mirror what the
  /// user confirmed at finish. Null keeps the existing visibility.
  static Future<TripLog> finishHere({
    required TripLog log,
    required JourneyStore store,
    String? visibility,
    String? caption,
  }) async {
    if (!log.isOpen) return log;
    final tracker = LiveTripTracker.instance;
    TripLog done;
    if (tracker.log?.id == log.id) {
      done = await tracker.complete() ?? TripEngine.complete(log, DateTime.now());
    } else {
      // Stop any keep-alive service so it cannot resurrect the trip.
      await tracker.discard();
      done = TripEngine.complete(log, DateTime.now());
    }
    final endPoint = done.lastPoint ?? await currentPointOrNull();
    final endPlaceName = await placeNameFor(endPoint);
    final next = done.copyWith(
      visibility: visibility ?? done.visibility,
      caption: caption ?? done.caption,
      endLatitude: endPoint?.latitude,
      endLongitude: endPoint?.longitude,
      endPlaceName: endPlaceName.isEmpty ? done.endPlaceName : endPlaceName,
      syncState: _terminalSyncState(done, TripSyncState.pendingFinish),
      // The track (with timestamps) uploads with the finish sync so
      // the auto-clip replay works off-device; queued until it lands.
      trackSyncPending: done.track.length >= 2,
    );
    await store.upsertTripLog(next);
    await tracker.applySyncedLog(next);
    if (next.syncState == TripSyncState.pendingFinish) {
      unawaited(syncFinish(next, store));
    }
    return next;
  }

  /// Whether cancelling [log] must queue a server DELETE before the
  /// local record can be purged: the server already holds the trip,
  /// or a start sync may have reached it (pending start / a previous
  /// pending cancel / synced without a stored id). A purely local
  /// trip (guest, or started logged out and never synced) needs no
  /// server round-trip and is deleted locally at once. Pure, for
  /// tests.
  static bool cancelMustQueueServerDelete(TripLog log) =>
      log.isFromHere &&
      (log.serverTripId.isNotEmpty ||
          log.syncState == TripSyncState.pendingStart ||
          log.syncState == TripSyncState.pendingCancel ||
          log.syncState == TripSyncState.synced);

  /// Cancels the ongoing trip and deletes it: a cancelled trip is
  /// never auto-saved to private, public or the timeline. Callers
  /// confirm with the user first. When the server may hold the trip,
  /// a hidden pending-cancel tombstone (filtered out of history,
  /// feed and timeline) queues the server DELETE and is purged once
  /// it lands, retrying via [retryPending] while offline/logged out;
  /// otherwise the local record and its media are removed now.
  static Future<TripLog> cancelHere({
    required TripLog log,
    required JourneyStore store,
  }) async {
    if (!log.isOpen) return log;
    final tracker = LiveTripTracker.instance;
    final latest = tracker.log?.id == log.id ? tracker.log! : log;
    // Cancel through the tracker so the keep-alive isolate stops
    // GPS and persists the cancelled state itself; discard() alone
    // could let its onDestroy write resurrect a tracking log.
    final cancelled = tracker.log?.id == log.id
        ? await tracker.cancel() ?? TripEngine.cancel(latest, DateTime.now())
        : TripEngine.cancel(latest, DateTime.now());
    // The tracker copy may predate the start sync, so recover the
    // server id / sync state from the stored copy before deciding
    // whether a server DELETE is owed.
    final journey = await store.load();
    TripLog? stored;
    for (final item in journey.tripLogs) {
      if (item.id == log.id) stored = item;
    }
    final base = cancelled.copyWith(
      visibility: 'PRIVATE',
      endLatitude: latest.lastLatitude,
      endLongitude: latest.lastLongitude,
      serverTripId: cancelled.serverTripId.isNotEmpty
          ? cancelled.serverTripId
          : (stored?.serverTripId ?? latest.serverTripId),
      syncState: stored?.syncState ?? cancelled.syncState,
    );
    // No post/cache entry for this trip may survive the cancel.
    await JourneyStore.deletePost(base.id);
    if (base.serverTripId.isNotEmpty) {
      await JourneyStore.deletePost(base.serverTripId);
    }
    if (!cancelMustQueueServerDelete(base)) {
      await store.removeTripLog(base.id);
      await tracker.discard();
      return base;
    }
    final next = base.copyWith(syncState: TripSyncState.pendingCancel);
    await store.upsertTripLog(next);
    await tracker.discard();
    if (ApiClient.instance.isLoggedIn) {
      unawaited(syncCancel(next, store));
    }
    return next;
  }

  static TripSyncState _terminalSyncState(TripLog log, TripSyncState pending) {
    if (!log.isFromHere) return log.syncState;
    if (ApiClient.instance.isLoggedIn ||
        log.serverTripId.isNotEmpty ||
        log.syncState == TripSyncState.pendingStart) {
      return pending;
    }
    return TripSyncState.local;
  }

  static Future<TripLog?> syncStart(TripLog log, JourneyStore store) async {
    if (!log.isFromHere || !ApiClient.instance.isLoggedIn) return log;
    try {
      final serverId = await ApiClient.instance.startTripFromHere(
        clientId: log.id,
        title: log.routeName,
        startedAt: log.startedAt,
        startLat: log.startLatitude,
        startLng: log.startLongitude,
        startPlaceName: log.startPlaceName,
        visibility: log.visibility,
        mode: log.mode.apiValue,
      );
      return _storeSyncResult(
        store,
        log.id,
        serverTripId: serverId,
        state: TripSyncState.synced,
      );
    } catch (_) {
      return _storeSyncResult(
        store,
        log.id,
        state: TripSyncState.pendingStart,
      );
    }
  }

  static Future<TripLog?> syncFinish(TripLog log, JourneyStore store) async {
    if (!log.isFromHere || !ApiClient.instance.isLoggedIn) return log;
    try {
      final serverId = await _ensureServerTrip(log, store);
      // A synced trip reaching here only owes its track upload;
      // do not finish it a second time.
      if (log.syncState != TripSyncState.synced) {
        // Apply the confirmed share visibility BEFORE finishing, so
        // the backend auto-Clip (created on finish, mirroring trip
        // visibility) can never be more public than the user chose
        // at finish — even on a backend that ignores the visibility
        // field on finish itself. A failure here keeps the finish
        // queued for retry instead of posting with stale visibility.
        await ApiClient.instance.updatePost(
          tripId: serverId,
          visibility: log.visibility,
          caption: log.caption.isEmpty ? null : log.caption,
        );
        await ApiClient.instance.finishTripFromHere(
          serverId,
          endedAt: log.endedAt ?? DateTime.now(),
          endLat: log.endLatitude,
          endLng: log.endLongitude,
          endPlaceName: log.endPlaceName,
          visibility: log.visibility,
        );
      }
      // Backend auto-creates the trip-replay Clip on finish,
      // mirroring the trip visibility. Upload the timestamped track
      // now so that clip replays with its route everywhere; a failed
      // upload stays queued (trackSyncPending) without un-finishing
      // the trip, and retryPending sends it later.
      var trackPending = log.trackSyncPending || log.track.length >= 2;
      if (trackPending && log.track.length >= 2) {
        try {
          await ApiClient.instance.uploadTrackPoints(serverId, log.track);
          trackPending = false;
        } catch (_) {}
      } else {
        trackPending = false;
      }
      final stored = await _storeSyncResult(
        store,
        log.id,
        serverTripId: serverId,
        state: TripSyncState.synced,
        forceState: true,
        trackSyncPending: trackPending,
      );
      // Moments captured/attached/auto-added during the trip upload
      // now that the server trip exists and is finished. Without
      // this kick they waited for the next periodic JourneySync —
      // so the just-posted trip/Clip replayed without its
      // photos/videos even though they were on the phone.
      final finished = stored;
      if (finished != null &&
          finished.media.any((item) => item.syncPending)) {
        unawaited(
          TripMomentSync.syncTrip(
            finished,
            store,
          ).catchError((_) => finished),
        );
      }
      ClipsSignal.notifyChanged();
      return stored;
    } catch (_) {
      return _storeSyncResult(
        store,
        log.id,
        state: TripSyncState.pendingFinish,
      );
    }
  }

  /// Deletes a cancelled trip on the server, then purges the local
  /// tombstone. Returns null once purged; while offline/logged out
  /// the hidden tombstone stays queued for [retryPending]. Legacy
  /// cancelled records saved as private trips take this same path,
  /// so they are deleted rather than kept.
  static Future<TripLog?> syncCancel(TripLog log, JourneyStore store) async {
    if (!log.isFromHere || !ApiClient.instance.isLoggedIn) return log;
    try {
      var serverId = log.serverTripId;
      if (serverId.isEmpty) {
        // The start sync may have reached the server with its
        // response lost. Resolve the idempotent clientId (forced
        // PRIVATE, so nothing can surface publicly) and delete
        // whatever it returns; if the trip never existed server-side
        // this creates a private shell only to delete it at once,
        // leaving nothing saved.
        serverId = await ApiClient.instance.startTripFromHere(
          clientId: log.id,
          title: log.routeName,
          startedAt: log.startedAt,
          startLat: log.startLatitude,
          startLng: log.startLongitude,
          startPlaceName: log.startPlaceName,
          visibility: 'PRIVATE',
          mode: log.mode.apiValue,
        );
      }
      try {
        await ApiClient.instance.deleteTrip(serverId);
      } on ApiException catch (error) {
        // Already gone server-side counts as deleted.
        if (error.statusCode != 404) rethrow;
      }
      await JourneyStore.deletePost(log.id);
      await JourneyStore.deletePost(serverId);
      await store.removeTripLog(log.id);
      final tracker = LiveTripTracker.instance;
      if (tracker.log?.id == log.id) await tracker.discard();
      return null;
    } catch (_) {
      return _storeSyncResult(
        store,
        log.id,
        state: TripSyncState.pendingCancel,
      );
    }
  }

  /// Returns the server trip id, sending the start first when it never
  /// synced (offline start, or the trip was made while logged out).
  static Future<String> _ensureServerTrip(
    TripLog log,
    JourneyStore store,
  ) async {
    if (log.serverTripId.isNotEmpty) return log.serverTripId;
    final serverId = await ApiClient.instance.startTripFromHere(
      clientId: log.id,
      title: log.routeName,
      startedAt: log.startedAt,
      startLat: log.startLatitude,
      startLng: log.startLongitude,
      startPlaceName: log.startPlaceName,
      visibility: log.visibility,
      mode: log.mode.apiValue,
    );
    await _storeSyncResult(store, log.id, serverTripId: serverId);
    return serverId;
  }

  /// Retries every queued start/finish/cancel across all cities,
  /// including trips made while logged out that have never synced.
  /// Safe to call often; no-ops when logged out or already running.
  static Future<void> retryPending() async {
    if (_retrying || !ApiClient.instance.isLoggedIn) return;
    _retrying = true;
    try {
      final app = await JourneyStore.loadApp();
      for (final entry in app.cities.entries) {
        final store = JourneyStore(entry.key);
        for (final log in entry.value.tripLogs) {
          if (!log.isFromHere) continue;
          // Cancelled trips are deleted, never kept: even a legacy
          // cancelled record that already synced as a private trip
          // goes through the server DELETE + local purge.
          if (log.isCancelled) {
            await syncCancel(log, store);
            continue;
          }
          if (log.syncState == TripSyncState.synced &&
              !log.trackSyncPending) {
            continue;
          }
          if (log.isOpen) {
            await syncStart(log, store);
          } else {
            // Also covers synced trips whose track upload is queued.
            await syncFinish(log, store);
          }
        }
      }
    } catch (_) {
      // Local-first: a failed retry just leaves the queue for next time.
    } finally {
      _retrying = false;
    }
  }

  /// Reconciles with GET /me/trips/active: if the server has an active
  /// trip this device does not know (reinstall, another phone), import
  /// it as the ongoing trip so it can be finished here and a second
  /// trip cannot be started. A local ongoing trip always wins.
  static Future<TripLog?> reconcileActive() async {
    if (!ApiClient.instance.isLoggedIn) return null;
    try {
      final raw = await ApiClient.instance.activeTripFromHere();
      final trip = ApiClient.activeTripFrom(raw);
      final serverId =
          trip['id']?.toString() ?? trip['tripId']?.toString() ?? '';
      if (serverId.isEmpty) return null;
      final clientId = trip['clientId']?.toString() ?? '';
      final app = await JourneyStore.loadApp();
      for (final entry in app.cities.entries) {
        for (final log in entry.value.tripLogs) {
          if (log.serverTripId == serverId ||
              (clientId.isNotEmpty && log.id == clientId)) {
            if (log.isCancelled) {
              // Cancelled here but the server DELETE has not landed
              // yet: retry it instead of resurrecting the trip as
              // ongoing / timeline content.
              unawaited(syncCancel(log, JourneyStore(entry.key)));
              return null;
            }
            if (log.serverTripId.isEmpty) {
              return _storeSyncResult(
                JourneyStore(entry.key),
                log.id,
                serverTripId: serverId,
              );
            }
            return log;
          }
        }
      }
      if (app.openTripRef != null) return null;
      final imported = logFromServerActive(
        trip,
        mode: AppSettings.instance.lastMode,
      );
      if (imported == null) return null;
      final store = JourneyStore(
        TripSession.authoritativeCityId(imported.lastPoint),
      );
      await store.upsertTripLog(imported);
      final tracker = LiveTripTracker.instance;
      if (!tracker.isActive) {
        try {
          await tracker.attach(imported, cityId: store.cityId);
        } catch (_) {}
      }
      return imported;
    } catch (_) {
      return null;
    }
  }

  /// Builds a local ongoing log from a server active-trip map. Pure,
  /// for tests. Returns null when there is no usable server id.
  static TripLog? logFromServerActive(
    Map<String, dynamic> trip, {
    required TransportMode mode,
    DateTime? fallbackNow,
  }) {
    final serverId = trip['id']?.toString() ?? trip['tripId']?.toString() ?? '';
    if (serverId.isEmpty) return null;
    final clientId = trip['clientId']?.toString() ?? '';
    final id = clientId.isNotEmpty ? clientId : 'trip-server-$serverId';
    final startedAt =
        DateTime.tryParse(trip['startedAt']?.toString() ?? '')?.toLocal() ??
        fallbackNow ??
        DateTime.now();
    double? number(List<String> keys) {
      for (final key in keys) {
        final value = trip[key];
        if (value is num) return value.toDouble();
      }
      return null;
    }

    final startLat = number(const ['startLat', 'startLatitude', 'latitude']);
    final startLng = number(const ['startLng', 'startLongitude', 'longitude']);
    final title = trip['title']?.toString().trim() ?? '';
    return TripLog(
      id: id,
      routeId: 'here-$id',
      routeName: title.isEmpty ? dateLabel(startedAt) : title,
      mode: mode,
      startedAt: startedAt,
      status: TripStatus.tracking,
      runningSince: startedAt,
      origin: TripOrigin.here,
      startLatitude: startLat,
      startLongitude: startLng,
      startPlaceName: trip['startPlaceName']?.toString() ?? '',
      lastLatitude: startLat,
      lastLongitude: startLng,
      lastAt: startLat == null ? null : startedAt,
      serverTripId: serverId,
      visibility: trip['visibility']?.toString().isNotEmpty == true
          ? trip['visibility'].toString()
          : 'PRIVATE',
      syncState: TripSyncState.synced,
    );
  }

  /// Merges a sync outcome into the latest stored copy of the trip.
  /// A queued finish/cancel is never downgraded by a late start sync,
  /// and a synced trip is never marked pending again by a stale retry.
  static Future<TripLog?> _storeSyncResult(
    JourneyStore store,
    String tripId, {
    String? serverTripId,
    TripSyncState? state,
    bool forceState = false,
    bool? trackSyncPending,
  }) async {
    final journey = await store.load();
    TripLog? latest;
    for (final log in journey.tripLogs) {
      if (log.id == tripId) latest = log;
    }
    if (latest == null) return null;
    var nextState = latest.syncState;
    if (state != null) {
      final latestPendingTerminal =
          latest.syncState == TripSyncState.pendingFinish ||
          latest.syncState == TripSyncState.pendingCancel;
      if (forceState) {
        nextState = state;
      } else if (latestPendingTerminal &&
          (state == TripSyncState.synced ||
              state == TripSyncState.pendingStart)) {
        nextState = latest.syncState;
      } else if (latest.syncState == TripSyncState.synced &&
          state != TripSyncState.synced) {
        nextState = latest.syncState;
      } else {
        nextState = state;
      }
    }
    final next = latest.copyWith(
      serverTripId: (serverTripId == null || serverTripId.isEmpty)
          ? latest.serverTripId
          : serverTripId,
      syncState: nextState,
      trackSyncPending: trackSyncPending ?? latest.trackSyncPending,
    );
    if (next.serverTripId == latest.serverTripId &&
        next.syncState == latest.syncState &&
        next.trackSyncPending == latest.trackSyncPending) {
      return latest;
    }
    await store.upsertTripLog(
      next,
      trackSyncAuthoritative: trackSyncPending != null,
    );
    await LiveTripTracker.instance.applySyncedLog(next);
    return next;
  }
}
