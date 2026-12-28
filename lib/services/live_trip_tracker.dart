import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/trip_city.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/services/trip_engine.dart';
import 'package:bagan_pilgrimage/services/live_share.dart';
import 'package:bagan_pilgrimage/services/trip_keep_alive.dart';

class LiveTripTracker extends ChangeNotifier {
  LiveTripTracker._() {
    TripKeepAlive.addListener(_onKeepAlive);
  }
  static final LiveTripTracker instance = LiveTripTracker._();

  final _location = const LocationService();
  JourneyStore _store = JourneyStore();
  StreamSubscription<Position>? _sub;
  Timer? _persistTimer;
  Completer<TripLog?>? _completeWait;
  TripLog? log;
  String? cityId;
  double currentSpeedMps = 0;
  String? error;
  bool _keepAlive = false;

  bool get isActive => log?.isOpen == true;
  AppSettings get _settings => AppSettings.instance;

  Future<void> restoreOpenTrip() async {
    final app = await JourneyStore.loadApp();
    final live = app.liveTrip;
    if (live == null) return;
    final city = cityById(live.cityId);
    if (city != null) {
      TripSession.city = city;
      await JourneyStore.setActiveCity(city.id);
    }
    await attach(live.log, cityId: live.cityId);
  }

  Future<void> prepare(TripLog next, {String? cityId}) async {
    await stopStream();
    _bindCity(cityId);
    log = next;
    currentSpeedMps = 0;
    error = null;
    notifyListeners();
    await _store.upsertTripLog(next);
    await _applyWakelock();
  }

  Future<void> attach(TripLog existing, {String? cityId}) async {
    _bindCity(cityId);
    if (log?.id == existing.id && (_keepAlive || _sub != null)) {
      notifyListeners();
      return;
    }
    if (existing.hasStarted && await TripKeepAlive.isRunning) {
      await stopStream();
      log = existing;
      _keepAlive = true;
      notifyListeners();
      await _applyWakelock();
      return;
    }
    await prepare(existing, cityId: cityId);
    if (!existing.hasStarted) return;
    final alive = await TripKeepAlive.start(
      cityId: this.cityId ?? TripSession.city.id,
      tripId: existing.id,
    );
    _keepAlive = alive;
    if (alive) {
      await stopStream();
    } else if (_sub == null) {
      await _listen();
    }
    await _applyWakelock();
  }

  Future<void> begin() async {
    final current = log;
    if (current == null) return;
    await _set(TripEngine.begin(current, DateTime.now()));
    final started = log;
    if (started == null || !started.hasStarted) return;
    final alive = await TripKeepAlive.start(
      cityId: cityId ?? TripSession.city.id,
      tripId: started.id,
    );
    _keepAlive = alive;
    if (alive) {
      await stopStream();
    } else if (_sub == null) {
      await _listen();
    }
    await _applyWakelock();
  }

  Future<void> pauseManual() async {
    final current = log;
    if (current == null || current.status != TripStatus.tracking) return;
    final next = TripEngine.pause(current, DateTime.now(), auto: false);
    if (_keepAlive) {
      await _set(next, persist: false);
      TripKeepAlive.send({'cmd': 'pause'});
    } else {
      await _set(next);
    }
    await _applyWakelock();
  }

  Future<void> resumeManual() async {
    final current = log;
    if (current == null || current.status != TripStatus.paused) return;
    final next = TripEngine.resume(current, DateTime.now());
    if (_keepAlive) {
      await _set(next, persist: false);
      TripKeepAlive.send({'cmd': 'resume'});
    } else {
      await _set(next);
    }
    await _applyWakelock();
  }

  Future<TripLog?> complete() async {
    final current = log;
    if (current == null) return null;
    TripLog? done;
    if (_keepAlive) {
      _completeWait = Completer<TripLog?>();
      TripKeepAlive.send({'cmd': 'complete'});
      done = await _completeWait!.future.timeout(
        const Duration(seconds: 4),
        onTimeout: () => null,
      );
      _completeWait = null;
      await TripKeepAlive.stop();
      _keepAlive = false;
    }
    done ??= TripEngine.complete(log ?? current, DateTime.now());
    await _set(done);
    await stopStream();
    await LiveShare.instance.stop();
    log = done;
    notifyListeners();
    await WakelockPlus.disable();
    return done;
  }

  /// Applies server-sync fields (server id, sync state, end place) that
  /// were stored outside the tracker, without disturbing GPS recording.
  /// The keep-alive isolate is told too, so its next persist cannot wipe
  /// them with its older copy.
  Future<void> applySyncedLog(TripLog next) async {
    final current = log;
    if (current == null || current.id != next.id) return;
    // Moment sync flags merge by id too, so persisting this copy
    // cannot re-queue moments the main isolate already uploaded.
    final syncedById = {for (final item in next.media) item.id: item};
    final mergedMedia = <TripMedia>[];
    for (final item in current.media) {
      final synced = syncedById[item.id];
      mergedMedia.add(
        synced != null && synced.isSynced && !item.isSynced
            ? item.mergedWithServer(synced)
            : item,
      );
    }
    log = current.copyWith(
      media: mergedMedia,
      serverTripId: next.serverTripId.isEmpty
          ? current.serverTripId
          : next.serverTripId,
      syncState: next.syncState,
      endLatitude: next.endLatitude,
      endLongitude: next.endLongitude,
      endPlaceName: next.endPlaceName.isEmpty
          ? current.endPlaceName
          : next.endPlaceName,
    );
    notifyListeners();
    if (_keepAlive) {
      TripKeepAlive.send({
        'cmd': 'mergeSync',
        'serverTripId': log!.serverTripId,
        'syncState': log!.syncState.name,
        'endLatitude': log!.endLatitude,
        'endLongitude': log!.endLongitude,
        'endPlaceName': log!.endPlaceName,
      });
    }
  }

