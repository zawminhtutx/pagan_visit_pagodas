import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/services/trip_tracking_policy.dart';

class LocationService {
  const LocationService();

  Future<LatLng> current() async {
    await ensurePermission();
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return LatLng(position.latitude, position.longitude);
  }

  Future<LatLng?> currentOrNull() async {
    try {
      return await current();
    } catch (_) {
      return null;
    }
  }

  static double metersBetween(LatLng from, LatLng to) =>
      Geolocator.distanceBetween(
        from.latitude,
        from.longitude,
        to.latitude,
        to.longitude,
      );

  static String formatDistance(double meters) {
    if (!meters.isFinite) return '';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  /// While-in-use permission, prompting if needed. This is all trip
  /// tracking strictly requires: the Android foreground service and
  /// iOS background-location mode keep it recording while the app is
  /// backgrounded. "Always" only adds survival across an app kill,
  /// so it is requested separately and never blocks a trip.
  Future<LocationPermission> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Location service ကို ဖွင့်ပေးပါ။');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission ကို ခွင့်ပြုပေးပါ။');
    }
    return permission;
  }

  /// Current background access without prompting.
  Future<BackgroundLocationAccess> backgroundAccess() async {
    try {
      return backgroundAccessFor(await Geolocator.checkPermission());
    } catch (_) {
      return BackgroundLocationAccess.denied;
    }
  }

  /// Asks to upgrade while-in-use to "always" (Android 11+ sends the
  /// user to the system settings page for this; iOS shows its
  /// upgrade prompt). Returns the resulting access. Never throws:
  /// staying on while-in-use is a supported degraded mode, not an
  /// error, so callers just show the background-tracking note.
  Future<BackgroundLocationAccess> requestBackgroundAccess() async {
    try {
      await ensurePermission();
      if (await backgroundAccess() == BackgroundLocationAccess.always) {
        return BackgroundLocationAccess.always;
      }
      // geolocator first: on iOS, with the Always usage string in
      // Info.plist, this drives the when-in-use -> Always upgrade
      // prompt. (permission_handler's iOS side needs Podfile
      // PERMISSION_LOCATION macros, which this repo does not check
      // in, so it cannot be the only path.)
      await Geolocator.requestPermission();
      if (await backgroundAccess() == BackgroundLocationAccess.always) {
        return BackgroundLocationAccess.always;
      }
      // Android: background location is a separate settings-page
      // grant (ACCESS_BACKGROUND_LOCATION); permission_handler
      // drives that flow.
      await Permission.locationAlways.request();
    } catch (_) {
      // Fall through to reporting whatever access we have.
    }
    return backgroundAccess();
  }

  /// Opens the app's system settings page (where "Allow all the
  /// time" / "Always" lives after a denial). Best-effort.
  Future<void> openSystemSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {}
  }

  /// GPS stream for an ongoing trip, sampled per [profile] (see
  /// TripTrackingPolicy for the battery tradeoffs).
  ///
  /// [ownNotification] is for the main-isolate fallback stream: on
  /// Android geolocator then runs its own location foreground
  /// service. When the keep-alive foreground service owns recording
  /// it passes false, so there is exactly one notification.
  Stream<Position> watchTrip({
    bool ownNotification = true,
    GpsProfile profile = GpsProfile.slow,
    TransportMode mode = TransportMode.car,
  }) async* {
    await ensurePermission();
    final sampling = TripTrackingPolicy.samplingFor(profile);
    yield* Geolocator.getPositionStream(
      locationSettings: _settingsFor(sampling, mode, ownNotification),
    );
  }

  LocationSettings _settingsFor(
    GpsSampling sampling,
    TransportMode mode,
    bool ownNotification,
  ) {
    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: sampling.accuracy,
        distanceFilter: sampling.distanceFilterMeters,
        intervalDuration: sampling.interval,
        foregroundNotificationConfig: ownNotification
            ? const ForegroundNotificationConfig(
                notificationTitle: 'ခရီးမှတ်တမ်း',
                notificationText: 'ခရီးစဉ် လမ်းကြောင်း မှတ်တမ်းတင်နေပါသည်။',
                enableWakeLock: true,
                setOngoing: true,
              )
            : null,
      );
    }
    if (Platform.isIOS || Platform.isMacOS) {
      return AppleSettings(
        accuracy: sampling.accuracy,
        distanceFilter: sampling.distanceFilterMeters,
        activityType: switch (mode) {
          TransportMode.walk ||
          TransportMode.bicycle ||
          TransportMode.eBike => ActivityType.fitness,
          _ => ActivityType.automotiveNavigation,
        },
        // We do our own auto-pause; iOS pausing updates on its own
        // would not resume them in the background.
        pauseLocationUpdatesAutomatically: false,
        // Requires the `location` UIBackgroundModes entry in
        // Info.plist; with it, recording continues backgrounded and
        // (with Always permission) after the app is terminated.
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    return LocationSettings(
      accuracy: sampling.accuracy,
      distanceFilter: sampling.distanceFilterMeters,
    );
  }
}
