import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/live_trip_tracker.dart';
import 'package:bagan_pilgrimage/services/trip_media_store.dart';

/// Local-first sync for trip photo/video moments, following the same
/// pattern as FreeTripService: capturing/attaching/deleting always
/// succeeds locally first; when the user is logged in and the trip has
/// a server id, moments upload to `POST /trips/:id/media` and server
/// moments merge back via GET. Anything that fails stays queued
/// ([TripMedia.syncPending], or a delete tombstone below) and retries
/// from JourneySync, trip detail open, and after each capture.
///
/// Route trips have no server trip id (they publish through the post
/// flow instead), so their moments stay on-device and replay locally.
class TripMomentSync {
  TripMomentSync._();

  static const _pendingDeletesKey = 'trip_moment_pending_deletes';
  static bool _syncing = false;

  /// Merges server moments into the local list. Matching is by
  /// clientId (local id) first, then server id. Local files are never
  /// dropped; server-only moments are added with no local file so
  /// replay can stream them from their URL. Pure, for tests.
  static List<TripMedia> mergeMoments(
    List<TripMedia> local,
    List<TripMedia> server,
  ) {
    final merged = [...local];
    for (final remote in server) {
      final index = merged.indexWhere(
        (item) =>
            item.id == remote.id ||
            (remote.serverId.isNotEmpty && item.serverId == remote.serverId),
      );
      if (index >= 0) {
        merged[index] = merged[index].mergedWithServer(remote);
      } else if (remote.id.isNotEmpty) {
        merged.add(remote);
      }
    }
    merged.sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
    return merged;
  }

  /// Drops server moments that have a queued local delete, so a
  /// moment deleted offline is not resurrected by the next GET
  /// before its tombstone DELETE lands. Pure, for tests.
  static List<TripMedia> withoutPendingDeletes(
    List<TripMedia> server,
    Set<String> pendingServerIds,
  ) => [
    for (final item in server)
      if (!pendingServerIds.contains(item.serverId) &&
          !pendingServerIds.contains(item.id))
        item,
  ];

  static Future<Set<String>> _pendingDeleteIdsFor(
    String serverTripId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final queued = prefs.getStringList(_pendingDeletesKey) ?? <String>[];
    return {
      for (final entry in queued)
        if (entry.startsWith('$serverTripId|'))
          entry.substring(serverTripId.length + 1),
    };
  }

  static bool _canSync(TripLog log) =>
      ApiClient.instance.isLoggedIn && log.serverTripId.isNotEmpty;

  /// Uploads queued moments for one trip, then pulls the server list
  /// and merges it in. Returns the latest stored log (updated when
  /// anything changed). Never throws: offline / backend-not-ready just
  /// leaves the queue for next time.
  static Future<TripLog> syncTrip(TripLog log, JourneyStore store) async {
    if (!_canSync(log)) return log;
    var current = await _latest(store, log);
    // Upload first so the GET below already includes our moments.
    for (final moment in current.timeline) {
      if (!moment.syncPending || moment.relativePath.isEmpty) continue;
      try {
        final file = await TripMediaStore.resolve(moment.relativePath);
        if (!await file.exists()) continue;
        final uploaded = await ApiClient.instance.uploadTripMoment(
          serverTripId: current.serverTripId,
          moment: moment,
          filePath: file.path,
        );
        current = await _storeMedia(
          store,
          current.id,
          mergeMoments(current.media, [uploaded]),
        );
      } catch (_) {
        // Stay queued; try the next moment / next sync round.
      }
    }
    try {
      // Flush queued deletes first, then keep any still-pending
      // tombstones out of the merge so deleted moments stay deleted.
      await _retryDeletes();
      final pendingDeletes = await _pendingDeleteIdsFor(
        current.serverTripId,
      );
      final server = withoutPendingDeletes(
        await ApiClient.instance.tripMoments(current.serverTripId),
        pendingDeletes,
      );
      final local = [
        for (final item in current.media)
          if (!pendingDeletes.contains(item.serverId) &&
              !pendingDeletes.contains(item.id))
            item,
      ];
      if (server.isNotEmpty || local.length != current.media.length) {
        current = await _storeMedia(
          store,
          current.id,
          mergeMoments(local, server),
        );
      }
    } catch (_) {
      // Backend may not have the endpoint yet; local replay is fine.
    }
    return current;
  }

  /// Fire-and-forget [syncTrip] for capture/detail call sites.
  static void syncTripInBackground(TripLog log, JourneyStore store) {
    if (!_canSync(log)) return;
    unawaited(syncTrip(log, store).catchError((_) => log));
  }

