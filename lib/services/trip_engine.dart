import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/trip_log.dart';

class TripSample {
  const TripSample({
    required this.point,
    required this.at,
    required this.speedMps,
    this.accuracyMeters = 0,
  });

  final LatLng point;
  final DateTime at;
  final double speedMps;
  final double accuracyMeters;
}

class TripEngine {
  static const maxAccuracyMeters = 45.0;
  static const jitterMeters = 8.0;
  static const trackEveryMeters = 40.0;
  static const maxTrackPoints = 500;
  static const _earth = Distance();

  static double metersBetween(LatLng from, LatLng to) =>
      _earth.as(LengthUnit.Meter, from, to);

  static TripLog ingest(
    TripLog log,
    TripSample sample, {
    bool autoPause = true,
  }) {
    if (!log.isOpen || log.status == TripStatus.ready) {
      return log;
    }
    if (sample.accuracyMeters > maxAccuracyMeters && log.lastPoint != null) {
      return log;
    }

    final last = log.lastPoint;
    final moved = last == null
        ? 0.0
        : metersBetween(last, sample.point);
    final elapsedSec = last == null || log.lastAt == null
        ? 0.0
        : sample.at.difference(log.lastAt!).inMilliseconds / 1000;
    final computedSpeed = elapsedSec > 0.4 ? moved / elapsedSec : 0.0;
    final gpsSpeed = sample.speedMps.isFinite && sample.speedMps >= 0
        ? sample.speedMps
        : 0.0;
    final speed = gpsSpeed > 0.15 ? gpsSpeed : computedSpeed;
    final stationary = moved < jitterMeters && speed < log.mode.pauseSpeedMps;

    if (last == null) {
      return _withPosition(log, sample, addTrack: true);
    }

    if (log.status == TripStatus.tracking) {
      if (stationary) {
        if (!autoPause) {
          // Keep stillSince so the stationary GPS profile (60 s) is
          // reachable with auto-pause off (Codex P2 on #23); the trip
          // itself stays tracking.
          return log.copyWith(
            lastAt: sample.at,
            stillSince: log.stillSince ?? sample.at,
          );
        }
        final stillSince = log.stillSince ?? sample.at;
        var next = log.copyWith(stillSince: stillSince, lastAt: sample.at);
        if (sample.at.difference(stillSince) >= log.mode.pauseAfter) {
          next = pause(next, sample.at, auto: true);
        }
        return next;
      }
      return _move(log, sample, moved);
    }

    if (log.status == TripStatus.paused) {
      if (!autoPause) {
        return log.copyWith(lastAt: sample.at);
      }
      final movingAgain =
          !stationary && speed >= log.mode.resumeSpeedMps;
      if (!movingAgain) {
        return log.copyWith(lastAt: sample.at);
      }
      return _move(resume(log, sample.at), sample, moved);
    }

    return log;
  }

  static TripLog begin(TripLog log, DateTime now) {
    if (log.status == TripStatus.paused) return resume(log, now);
    if (log.status != TripStatus.ready) return log;
    // The trip starts when Start is tapped, not when the ready
    // map / prepared log was created. Restamp startedAt (and zero
    // the counters) so time spent looking at the route before
    // Start never counts as trip time.
    return log.copyWith(
      status: TripStatus.tracking,
      startedAt: now,
      runningSince: now,
      movingMs: 0,
      pausedMs: 0,
      autoPaused: false,
      clearPausedAt: true,
      clearStillSince: true,
      clearEndedAt: true,
    );
  }

  static TripLog pause(TripLog log, DateTime now, {required bool auto}) {
    if (log.status != TripStatus.tracking) return log;
    var movingMs = log.movingMs;
    if (log.runningSince != null) {
      movingMs += now.difference(log.runningSince!).inMilliseconds;
    }
    return log.copyWith(
      status: TripStatus.paused,
      autoPaused: auto,
      pausedAt: now,
      movingMs: movingMs,
      clearRunningSince: true,
      clearStillSince: true,
    );
  }

