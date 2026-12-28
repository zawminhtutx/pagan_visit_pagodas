import 'package:geolocator/geolocator.dart';

import 'package:bagan_pilgrimage/models/transport_mode.dart';
import 'package:bagan_pilgrimage/models/trip_log.dart';

/// Battery-conscious GPS sampling for an ongoing trip.
///
/// Before this, tracking always ran `bestForNavigation` with a 5 m
/// distance filter and a 2 s interval, even while the user sat in a
/// tea shop for an hour. The route only stores a point every ~40 m
/// (TripEngine.trackEveryMeters), so sampling far denser than that
/// mostly burns battery. Profiles trade a little route smoothness
/// for a lot of battery:
///
/// - [moving]: fast travel. High accuracy, 10 m / 3 s.
/// - [slow]: walking / cycling pace, where 10 m would cut corners.
///   High accuracy, 5 m / 3 s.
/// - [stationary]: tracking but still for a while (auto-pause may be
///   off, or the pause has not triggered yet). Medium accuracy,
///   25 m / 15 s — enough to notice movement starting again.
/// - [paused]: manually or auto paused. Medium accuracy, 50 m / 30 s,
///   just enough to detect the resume speed. A paused trip that is
///   carried 50 m before resuming loses that first stretch from the
///   route; that is the accepted cost of not draining the battery
///   during a long stop.
///
/// Pure and unit-tested; the stream owners (LiveTripTracker fallback
/// and the keep-alive isolate) re-subscribe when the profile changes,
/// with hysteresis so GPS speed jitter does not thrash the stream.
enum GpsProfile { moving, slow, stationary, paused }

class GpsSampling {
  const GpsSampling({
    required this.profile,
    required this.accuracy,
    required this.distanceFilterMeters,
    required this.interval,
  });

  final GpsProfile profile;
  final LocationAccuracy accuracy;
  final int distanceFilterMeters;

  /// Android interval hint; iOS has no interval, the distance filter
  /// and accuracy drive its power use.
  final Duration interval;
}

class TripTrackingPolicy {
  TripTrackingPolicy._();

  /// Still this long (while still "tracking") counts as stationary.
  /// Longer than every mode's auto-pause delay, so with auto-pause on
  /// the trip pauses first and this only applies when it is off.
  static const stationaryAfter = Duration(seconds: 60);

  /// Minimum time between profile switches, except entering/leaving
  /// [GpsProfile.paused], which applies immediately.
  static const switchHysteresis = Duration(seconds: 20);

  static GpsSampling samplingFor(GpsProfile profile) => switch (profile) {
    GpsProfile.moving => const GpsSampling(
      profile: GpsProfile.moving,
      accuracy: LocationAccuracy.high,
      distanceFilterMeters: 10,
      interval: Duration(seconds: 3),
    ),
    GpsProfile.slow => const GpsSampling(
      profile: GpsProfile.slow,
      accuracy: LocationAccuracy.high,
      distanceFilterMeters: 5,
      interval: Duration(seconds: 3),
    ),
    GpsProfile.stationary => const GpsSampling(
      profile: GpsProfile.stationary,
      accuracy: LocationAccuracy.medium,
      distanceFilterMeters: 25,
      interval: Duration(seconds: 15),
    ),
    GpsProfile.paused => const GpsSampling(
      profile: GpsProfile.paused,
      accuracy: LocationAccuracy.medium,
      distanceFilterMeters: 50,
      interval: Duration(seconds: 30),
    ),
  };

  /// Picks the profile for the trip's current state. [speedMps] is the
  /// latest GPS speed (0 when unknown); [stillFor] is how long the
  /// trip has been below its mode's pause speed, if known.
  static GpsProfile profileFor({
    required TripStatus status,
    required TransportMode mode,
    required double speedMps,
    Duration? stillFor,
  }) {
    if (status == TripStatus.paused) return GpsProfile.paused;
    final speed = speedMps.isFinite && speedMps > 0 ? speedMps : 0.0;
    if (speed < mode.pauseSpeedMps &&
        stillFor != null &&
        stillFor >= stationaryAfter) {
      return GpsProfile.stationary;
    }
    // Walking/cycling routes bend within a few metres; keep the dense
    // filter until clearly vehicle-fast.
    if (speed < 2.5) return GpsProfile.slow;
    return GpsProfile.moving;
  }

  /// Whether switching from [current] to [next] should happen now.
  /// Pause/resume switches are immediate (battery and resume
  /// detection both matter); the rest wait out the hysteresis.
  static bool shouldSwitch({
    required GpsProfile current,
    required GpsProfile next,
    required DateTime lastSwitchAt,
    required DateTime now,
  }) {
    if (current == next) return false;
    if (current == GpsProfile.paused || next == GpsProfile.paused) {
      return true;
    }
    // Leaving stationary means the user is moving again; do not sit
    // on a 25 m filter for another hysteresis window.
    if (current == GpsProfile.stationary) return true;
    return now.difference(lastSwitchAt) >= switchHysteresis;
  }
}

/// How much location access the app currently has, for background
/// tracking. Tracking works in every state except [denied]; the
/// difference is what survives the app being closed:
///
/// - [always]: full background tracking, including relaunch after
///   the OS kills the app mid-trip.
/// - [whileInUse]: degraded. Android's foreground service (started
///   while the app was open) and iOS background location keep
///   recording while the app is backgrounded, but if the user
///   swipe-kills the app or the OS reclaims it, recording may not
///   resume until the app is opened again. The trip itself is
///   persisted either way and resumes on next open.
/// - [denied]: no GPS; the trip clock still runs and the route has
///   a gap until permission is granted.
enum BackgroundLocationAccess { always, whileInUse, denied }

BackgroundLocationAccess backgroundAccessFor(LocationPermission permission) =>
    switch (permission) {
      LocationPermission.always => BackgroundLocationAccess.always,
      LocationPermission.whileInUse => BackgroundLocationAccess.whileInUse,
      _ => BackgroundLocationAccess.denied,
    };
