import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:bagan_pilgrimage/models/trip_video_job.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/local_db.dart';
import 'package:bagan_pilgrimage/services/network_status.dart';

/// Offline queue for server "Create Video" requests.
///
/// A request made offline (or one whose POST died on the wire) is
/// saved in the per-account local DB sync queue (kind `video_job`),
/// so it survives an app restart and never leaks into another
/// account on the same phone. It is retried for the SAME trip when
/// connectivity returns: [JourneySync] calls [retryPending] after
/// trip sync on start / reconnect / resume, and the trip card also
/// offers a manual Retry. A pending entry is cleared only after the
/// server accepts the job.
class VideoJobService extends ChangeNotifier {
  VideoJobService._();
  static final VideoJobService instance = VideoJobService._();

  static const _kind = 'video_job';

  List<PendingVideoRequest> _pending = const [];
  String _loadedForAccount = '';
  bool _loaded = false;
  bool _retrying = false;

  /// Last retry failure per pending key, for the card to explain
  /// (e.g. Premium required). In-memory only; the request itself
  /// stays queued.
  final Map<String, String> _lastErrors = {};

  List<PendingVideoRequest> get pending => _pending;

  PendingVideoRequest? pendingFor({
    String serverTripId = '',
    String localTripId = '',
  }) => PendingVideoRequests.forTrip(
    _pending,
    serverTripId: serverTripId,
    localTripId: localTripId,
  );

  String? lastErrorFor(PendingVideoRequest request) =>
      _lastErrors[request.key];

  /// Loads the queue for the signed-in account. Cheap; safe to call
  /// from every screen that shows a Pending badge. Reloads when the
  /// account changed since the last load.
  Future<List<PendingVideoRequest>> loadPending() async {
    final account = AppSettings.instance.accountKey;
    if (_loaded && _loadedForAccount == account) return _pending;
    _loaded = true;
    _loadedForAccount = account;
    // Never show the previous account's queue while reading.
    _pending = const [];
    _lastErrors.clear();
    try {
      final rows = await LocalDb.instance.pendingSync();
      _pending = [
        for (final row in rows)
          if (row.kind == _kind) PendingVideoRequest.fromJson(row.payload),
      ];
    } catch (_) {
      _pending = const [];
    }
    notifyListeners();
    return _pending;
  }

  /// Saves (or replaces) the pending request for one trip.
  Future<void> savePending(PendingVideoRequest request) async {
    await loadPending();
    _pending = PendingVideoRequests.upsert(_pending, request);
    await _persist();
    notifyListeners();
  }

  /// Clears the pending request for one trip.
  Future<void> clearPending({
    String serverTripId = '',
    String localTripId = '',
  }) async {
    await loadPending();
    final before = _pending.length;
    _pending = PendingVideoRequests.remove(
      _pending,
      serverTripId: serverTripId,
      localTripId: localTripId,
    );
    if (_pending.length == before) return;
    await _persist();
    notifyListeners();
  }

  /// Rewrites the queue rows. The generic sync queue has no
  /// replace-by-key, so the video_job rows are removed and the
  /// current list re-enqueued; other kinds are untouched.
  Future<void> _persist() async {
    try {
      final rows = await LocalDb.instance.pendingSync();
      for (final row in rows) {
        if (row.kind == _kind) await LocalDb.instance.removeSync(row.id);
      }
      for (final request in _pending) {
        await LocalDb.instance.enqueueSync(_kind, request.toJson());
      }
    } catch (_) {
      // Local DB unavailable (web): the in-memory list still shows
      // the badge for this session.
    }
  }

  /// Sends every queued request (or only [onlyKey]'s trip). Returns
  /// the jobs the server accepted, keyed by pending key, so an open
  /// card can start polling immediately.
  ///
  /// No-op offline or logged out. A request whose trip has not
  /// synced yet (no server id) stays queued until trip sync fills
  /// the id in; callers run trip sync first (JourneySync does).
  Future<Map<String, TripVideoJob>> retryPending({String? onlyKey}) async {
    final accepted = <String, TripVideoJob>{};
    if (_retrying) return accepted;
    await loadPending();
    if (_pending.isEmpty) return accepted;
    if (!AppSettings.instance.isLoggedIn) return accepted;
    if (NetworkStatus.instance.offline &&
        !await NetworkStatus.instance.refresh()) {
      return accepted;
    }
    _retrying = true;
    try {
      for (final request in List.of(_pending)) {
        if (onlyKey != null && request.key != onlyKey) continue;
        var tripId = request.tripId;
        if (tripId.isEmpty) {
          tripId = await _resolveServerTripId(request.localTripId);
          if (tripId.isEmpty) continue; // Trip not synced yet.
        }
        try {
          final job = await ApiClient.instance.createTripVideoJob(
            tripId,
            style: request.style,
          );
          accepted[request.key] = job;
          _lastErrors.remove(request.key);
          _pending = PendingVideoRequests.remove(
            _pending,
            serverTripId: request.tripId,
            localTripId: request.localTripId,
          );
          await _persist();
          notifyListeners();
        } on ApiException catch (error) {
          // Offline / wire failure / Premium 403 / server error:
          // keep the request queued (cleared only on success) and
          // remember why, so the card can say it instead of the
          // badge silently never moving.
          _lastErrors[request.key] = error.message;
          notifyListeners();
          if (error.isOffline) break;
        } catch (error) {
          _lastErrors[request.key] = error.toString();
          notifyListeners();
        }
      }
    } finally {
      _retrying = false;
    }
    return accepted;
  }

  Future<String> _resolveServerTripId(String localTripId) async {
    if (localTripId.isEmpty) return '';
    try {
      final app = await JourneyStore.loadApp();
      for (final journey in app.cities.values) {
        for (final log in journey.tripLogs) {
          if (log.id == localTripId) return log.serverTripId;
        }
      }
    } catch (_) {}
    return '';
  }
}