  static TripLog resume(TripLog log, DateTime now) {
    if (log.status != TripStatus.paused) return log;
    var pausedMs = log.pausedMs;
    if (log.pausedAt != null) {
      pausedMs += now.difference(log.pausedAt!).inMilliseconds;
    }
    return log.copyWith(
      status: TripStatus.tracking,
      autoPaused: false,
      pausedMs: pausedMs,
      runningSince: now,
      clearPausedAt: true,
      clearStillSince: true,
    );
  }

  static TripLog complete(TripLog log, DateTime now) {
    if (!log.isOpen) return log;
    var current = log;
    if (current.status == TripStatus.tracking) {
      current = pause(current, now, auto: false);
    } else if (current.status == TripStatus.paused && current.pausedAt != null) {
      current = current.copyWith(
        pausedMs:
            current.pausedMs +
            now.difference(current.pausedAt!).inMilliseconds,
        clearPausedAt: true,
      );
    }
    return current.copyWith(
      status: TripStatus.completed,
      endedAt: now,
      autoPaused: false,
      clearRunningSince: true,
      clearStillSince: true,
    );
  }

  /// Cancels an open trip. The record is kept (status cancelled) so a
  /// queued server cancel can still be retried; the user can delete it
  /// from history afterwards.
  static TripLog cancel(TripLog log, DateTime now) {
    if (!log.isOpen) return log;
    var current = log;
    if (current.status == TripStatus.tracking) {
      current = pause(current, now, auto: false);
    } else if (current.status == TripStatus.paused && current.pausedAt != null) {
      current = current.copyWith(
        pausedMs:
            current.pausedMs +
            now.difference(current.pausedAt!).inMilliseconds,
        clearPausedAt: true,
      );
    }
    return current.copyWith(
      status: TripStatus.cancelled,
      endedAt: now,
      autoPaused: false,
      clearRunningSince: true,
      clearStillSince: true,
    );
  }

  static TripLog addMedia(TripLog log, TripMedia media) {
    final items = [...log.media, media]
      ..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
    return log.copyWith(media: items);
  }

  static TripLog removeMedia(TripLog log, String mediaId) => log.copyWith(
    media: [for (final item in log.media) if (item.id != mediaId) item],
  );

  static TripLog trimTrack(TripLog log, int from, int to) {
    if (log.track.isEmpty) return log;
    final start = from.clamp(0, log.track.length - 1);
    final end = to.clamp(start, log.track.length - 1);
    final slice = log.track.sublist(start, end + 1);
    var distance = 0.0;
    for (var i = 1; i < slice.length; i++) {
      distance += metersBetween(slice[i - 1].point, slice[i].point);
    }
    final first = slice.first;
    final last = slice.last;
    return log.copyWith(
      startedAt: first.at,
      lastAt: last.at,
      lastLatitude: last.latitude,
      lastLongitude: last.longitude,
      distanceMeters: distance,
      track: slice,
    );
  }

  static TripLog _move(TripLog log, TripSample sample, double moved) {
    final addTrack =
        log.track.isEmpty ||
        metersBetween(log.track.last.point, sample.point) >= trackEveryMeters;
    return _withPosition(
      log.copyWith(
        distanceMeters: log.distanceMeters + moved,
        clearStillSince: true,
      ),
      sample,
      addTrack: addTrack,
    );
  }

  static TripLog _withPosition(
    TripLog log,
    TripSample sample, {
    required bool addTrack,
  }) {
    var track = log.track;
    if (addTrack) {
      track = [
        ...track,
        TripTrackPoint(
          latitude: sample.point.latitude,
          longitude: sample.point.longitude,
          at: sample.at,
        ),
      ];
      if (track.length > maxTrackPoints) {
        track = [
          track.first,
          for (var i = 1; i < track.length - 1; i += 2) track[i],
          track.last,
        ];
      }
    }
    return log.copyWith(
      lastLatitude: sample.point.latitude,
      lastLongitude: sample.point.longitude,
      lastAt: sample.at,
      track: track,
    );
  }
}