  /// Retries queued uploads across all cities plus queued deletes.
  /// Called from JourneySync after FreeTripService.retryPending, so a
  /// trip whose start just synced gets its moments uploaded in the
  /// same round.
  static Future<void> retryPending() async {
    if (_syncing || !ApiClient.instance.isLoggedIn) return;
    _syncing = true;
    try {
      await _retryDeletes();
      final app = await JourneyStore.loadApp();
      for (final entry in app.cities.entries) {
        final store = JourneyStore(entry.key);
        for (final log in entry.value.tripLogs) {
          if (log.serverTripId.isEmpty) continue;
          if (!log.media.any((item) => item.syncPending)) continue;
          await syncTrip(log, store);
        }
      }
    } catch (_) {
      // Local-first: a failed retry just leaves the queue.
    } finally {
      _syncing = false;
    }
  }

  /// Removes a moment locally (file + log entry) and queues the server
  /// delete when the moment was synced. Returns the updated log;
  /// persists it unless [persist] is false (trim flow batches writes).
  static Future<TripLog> removeMoment({
    required TripLog log,
    required TripMedia moment,
    required JourneyStore store,
    bool persist = true,
  }) async {
    if (moment.relativePath.isNotEmpty) {
      await TripMediaStore.delete(moment.relativePath);
    }
    final next = log.copyWith(
      media: [for (final item in log.media) if (item.id != moment.id) item],
    );
    if (persist) await store.upsertTripLog(next);
    final serverMediaId = moment.serverId.isNotEmpty
        ? moment.serverId
        : (moment.isSynced ? moment.id : '');
    if (log.serverTripId.isNotEmpty && serverMediaId.isNotEmpty) {
      try {
        await _queueDelete(log.serverTripId, serverMediaId);
        unawaited(_retryDeletes());
      } catch (_) {
        // Local delete already done; a lost tombstone only leaves the
        // server copy behind, it must not fail the user's delete.
      }
    }
    return next;
  }

  static Future<TripLog> _latest(JourneyStore store, TripLog fallback) async {
    final journey = await store.load();
    for (final log in journey.tripLogs) {
      if (log.id == fallback.id) return log;
    }
    return fallback;
  }

  /// Writes merged media into the latest stored copy (never a stale
  /// one) and tells the tracker, so its next persist cannot revert
  /// the sync flags.
  static Future<TripLog> _storeMedia(
    JourneyStore store,
    String tripId,
    List<TripMedia> media,
  ) async {
    final journey = await store.load();
    TripLog? latest;
    for (final log in journey.tripLogs) {
      if (log.id == tripId) latest = log;
    }
    if (latest == null) {
      throw StateError('Trip $tripId no longer stored');
    }
    // Keep moments added locally while the network call was in flight.
    final knownIds = {for (final item in media) item.id};
    final next = latest.copyWith(
      media: [
        ...media,
        for (final item in latest.media)
          if (!knownIds.contains(item.id)) item,
      ]..sort((a, b) => a.capturedAt.compareTo(b.capturedAt)),
    );
    await store.upsertTripLog(next);
    await LiveTripTracker.instance.applySyncedLog(next);
    return next;
  }

  static Future<void> _queueDelete(
    String serverTripId,
    String mediaId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final queued = prefs.getStringList(_pendingDeletesKey) ?? <String>[];
    final entry = '$serverTripId|$mediaId';
    if (!queued.contains(entry)) {
      await prefs.setStringList(_pendingDeletesKey, [...queued, entry]);
    }
  }

  static Future<void> _retryDeletes() async {
    if (!ApiClient.instance.isLoggedIn) return;
    final prefs = await SharedPreferences.getInstance();
    final queued = prefs.getStringList(_pendingDeletesKey) ?? <String>[];
    if (queued.isEmpty) return;
    final remaining = <String>[];
    for (final entry in queued) {
      final parts = entry.split('|');
      if (parts.length != 2) continue;
      try {
        await ApiClient.instance.deleteTripMoment(parts[0], parts[1]);
      } on ApiException catch (error) {
        // Already gone on the server counts as done.
        if (error.statusCode != 404) remaining.add(entry);
      } catch (_) {
        remaining.add(entry);
      }
    }
    await prefs.setStringList(_pendingDeletesKey, remaining);
  }

  /// Test/debug helper: is this moment's file still on the device?
  static Future<bool> hasLocalFile(TripMedia moment) async {
    if (moment.relativePath.isEmpty) return false;
    final file = await TripMediaStore.resolve(moment.relativePath);
    return file.exists();
  }
}
