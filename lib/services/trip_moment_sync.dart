import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bagan_pilgrimage/models/premium.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/media_repair.dart';
import 'package:bagan_pilgrimage/services/live_trip_tracker.dart';
import 'package:bagan_pilgrimage/services/trip_media_store.dart';

/// Local-first offline queue for trip photo/video moments.
///
/// Capturing/attaching/deleting always succeeds locally first. When
/// the user is logged in and the trip has a server id, queued
/// moments ([TripMedia.syncPending]) upload to
/// `POST /trips/:id/media` with the local id as `clientId`, so a
/// retry after a lost response is idempotent on the server (unique
/// `(tripId, clientId)`, backend PR #11) and never duplicates.
///
/// Queue behaviour:
/// - The queue is the persisted trip log itself (syncPending +
///   attempts + next-retry time + last error per moment), so it
///   survives app restart / phone reboot with no extra store.
/// - Transient failures (offline, timeout, 401/408/429, 5xx) retry
///   with exponential backoff: 30 s, 1 m, 2 m, 4 m ... capped at
///   30 m, plus jitter. A timer wakes the queue when the next retry
///   is due; connectivity returning, app resume, capture and trip
///   detail opening also kick it (via JourneySync / call sites).
/// - Permanent failures stop auto-retrying instead of looping
///   forever: file over the server's 40 MiB cap, local file missing,
///   or a 4xx rejection (400/403/404/413/422...). The moment stays
///   on-device for replay, is flagged [TripMedia.isSyncBlocked],
///   and the UI shows it; a manual Retry clears the block and tries
///   once more (e.g. after a plan upgrade lifts a 403 limit).
/// - Uploads run one at a time, oldest first, so a big video does
///   not starve photos behind parallel uploads on a slow link.
///   There is no client-side video compression (no transcoder
///   package in the app): capture is capped at 60 s and photos are
///   picked at 1920 px / quality 85, and anything still over the
///   server cap is kept local-only with a visible note rather than
///   failing silently. See docs/background-tracking-offline-queue.md.
///
/// Route trips have no server trip id (they publish through the post
/// flow instead), so their moments stay on-device and replay locally.
class TripMomentSync {
  TripMomentSync._();

  static const _pendingDeletesKey = 'trip_moment_pending_deletes';
  static const _repairScanKey = 'trip_media_repair_scan_at';

  /// Sync error code for a moment whose server file is gone
  /// (404/410) and which has been re-queued for re-upload from the
  /// local file. Uploads before the backend moved to R2 lived on
  /// Render's ephemeral disk and were lost on redeploy; the row and
  /// its URL survived, so the moment looked synced forever while
  /// every viewer got a 404.
  static const serverFileMissing = 'serverFileMissing';

  /// The re-upload was accepted but the server returned the same
  /// dead URL (idempotent-by-clientId row kept, file not replaced).
  /// Blocked instead of looping: the backend must replace the file
  /// when a known clientId is re-uploaded (or when its stored file
  /// is missing) for repair to complete. Manual Retry tries again.
  static const repairRejected = 'repairRejected';

  /// Server multipart cap for trip media (backend PR #11). Checked
  /// locally so an oversized video is flagged immediately instead of
  /// uploading for minutes and then getting a 413.
  static const maxUploadBytes = 40 * 1024 * 1024;

  static bool _syncing = false;
  static Timer? _retryTimer;
  static final _random = math.Random();

  /// Total queued moments across all trips, for pending badges.
  /// Refreshed after every queue change; UI listens to this.
  static final ValueNotifier<int> pendingCount = ValueNotifier<int>(0);

  /// Moment ids uploading right now (at most one in practice).
  static final ValueNotifier<Set<String>> uploadingIds =
      ValueNotifier<Set<String>>(const {});

  /// Exponential backoff for the [attempt]-th failure (1-based):
  /// 30 s doubling to a 30 min cap. Pure, for tests; jitter is
  /// added by the caller so devices do not retry in lockstep.
  static Duration backoffForAttempt(int attempt) {
    final exponent = (attempt - 1).clamp(0, 6);
    final seconds = math.min(30 * (1 << exponent), 30 * 60);
    return Duration(seconds: seconds);
  }