  Future<void> setMode(TransportMode mode) async {
    final current = log;
    if (current == null || current.status == TripStatus.completed) return;
    await _settings.setLastMode(mode);
    final next = current.copyWith(mode: mode);
    if (_keepAlive) {
      await _set(next, persist: false);
      TripKeepAlive.send({'cmd': 'setMode', 'mode': mode.id});
    } else {
      await _set(next);
    }
  }

  Future<void> addMedia(TripMedia media) async {
    final current = log;
    if (current == null) return;
    final next = TripEngine.addMedia(current, media);
    if (_keepAlive) {
      await _set(next, persist: false);
      TripKeepAlive.send({'cmd': 'addMedia', 'media': media.toJson()});
    } else {
      await _set(next);
    }
  }

  Future<void> discard() async {
    await TripKeepAlive.stop();
    _keepAlive = false;
    await LiveShare.instance.stop();
    await stopStream();
    log = null;
    cityId = null;
    currentSpeedMps = 0;
    error = null;
    await WakelockPlus.disable();
    notifyListeners();
  }

  Future<void> stopStream() async {
    await _sub?.cancel();
    _sub = null;
    _persistTimer?.cancel();
    _persistTimer = null;
  }

  Future<void> applySettings() async {
    if (_keepAlive) {
      TripKeepAlive.send({'cmd': 'autoPause', 'value': _settings.autoPause});
    }
    await _applyWakelock();
  }

  Future<void> _listen() async {
    try {
      await _location.ensurePermission();
      _sub = _location.watchTrip().listen(
        _onPosition,
        onError: (Object err) {
          error = err.toString().replaceFirst('Exception: ', '');
          notifyListeners();
        },
      );
    } catch (err) {
      error = err.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  void _onPosition(Position position) {
    final current = log;
    if (current == null || !current.hasStarted) return;
    final sample = TripSample(
      point: LatLng(position.latitude, position.longitude),
      at: position.timestamp.toLocal(),
      speedMps: position.speed,
      accuracyMeters: position.accuracy,
    );
    currentSpeedMps = position.speed.isFinite && position.speed > 0
        ? position.speed
        : currentSpeedMps;
    if (current.status == TripStatus.paused) {
      currentSpeedMps = sample.speedMps < current.mode.resumeSpeedMps
          ? 0
          : sample.speedMps;
    }
    final next = TripEngine.ingest(
      current,
      sample,
      autoPause: _settings.autoPause,
    );
    final statusChanged = next.status != current.status;
    log = next;
    if (next.status == TripStatus.paused) currentSpeedMps = 0;
    notifyListeners();
    _pushLive(next.lastPoint);
    if (statusChanged) {
      unawaited(_store.upsertTripLog(next));
      unawaited(_applyWakelock());
    } else {
      _schedulePersist();
    }
  }

  void _onKeepAlive(Object data) {
    final payload = _decodeMap(data);
    if (payload == null) return;
    final type = payload['type']?.toString();
    if (type == 'error') {
      error = payload['message']?.toString();
      notifyListeners();
      return;
    }
    final rawLog = payload['log'];
    if (rawLog is! Map) return;
    var next = TripLog.fromJson(Map<String, dynamic>.from(rawLog));
    final current = log;
    if (current != null && current.id == next.id) {
      next = next.preserveSyncFieldsFrom(current);
    }
    final incomingCity = payload['cityId']?.toString();
    if (incomingCity != null && incomingCity.isNotEmpty) {
      _bindCity(incomingCity);
    }
    log = next;
    final speed = (payload['speedMps'] as num?)?.toDouble();
    if (speed != null) currentSpeedMps = speed;
    error = null;
    notifyListeners();
    _pushLive(next.lastPoint);
    unawaited(_applyWakelock());
    if (type == 'completed' && !(_completeWait?.isCompleted ?? true)) {
      _completeWait?.complete(next);
    }
  }

  void _schedulePersist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(seconds: 8), () {
      final current = log;
      if (current != null) unawaited(_store.upsertTripLog(current));
    });
  }

  Future<void> _set(TripLog next, {bool persist = true}) async {
    log = next;
    notifyListeners();
    if (persist) await _store.upsertTripLog(next);
  }

  void _bindCity(String? nextCityId) {
    final id = nextCityId ?? TripSession.city.id;
    cityId = id;
    _store = JourneyStore(id);
  }

  void _pushLive(LatLng? point) {
    if (point != null) unawaited(LiveShare.instance.push(point));
  }

  Future<void> _applyWakelock() async {
    final awake = _settings.keepAwake && log?.status == TripStatus.tracking;
    if (awake) {
      await WakelockPlus.enable();
    } else {
      await WakelockPlus.disable();
    }
  }

  Map<String, dynamic>? _decodeMap(Object data) {
    try {
      final decoded = data is String ? jsonDecode(data) : data;
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries)
            entry.key.toString(): entry.value,
        };
      }
    } catch (_) {}
    return null;
  }
}
