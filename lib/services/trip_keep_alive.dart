import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';
import 'package:bagan_pilgrimage/models/user_journey.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/services/trip_engine.dart';
import 'package:bagan_pilgrimage/services/trip_tracking_policy.dart';

@pragma('vm:entry-point')
void tripKeepAliveCallback() {
  FlutterForegroundTask.setTaskHandler(_TripKeepAliveHandler());
}

class TripKeepAlive {
  static const cityKey = 'trip_city_id';
  static const tripKey = 'trip_id';
  static const _serviceId = 8842;

  static bool shouldRun(TripLog? log) => log?.hasStarted == true;

  static void init() {
    if (kIsWeb) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'trip_tracking',
        channelName: 'ခရီးစဉ်',
        channelDescription: 'ခရီးစဉ် Finish မလုပ်မချင်း မှတ်တမ်းတင်နေပါသည်။',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        // 15 s is plenty for the notification clock; the GPS stream
        // drives recording, not this tick. Publishing the whole log
        // every 5 s was pure battery/CPU cost in the background.
        eventAction: ForegroundTaskEventAction.repeat(15000),
        // Resume recording after a reboot mid-trip (needs
        // RECEIVE_BOOT_COMPLETED; the handler re-checks that a trip
        // is actually ongoing before listening, and stop() on
        // finish/cancel prevents resurrection).
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
        // Recording needs GPS, not Wi-Fi; holding a wifi lock for a
        // whole trip only drains battery.
        allowWifiLock: false,
        allowAutoRestart: true,
        stopWithTask: false,
      ),
    );
  }

  static void addListener(DataCallback callback) {
    if (kIsWeb) return;
    FlutterForegroundTask.addTaskDataCallback(callback);
  }

  static void removeListener(DataCallback callback) {
    if (kIsWeb) return;
    FlutterForegroundTask.removeTaskDataCallback(callback);
  }

  static Future<bool> get isRunning async {
    if (kIsWeb) return false;
    try {
      return await FlutterForegroundTask.isRunningService;
    } catch (_) {
      return false;
    }
  }

  static void send(Map<String, dynamic> command) {
    if (kIsWeb) return;
    FlutterForegroundTask.sendDataToTask(jsonEncode(command));
  }

  static Future<bool> start({
    required String cityId,
    required String tripId,
  }) async {
    if (kIsWeb || !Platform.isAndroid && !Platform.isIOS) return false;
    init();
    await FlutterForegroundTask.saveData(key: cityKey, value: cityId);
    await FlutterForegroundTask.saveData(key: tripKey, value: tripId);
    try {
      final notification =
          await FlutterForegroundTask.checkNotificationPermission();
      if (notification != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
      if (Platform.isAndroid &&
          !await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
      }
      if (await FlutterForegroundTask.isRunningService) return true;
      final result = await FlutterForegroundTask.startService(
        serviceId: _serviceId,
        serviceTypes: const [ForegroundServiceTypes.location],
        notificationTitle: 'ခရီးမှတ်တမ်း',
        notificationText: 'ခရီးစဉ် လမ်းကြောင်း မှတ်တမ်းတင်နေပါသည်။',
        callback: tripKeepAliveCallback,
      );
      return result is ServiceRequestSuccess;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    if (kIsWeb) return;
    try {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {}
    await FlutterForegroundTask.removeData(key: cityKey);
    await FlutterForegroundTask.removeData(key: tripKey);
  }
}

class _TripKeepAliveHandler extends TaskHandler {
  final _location = const LocationService();
  JourneyStore _store = JourneyStore();
  StreamSubscription<Position>? _sub;
  Timer? _persistTimer;
  TripLog? _log;
  String _cityId = '';
  double _speedMps = 0;
  GpsProfile _profile = GpsProfile.slow;
  DateTime _profileSince = DateTime.now();
  bool _switchingProfile = false;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    DartPluginRegistrant.ensureInitialized();
    JourneyStore.afterWrite = null;
    await AppSettings.instance.load();
    await _loadLiveTrip();
    if (_log == null || !TripKeepAlive.shouldRun(_log)) return;
    await _listen();
    _publish();
    _updateNotification();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _updateNotification();
    _publish();
    // A stationary user may emit no fixes at all, so the switch to
    // the cheap stationary profile cannot rely on _onPosition.
    _maybeSwitchProfile();
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _sub?.cancel();
    _sub = null;
    _persistTimer?.cancel();
    final current = _log;
    if (current != null) await _store.upsertTripLog(current);
  }

  @override
  void onReceiveData(Object data) {
    unawaited(_handleCommand(_decodeMap(data)));
  }

  @override
  void onNotificationPressed() {
    try {
      FlutterForegroundTask.launchApp();
    } catch (_) {}
  }

  Future<void> _loadLiveTrip() async {
    final app = await JourneyStore.loadApp();
    final savedCity = await FlutterForegroundTask.getData<String>(
      key: TripKeepAlive.cityKey,
    );
    final savedTrip = await FlutterForegroundTask.getData<String>(
      key: TripKeepAlive.tripKey,
    );
    LiveTripRef? live;
    if (savedCity != null && savedTrip != null) {
      for (final log in app.journeyFor(savedCity).tripLogs) {
        if (log.id == savedTrip && log.hasStarted) {
          live = LiveTripRef(cityId: savedCity, log: log);
          break;
        }
      }
    }
    live ??= app.liveTrip;
    if (live == null) return;
    _cityId = live.cityId;
    _store = JourneyStore(live.cityId);
    _log = live.log;
  }

  Future<void> _listen() async {
    await _sub?.cancel();
    try {
      await _location.ensurePermission();
      _profile = _desiredProfile();
      _profileSince = DateTime.now();
      _sub = _location
          .watchTrip(
            ownNotification: false,
            profile: _profile,
            mode: _log?.mode ?? TransportMode.car,
          )
          .listen(
        _onPosition,
        onError: (Object err) {
          _send({
            'type': 'error',
            'message': err.toString().replaceFirst('Exception: ', ''),
          });
        },
      );
    } catch (err) {
      _send({
        'type': 'error',
        'message': err.toString().replaceFirst('Exception: ', ''),
      });
    }
  }

  GpsProfile _desiredProfile() {
    final current = _log;
    if (current == null) return GpsProfile.slow;
    final stillSince = current.stillSince;
    return TripTrackingPolicy.profileFor(
      status: current.status,
      mode: current.mode,
      speedMps: _speedMps,
      stillFor: stillSince == null
          ? null
          : DateTime.now().difference(stillSince),
    );
  }

  /// Re-subscribes the GPS stream when the adaptive profile changes
  /// (moving / slow / stationary / paused), with hysteresis so speed
  /// jitter does not thrash it. This is what makes a long stop cheap:
  /// 50 m / 30 s medium-accuracy fixes instead of 5 m / 2 s
  /// best-for-navigation.
  void _maybeSwitchProfile() {
    if (_switchingProfile || _log == null || !_log!.hasStarted) return;
    final next = _desiredProfile();
    if (!TripTrackingPolicy.shouldSwitch(
      current: _profile,
      next: next,
      lastSwitchAt: _profileSince,
      now: DateTime.now(),
    )) {
      return;
    }
    _switchingProfile = true;
    unawaited(
      _listen().whenComplete(() => _switchingProfile = false),
    );
  }

  void _onPosition(Position position) {
    final current = _log;
    if (current == null || !current.hasStarted) return;
    final sample = TripSample(
      point: LatLng(position.latitude, position.longitude),
      at: position.timestamp.toLocal(),
      speedMps: position.speed,
      accuracyMeters: position.accuracy,
    );
    _speedMps = position.speed.isFinite && position.speed > 0
        ? position.speed
        : _speedMps;
    if (current.status == TripStatus.paused) {
      _speedMps = sample.speedMps < current.mode.resumeSpeedMps
          ? 0
          : sample.speedMps;
    }
    final next = TripEngine.ingest(
      current,
      sample,
      autoPause: AppSettings.instance.autoPause,
    );
    final statusChanged = next.status != current.status;
    final grew = next.track.length != current.track.length;
    _log = next;
    if (next.status == TripStatus.paused) _speedMps = 0;
    _publish();
    if (statusChanged || grew) {
      unawaited(_store.upsertTripLog(next));
      if (statusChanged) _updateNotification();
    } else {
      _schedulePersist();
    }
    _maybeSwitchProfile();
  }

  Future<void> _handleCommand(Map<String, dynamic>? command) async {
    if (command == null) return;
    final cmd = command['cmd']?.toString();
    final current = _log;
    if (current == null) return;
    switch (cmd) {
      case 'pause':
        await _apply(TripEngine.pause(current, DateTime.now(), auto: false));
      case 'resume':
        await _apply(TripEngine.resume(current, DateTime.now()));
      case 'complete':
        final done = TripEngine.complete(current, DateTime.now());
        await _apply(done);
        await _sub?.cancel();
        _sub = null;
        _send({
          'type': 'completed',
          'cityId': _cityId,
          'speedMps': 0,
          'log': done.toJson(),
        });
      case 'cancel':
        final cancelled = TripEngine.cancel(current, DateTime.now());
        await _apply(cancelled);
        await _sub?.cancel();
        _sub = null;
        _send({
          'type': 'completed',
          'cityId': _cityId,
          'speedMps': 0,
          'log': cancelled.toJson(),
        });
      case 'setMode':
        await _apply(
          current.copyWith(mode: TransportMode.fromId(command['mode']?.toString())),
        );
      case 'addMedia':
        final raw = command['media'];
        if (raw is Map) {
          await _apply(
            TripEngine.addMedia(
              current,
              TripMedia.fromJson(Map<String, dynamic>.from(raw)),
            ),
          );
        }
      case 'mergeSync':
        // Server-sync fields stored by the main isolate; merge them into
        // this isolate's copy so persisting it cannot wipe them.
        final serverTripId = command['serverTripId']?.toString() ?? '';
        await _apply(
          current.copyWith(
            serverTripId: serverTripId.isEmpty
                ? current.serverTripId
                : serverTripId,
            syncState: TripSyncState.values.firstWhere(
              (state) => state.name == command['syncState']?.toString(),
              orElse: () => current.syncState,
            ),
            endLatitude: (command['endLatitude'] as num?)?.toDouble(),
            endLongitude: (command['endLongitude'] as num?)?.toDouble(),
            endPlaceName: command['endPlaceName']?.toString().isNotEmpty == true
                ? command['endPlaceName'].toString()
                : current.endPlaceName,
          ),
        );
      case 'autoPause':
        await AppSettings.instance.setAutoPause(command['value'] == true);
    }
  }

  Future<void> _apply(TripLog next) async {
    _log = next;
    await _store.upsertTripLog(next);
    _publish();
    _updateNotification();
    // Pause/resume/mode changes take effect on GPS sampling now,
    // not at the next fix (which, paused, may be 30 s away).
    if (next.hasStarted) _maybeSwitchProfile();
  }

  void _schedulePersist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(seconds: 4), () {
      final current = _log;
      if (current != null) unawaited(_store.upsertTripLog(current));
    });
  }

  void _publish() {
    final current = _log;
    if (current == null) return;
    _send({
      'type': 'log',
      'cityId': _cityId,
      'speedMps': _speedMps,
      'log': current.toJson(),
    });
  }

  void _updateNotification() {
    final current = _log;
    if (current == null) return;
    final now = DateTime.now();
    final status = current.isPaused ? 'ရပ်နား' : 'သွားနေသည်';
    unawaited(
      FlutterForegroundTask.updateService(
        notificationTitle: 'ခရီးမှတ်တမ်း  •  $status',
        notificationText:
            '${current.routeName}  •  ${TripLog.formatClock(current.movingDurationAt(now))}  •  ${TripLog.formatKm(current.distanceMeters)}',
      ),
    );
  }

  void _send(Map<String, dynamic> payload) {
    FlutterForegroundTask.sendDataToMain(jsonEncode(payload));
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