  /// Whether an HTTP status is worth retrying automatically.
  /// 401 (token may refresh on next login), 408 and 429 are
  /// transient; other 4xx mean the server will keep saying no.
  static bool isTransientStatus(int? statusCode) {
    if (statusCode == null) return true; // network / timeout
    if (statusCode == 401 || statusCode == 408 || statusCode == 429) {
      return true;
    }
    return statusCode >= 500;
  }

  /// Short persisted error code for a failed upload. Permanent 4xx
  /// keep their status (`http413`) so [TripMedia.isSyncBlocked]
  /// recognises them; transient failures use words so they never
  /// look blocked.
  static String errorCodeFor(Object error) {
    if (error is ApiException) {
      if (error.isPremiumRequired) return 'premiumRequired';
      final status = error.statusCode;
      if (status == null) return 'network';
      if (status == 401) return 'auth';
      if (status == 429) return 'rateLimited';
      if (status >= 500) return 'server';
      return 'http$status';
    }
    return 'network';
  }

  static final Map<String, bool> _deadUrlCache = {};
  static final Map<String, DateTime> _brokenUrlNotes = {};

  /// Pure, for tests: a broken-URL note may retry after a short
  /// cooldown. The old once-per-session set meant one failed heal
  /// attempt (wrong account bucket, transient network, not yet
  /// logged in) blocked repair until app restart, and the Retry
  /// button did nothing.
  static bool shouldNoteBroken(DateTime? last, DateTime now) =>
      last == null || now.difference(last) > const Duration(seconds: 30);

  /// True only when [url] definitively answers 404/410 (HEAD, with
  /// a ranged-GET fallback for hosts that reject HEAD). Offline,
  /// timeouts and 5xx are "unknown" (false): never re-upload on a
  /// guess. Cached per session; [force] re-probes.
  static Future<bool> isServerFileDead(String url, {bool force = false}) async {
    if (!url.startsWith('http')) return false;
    if (!force && _deadUrlCache.containsKey(url)) return _deadUrlCache[url]!;
    var dead = false;
    try {
      var response = await http
          .head(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 405 || response.statusCode == 501) {
        response = await http
            .get(Uri.parse(url), headers: {'Range': 'bytes=0-0'})
            .timeout(const Duration(seconds: 10));
      }
      dead = response.statusCode == 404 || response.statusCode == 410;
    } catch (_) {
      dead = false;
    }
    _deadUrlCache[url] = dead;
    return dead;
  }

  /// Whether the dead-file repair scan is due for [serverTripId]
  /// (at most once per 6 hours per trip; a broken tile seen in the
  /// UI bypasses this via [noteBrokenUrl]).
  static Future<bool> repairScanDue(String serverTripId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_repairScanKey:$serverTripId');
      final at = raw == null ? null : DateTime.tryParse(raw);
      return at == null ||
          DateTime.now().difference(at) > const Duration(hours: 6);
    } catch (_) {
      return false;
    }
  }

  static Future<void> _markRepairScanned(String serverTripId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_repairScanKey:$serverTripId',
        DateTime.now().toIso8601String(),
      );
    } catch (_) {}
  }

  /// Re-queues synced moments of [log] whose server file is dead
  /// but whose local file still exists, so the normal upload queue
  /// re-uploads them (same clientId, so no duplicate row). Returns
  /// the possibly-updated log. Never throws.
  static Future<TripLog> _queueDeadServerFiles(
    JourneyStore store,
    TripLog current, {
    required bool force,
  }) async {
    final candidates = [
      for (final moment in current.media)
        if ((!moment.syncPending || moment.syncError == repairRejected) &&
            moment.relativePath.isNotEmpty &&
            moment.remoteUrl.startsWith('http'))
          moment,
    ];
    if (candidates.isEmpty) return current;
    if (!force && !await repairScanDue(current.serverTripId)) {
      return current;
    }
    await _markRepairScanned(current.serverTripId);
    final deadIds = <String>{};
    for (final moment in candidates) {
      final file = await TripMediaStore.resolve(moment.relativePath);
      if (!await file.exists()) continue;
      if (await isServerFileDead(moment.remoteUrl, force: force)) {
        deadIds.add(moment.id);
      }
    }
    if (deadIds.isEmpty) return current;
    LocalMediaIndex.invalidate();
    return _storeMedia(store, current.id, [
      for (final item in current.media)
        if (deadIds.contains(item.id))
          item.copyWith(
            syncPending: true,
            syncAttempts: 0,
            syncError: serverFileMissing,
            clearSyncNextRetryAt: true,
          )
        else
          item,
    ]);
  }

  /// A surface just failed to load [url] (image/video error), or
  /// the backend flagged it needsRepair. If it is one of this
  /// device's moments with a local file, re-upload it now instead
  /// of leaving a broken tile. Matching is by clientId/serverId/
  /// dead URL/file name (exact-URL-only matching missed logs whose
  /// recorded remoteUrl differed by host/route), and when the log
  /// is not in the current account store (account switch) the
  /// local file is uploaded directly for [serverTripId].
  /// Fire-and-forget, with a short cooldown so Retry works.
  static void noteBrokenUrl(
    String url, {
    String clientId = '',
    String serverId = '',
    String serverTripId = '',
    int? sizeBytes,
    bool? isVideo,
    DateTime? capturedAt,
    int? durationSec,
  }) {
    if (!url.startsWith('http')) return;
    final key = clientId.isNotEmpty ? clientId : url;
    if (!shouldNoteBroken(_brokenUrlNotes[key], DateTime.now())) return;
    _brokenUrlNotes[key] = DateTime.now();
    unawaited(() async {
      var healed = false;
      try {
        if (!ApiClient.instance.isLoggedIn) return;
        if (!await isServerFileDead(url, force: true)) return;
        bool matches(TripMedia item) =>
            item.relativePath.isNotEmpty &&
            ((clientId.isNotEmpty && item.id == clientId) ||
                (serverId.isNotEmpty && item.serverId == serverId) ||
                item.remoteUrl == url ||
                _sameFileName(item.remoteUrl, url));
        final app = await JourneyStore.loadApp();
        for (final entry in app.cities.entries) {
          for (final log in entry.value.tripLogs) {
            final tripId =
                log.serverTripId.isNotEmpty ? log.serverTripId : serverTripId;
            if (tripId.isEmpty || !log.media.any(matches)) continue;
            final store = JourneyStore(entry.key);
            final queued = await _storeMedia(store, log.id, [
              for (final item in log.media)
                if (matches(item))
                  item.copyWith(
                    syncPending: true,
                    syncAttempts: 0,
                    syncError: serverFileMissing,
                    clearSyncNextRetryAt: true,
                  )
                else
                  item,
            ]);
            final after = await syncTrip(
              queued.copyWith(serverTripId: tripId),
              store,
              force: true,
            );
            LocalMediaIndex.invalidate();
            // Only stop when the upload really landed. A missing
            // local file / blocked upload used to count as healed
            // here, so orphan/gallery fallback never ran and the
            // tile stayed broken forever.
            final stillBroken = after.media.any(
              (item) => matches(item) && item.syncPending,
            );
            if (!stillBroken) {
              healed = true;
              return;
            }
          }
        }
        // No log in the current account store: upload the matched
        // local file (any account/guest/legacy bucket on this
        // device) straight to the post's trip.
        if (serverTripId.isEmpty) return;
        final index = await LocalMediaIndex.load(force: true);
        final sizeHits = (sizeBytes ?? 0) > 0
            ? [
                for (final local in index.all)
                  if (local.sizeBytes == sizeBytes &&
                      (isVideo == null || local.isVideo == isVideo))
                    local,
              ]
            : const <LocalMomentFile>[];
        for (final local in index.all) {
          final hit =
              (clientId.isNotEmpty && local.clientId == clientId) ||
              (serverId.isNotEmpty && local.serverId == serverId) ||
              local.remoteUrl == url ||
              _sameFileName(local.remoteUrl, url) ||
              (sizeHits.length == 1 && identical(sizeHits.single, local));
          if (!hit) continue;
          final path = local.fileUrl.startsWith('file:')
              ? local.fileUrl.substring(5)
              : local.fileUrl;
          await ApiClient.instance.uploadTripMoment(
            serverTripId: serverTripId,
            moment: TripMedia(
              id: clientId.isNotEmpty ? clientId : local.clientId,
              kind: local.isVideo
                  ? TripMediaKind.video
                  : TripMediaKind.photo,
              relativePath: path,
              capturedAt: capturedAt ?? local.capturedAt ?? DateTime.now(),
              latitude: local.latitude,
              longitude: local.longitude,
              remoteUrl: url,
              serverId: local.serverId,
              syncPending: true,
              syncError: serverFileMissing,
              sizeBytes: sizeBytes ?? local.sizeBytes,
              durationSec: durationSec,
            ),
            filePath: path,
          );
          healed = true;
          _deadUrlCache.remove(url);
          LocalMediaIndex.invalidate();
          return;
        }
        // Last resort: the original may still be in the phone
        // gallery (in-app camera / auto-add source) even when the
        // trip_media copy and its log are both gone. Exact byte
        // size + type + capture window only; never guess.
        if ((sizeBytes ?? 0) > 0 && capturedAt != null) {
          final galleryPath = await _galleryFileBySize(
            sizeBytes: sizeBytes!,
            isVideo: isVideo ?? false,
            capturedAt: capturedAt,
          );
          if (galleryPath != null) {
            await ApiClient.instance.uploadTripMoment(
              serverTripId: serverTripId,
              moment: TripMedia(
                id: clientId,
                kind: (isVideo ?? false)
                    ? TripMediaKind.video
                    : TripMediaKind.photo,
                relativePath: galleryPath,
                capturedAt: capturedAt,
                remoteUrl: url,
                serverId: serverId,
                syncPending: true,
                syncError: serverFileMissing,
                sizeBytes: sizeBytes,
                durationSec: durationSec,
              ),
              filePath: galleryPath,
            );
            healed = true;
            _deadUrlCache.remove(url);
            LocalMediaIndex.invalidate();
            return;
          }
        }
      } catch (_) {
        // Best effort: placeholder/retry remains, cooldown expires.
      } finally {
        if (!healed) _brokenUrlNotes.remove(key);
      }
    }());
  }

  static Future<String?> _galleryFileBySize({
    required int sizeBytes,
    required bool isVideo,
    required DateTime capturedAt,
  }) async {
    try {
      final permission = await PhotoManager.requestPermissionExtend();
      if (permission != PermissionState.authorized &&
          permission != PermissionState.limited) {
        return null;
      }
      final filter = FilterOptionGroup(
        createTimeCond: DateTimeCond(
          min: capturedAt.subtract(const Duration(minutes: 3)),
          max: capturedAt.add(const Duration(minutes: 3)),
        ),
      );
      final paths = await PhotoManager.getAssetPathList(
        type: isVideo ? RequestType.video : RequestType.image,
        onlyAll: true,
        filterOption: filter,
      );
      if (paths.isEmpty) return null;
      final assets = await paths.first.getAssetListPaged(page: 0, size: 100);
      final hits = <String>[];
      for (final asset in assets) {
        final file = await asset.file;
        if (file == null || !await file.exists()) continue;
        if (await file.length() == sizeBytes) hits.add(file.path);
      }
      return hits.length == 1 ? hits.single : null;
    } catch (_) {
      return null;
    }
  }

  static bool _sameFileName(String a, String b) {
    String name(String url) =>
        Uri.tryParse(url)?.pathSegments.lastOrNull ?? '';
    final na = name(a);
    return na.isNotEmpty && na.contains('-') && na == name(b);
  }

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
  /// and merges it in. Returns the latest stored log. Never throws:
  /// offline / backend-not-ready just leaves the queue for next time.
  ///
  /// Unless [force] (manual Retry), moments still inside their
  /// backoff window or blocked are skipped. [force] also clears a
  /// blocked flag for one more attempt.
  static Future<TripLog> syncTrip(
    TripLog log,
    JourneyStore store, {
    bool force = false,
  }) async {
    if (!_canSync(log)) return log;
    var current = await _latest(store, log);
    // Repair first: a synced moment whose server file was lost
    // (pre-R2 ephemeral disk) re-enters the queue below and is
    // re-uploaded from the local file in this same round.
    current = await _queueDeadServerFiles(store, current, force: force);
    final now = DateTime.now();
    // Upload first so the GET below already includes our moments.
    // Timeline order = oldest first.
    for (final moment in current.timeline) {
      if (!moment.syncPending || moment.relativePath.isEmpty) continue;
      if (!force) {
        if (moment.isSyncBlocked) continue;
        final due = moment.syncNextRetryAt;
        if (due != null && due.isAfter(now)) continue;
      }
      current = await _uploadOne(store, current, moment, force: force);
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
    // The GET merge above may have just queued dead-server-file
    // repairs (needsRepair payload) after the upload loop already
    // ran; upload those in this same round so opening the post
    // heals it instead of waiting for the next sync trigger.
    for (final moment in current.timeline) {
      if (!moment.syncPending ||
          moment.syncError != serverFileMissing ||
          moment.relativePath.isEmpty) {
        continue;
      }
      current = await _uploadOne(store, current, moment, force: force);
    }
    await refreshPendingCount();
    _scheduleNextRetry();
    return current;
  }

  /// One upload attempt with queue bookkeeping persisted either way.
  static Future<TripLog> _uploadOne(
    JourneyStore store,
    TripLog current,
    TripMedia moment, {
    required bool force,
  }) async {
    Future<TripLog> record(TripMedia updated) => _storeMedia(store, current.id, [
      for (final item in current.media)
        if (item.id == updated.id) updated else item,
    ]);

    final file = await TripMediaStore.resolve(moment.relativePath);
    if (!await file.exists()) {
      return record(
        moment.copyWith(syncError: 'missingFile', clearSyncNextRetryAt: true),
      );
    }
    final size = await file.length();
    if (size > maxUploadBytes) {
      // Kept local-only: replay still works on this phone, the UI
      // flags it, and no bandwidth is wasted on a certain 413.
      return record(
        moment.copyWith(
          sizeBytes: size,
          syncError: 'tooLarge',
          clearSyncNextRetryAt: true,
        ),
      );
    }
    uploadingIds.value = {...uploadingIds.value, moment.id};
    try {
      final uploaded = await ApiClient.instance.uploadTripMoment(
        serverTripId: current.serverTripId,
        moment: moment.copyWith(sizeBytes: size),
        filePath: file.path,
      );
      if (moment.syncError == serverFileMissing &&
          uploaded.remoteUrl.isNotEmpty &&
          uploaded.remoteUrl == moment.remoteUrl) {
        // Server kept the existing row + dead URL instead of
        // replacing the lost file. Stay queued-but-blocked (UI
        // shows it, manual Retry re-tries) rather than marking
        // synced and probing/re-uploading forever. Backend fix:
        // POST /trips/:id/media must overwrite the stored file
        // when a known clientId is re-uploaded.
        return record(
          moment.copyWith(
            sizeBytes: size,
            syncError: repairRejected,
            clearSyncNextRetryAt: true,
          ),
        );
      }
      _deadUrlCache.remove(moment.remoteUrl);
      LocalMediaIndex.invalidate();
      return await _storeMedia(
        store,
        current.id,
        mergeMoments(current.media, [uploaded]),
      );
    } catch (error) {
      final attempts = (force ? 0 : moment.syncAttempts) + 1;
      final code = errorCodeFor(error);
      final transient =
          error is! ApiException || isTransientStatus(error.statusCode);
      return record(
        moment.copyWith(
          sizeBytes: size,
          syncAttempts: attempts,
          syncError: code,
          syncNextRetryAt: transient
              ? DateTime.now().add(
                  backoffForAttempt(attempts) +
                      Duration(seconds: _random.nextInt(10)),
                )
              : null,
          clearSyncNextRetryAt: !transient,
        ),
      );
    } finally {
      uploadingIds.value = {...uploadingIds.value}..remove(moment.id);
    }
  }

  /// Fire-and-forget [syncTrip] for capture/detail call sites.
  static void syncTripInBackground(TripLog log, JourneyStore store) {
    if (!_canSync(log)) return;
    unawaited(syncTrip(log, store).catchError((_) => log));
  }

  /// Manual retry from the pending badge: ignores backoff and
  /// blocked flags once, across every trip.
  static Future<void> retryNow() => retryPending(force: true);

  /// Retries queued uploads across all cities plus queued deletes.
  /// Called from JourneySync after FreeTripService.retryPending, so a
  /// trip whose start just synced gets its moments uploaded in the
  /// same round; also from the backoff timer when a retry comes due.
  static Future<void> retryPending({bool force = false}) async {
    if (_syncing || !ApiClient.instance.isLoggedIn) return;
    if (!force) {
      // Known-offline attempts only burn backoff steps; wait for
      // connectivity (JourneySync also kicks the queue when it
      // returns) and re-check in a minute.
      try {
        final results = await Connectivity().checkConnectivity();
        if (results.every((item) => item == ConnectivityResult.none)) {
          _retryTimer?.cancel();
          _retryTimer = Timer(
            const Duration(minutes: 1),
            () => unawaited(retryPending()),
          );
          return;
        }
      } catch (_) {}
    }
    _syncing = true;
    try {
      await _retryDeletes();
      final app = await JourneyStore.loadApp();
      for (final entry in app.cities.entries) {
        final store = JourneyStore(entry.key);
        for (final log in entry.value.tripLogs) {
          if (log.serverTripId.isEmpty) continue;
          final hasPending = log.media.any((item) => item.syncPending);
          // Synced-but-dead server files never enter the queue on
          // their own; include the trip when its repair scan is due
          // (syncTrip throttles the actual probes).
          final mayNeedRepair = log.media.any(
            (item) =>
                (!item.syncPending || item.syncError == repairRejected) &&
                item.relativePath.isNotEmpty &&
                item.remoteUrl.startsWith('http'),
          );
          if (!hasPending &&
              !(mayNeedRepair &&
                  (force || await repairScanDue(log.serverTripId)))) {
            continue;
          }
          await syncTrip(log, store, force: force);
        }
      }
    } catch (_) {
      // Local-first: a failed retry just leaves the queue.
    } finally {
      _syncing = false;
      await refreshPendingCount();
      _scheduleNextRetry();
    }
  }

  /// Arms the backoff timer and refreshes the pending badge.
  /// Called on app start so a queue left by a previous session
  /// resumes on its own.
  static void armRetryTimer() {
    unawaited(refreshPendingCount());
    _scheduleNextRetry();
  }

  /// Recounts queued moments for the pending badges. Cheap enough
  /// (reads the persisted journey) to run after queue changes and
  /// on app start, so a queue left by a previous session shows up
  /// immediately.
  static Future<void> refreshPendingCount() async {
    try {
      final app = await JourneyStore.loadApp();
      var count = 0;
      for (final journey in app.cities.values) {
        for (final log in journey.tripLogs) {
          if (log.serverTripId.isEmpty) continue;
          count += log.pendingMediaCount;
        }
      }
      if (pendingCount.value != count) pendingCount.value = count;
    } catch (_) {}
  }

  /// Arms a one-shot timer for the earliest due retry, so the queue
  /// drains on its own while the app stays open even if connectivity
  /// never flaps. Rescheduled after every sync round.
  static void _scheduleNextRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
    unawaited(() async {
      try {
        final app = await JourneyStore.loadApp();
        DateTime? earliest;
        for (final journey in app.cities.values) {
          for (final log in journey.tripLogs) {
            if (log.serverTripId.isEmpty) continue;
            for (final item in log.media) {
              if (!item.syncPending || item.isSyncBlocked) continue;
              final due = item.syncNextRetryAt;
              if (due == null) continue;
              if (earliest == null || due.isBefore(earliest)) {
                earliest = due;
              }
            }
          }
        }
        if (earliest == null) return;
        final wait = earliest.difference(DateTime.now());
        _retryTimer = Timer(
          wait.isNegative ? const Duration(seconds: 1) : wait,
          () => unawaited(retryPending()),
        );
      } catch (_) {}
    }());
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
    await refreshPendingCount();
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
