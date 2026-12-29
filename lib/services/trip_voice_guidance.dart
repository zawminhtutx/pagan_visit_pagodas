import 'dart:math' as math;

import 'package:flutter_tts/flutter_tts.dart';
import 'package:latlong2/latlong.dart';

/// Offline voice guidance for an ongoing trip.
///
/// Announcements are decided locally from the trip distance and the
/// planned-route geometry (no network), and spoken with the device
/// text-to-speech engine, which runs on-device: once a Burmese (or
/// English) voice is installed on the phone, guidance works fully
/// offline. If no Burmese voice is available on the device, the
/// English wording is spoken instead of staying silent.
///
/// - Every completed kilometre is announced ("1 ကီလိုမီတာ …" /
///   "1 kilometer completed").
/// - On a planned route, a turn (bearing change of at least
///   [VoiceGuidanceEngine.turnThresholdDegrees] at a route point)
///   is announced ahead ("ရှေ့မှာ ဘယ်ဘက်ကွေ့ပါ" / "Turn left
///   ahead") and again at the turn ("ဘယ်ဘက်ကွေ့ပါ" / "Turn
///   left"). A free trip has no planned geometry, so only the
///   kilometre announcements apply there.

enum VoiceTurnDirection { left, right }

enum VoiceAnnouncementKind {
  kilometer,
  turnAhead,
  turnNow,
  tripStarted,
  offRouteRerouting,
  routeUpdated,
}

class VoiceAnnouncement {
  const VoiceAnnouncement.kilometer(this.km)
    : kind = VoiceAnnouncementKind.kilometer,
      direction = null;

  const VoiceAnnouncement.turn(this.kind, this.direction) : km = 0;

  const VoiceAnnouncement.simple(this.kind) : km = 0, direction = null;

  final VoiceAnnouncementKind kind;

  /// Completed kilometres, for [VoiceAnnouncementKind.kilometer].
  final int km;

  /// Turn direction, for turn announcements.
  final VoiceTurnDirection? direction;

  String get textMy => switch (kind) {
    VoiceAnnouncementKind.kilometer => '$km ကီလိုမီတာ သွားပြီးပါပြီ',
    VoiceAnnouncementKind.turnAhead =>
      direction == VoiceTurnDirection.left
          ? 'ရှေ့မှာ ဘယ်ဘက်ကွေ့ပါ'
          : 'ရှေ့မှာ ညာဘက်ကွေ့ပါ',
    VoiceAnnouncementKind.turnNow =>
      direction == VoiceTurnDirection.left
          ? 'ဘယ်ဘက်ကွေ့ပါ'
          : 'ညာဘက်ကွေ့ပါ',
    VoiceAnnouncementKind.tripStarted => 'ခရီးစဉ် စတင်ပါပြီ',
    VoiceAnnouncementKind.offRouteRerouting =>
      'လမ်းကြောင်း လွဲသွားပါသည်။ လမ်းကြောင်း အသစ် ပြန်ရှာနေပါသည်',
    VoiceAnnouncementKind.routeUpdated => 'လမ်းကြောင်း အသစ် ရပါပြီ',
  };

  String get textEn => switch (kind) {
    VoiceAnnouncementKind.kilometer =>
      km == 1 ? '1 kilometer completed' : '$km kilometers completed',
    VoiceAnnouncementKind.turnAhead =>
      direction == VoiceTurnDirection.left
          ? 'Turn left ahead'
          : 'Turn right ahead',
    VoiceAnnouncementKind.turnNow =>
      direction == VoiceTurnDirection.left ? 'Turn left' : 'Turn right',
    VoiceAnnouncementKind.tripStarted => 'Trip started',
    VoiceAnnouncementKind.offRouteRerouting =>
      'You are off route. Finding a new route',
    VoiceAnnouncementKind.routeUpdated => 'New route ready',
  };
}

class _PlannedTurn {
  _PlannedTurn(this.point, this.direction);

  final LatLng point;
  final VoiceTurnDirection direction;
  bool advanceAnnounced = false;
  bool nowAnnounced = false;
}

/// Pure announcement logic (no TTS, no platform channels) so it can
/// be unit-tested. Feed it the live trip distance/position; it
/// returns the announcements that became due.
class VoiceGuidanceEngine {
  /// Bearing change at a planned-route point that counts as a turn.
  static const double turnThresholdDegrees = 35;

  /// Route segments shorter than this are ignored when detecting
  /// turns, so dense/noisy geometry does not invent turns.
  static const double minSegmentMeters = 40;

  /// "Turn left/right ahead" fires within this distance of the turn.
  static const double turnAheadMeters = 200;

  /// "Turn left/right" fires within this distance of the turn.
  static const double turnNowMeters = 50;

  String? _tripId;
  int _nextKm = 1;
  List<_PlannedTurn> _turns = const [];
  String _routeSignature = '';

  /// Starts (or resumes) guidance for [tripId]. The kilometre
  /// baseline is taken from the current distance, so resuming a
  /// trip at 5.2 km does not re-announce the first 5 km. Calling
  /// this again for the same trip keeps the announcement state.
  void startTrip(String tripId, double distanceMeters) {
    if (_tripId == tripId) return;
    _tripId = tripId;
    _nextKm = (distanceMeters / 1000).floor() + 1;
    for (final turn in _turns) {
      turn.advanceAnnounced = false;
      turn.nowAnnounced = false;
    }
  }

  /// Registers the planned route geometry (ordered route points /
  /// stops). Turns are derived from the bearing change at each
  /// interior point. Re-registering the same route is a no-op, so
  /// announced turns are not repeated when the tracking screen is
  /// reopened. An empty/short route clears turn guidance.
  void setPlannedRoute(List<LatLng> points) {
    final signature = points
        .map(
          (point) =>
              '${point.latitude.toStringAsFixed(6)},'
              '${point.longitude.toStringAsFixed(6)}',
        )
        .join(';');
    if (signature == _routeSignature) return;
    _routeSignature = signature;
    // Road geometry (OSRM) is dense — vertices a few metres apart —
    // so thin it to one point per [minSegmentMeters] first, or the
    // turn detector below would reject every segment as too short
    // and no turn would ever be announced on a real road route.
    final simplified = <LatLng>[];
    for (final point in points) {
      if (simplified.isEmpty ||
          distanceMetersBetween(simplified.last, point) >=
              minSegmentMeters) {
        simplified.add(point);
      }
    }
    if (points.isNotEmpty &&
        (simplified.isEmpty || simplified.last != points.last)) {
      simplified.add(points.last);
    }
    _turns = [
      for (var i = 1; i + 1 < simplified.length; i++)
        if (_turnAt(simplified[i - 1], simplified[i], simplified[i + 1])
            case final direction?)
          _PlannedTurn(simplified[i], direction),
    ];
  }

  VoiceTurnDirection? _turnAt(LatLng before, LatLng at, LatLng after) {
    if (distanceMetersBetween(before, at) < minSegmentMeters ||
        distanceMetersBetween(at, after) < minSegmentMeters) {
      return null;
    }
    final delta = bearingDeltaDegrees(
      bearingDegrees(before, at),
      bearingDegrees(at, after),
    );
    if (delta.abs() < turnThresholdDegrees) return null;
    // Bearing grows clockwise from north, so a positive change is a
    // right turn and a negative change is a left turn.
    return delta > 0 ? VoiceTurnDirection.right : VoiceTurnDirection.left;
  }

  /// Announcements that became due at the current trip
  /// [distanceMeters] / [position]. Each kilometre and each turn
  /// stage is announced once.
  List<VoiceAnnouncement> update({
    required double distanceMeters,
    LatLng? position,
  }) {
    final announcements = <VoiceAnnouncement>[];
    if (distanceMeters >= _nextKm * 1000) {
      // A GPS jump can cross several kilometres at once; announce
      // only the latest completed kilometre, not a backlog.
      final km = (distanceMeters / 1000).floor();
      announcements.add(VoiceAnnouncement.kilometer(km));
      _nextKm = km + 1;
    }
    if (position != null) {
      for (final turn in _turns) {
        if (turn.nowAnnounced) continue;
        final distance = distanceMetersBetween(position, turn.point);
        if (distance <= turnNowMeters) {
          turn.advanceAnnounced = true;
          turn.nowAnnounced = true;
          announcements.add(
            VoiceAnnouncement.turn(
              VoiceAnnouncementKind.turnNow,
              turn.direction,
            ),
          );
        } else if (distance <= turnAheadMeters && !turn.advanceAnnounced) {
          turn.advanceAnnounced = true;
          announcements.add(
            VoiceAnnouncement.turn(
              VoiceAnnouncementKind.turnAhead,
              turn.direction,
            ),
          );
        } else if (turn.advanceAnnounced && distance > turnAheadMeters + 100) {
          // Passed the turn without entering the "now" radius
          // (sparse GPS): do not announce it late on a later pass.
          turn.nowAnnounced = true;
        }
      }
    }
    return announcements;
  }

  static double bearingDegrees(LatLng from, LatLng to) {
    final lat1 = _radians(from.latitude);
    final lat2 = _radians(to.latitude);
    final deltaLng = _radians(to.longitude - from.longitude);
    final y = math.sin(deltaLng) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(deltaLng);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  /// Signed smallest change from bearing [from] to bearing [to],
  /// in (-180, 180]. Positive means turning right.
  static double bearingDeltaDegrees(double from, double to) {
    var delta = (to - from) % 360;
    if (delta > 180) delta -= 360;
    if (delta < -180) delta += 360;
    return delta;
  }

  static double distanceMetersBetween(LatLng a, LatLng b) {
    const earthRadiusMeters = 6371000.0;
    final deltaLat = _radians(b.latitude - a.latitude);
    final deltaLng = _radians(b.longitude - a.longitude);
    final lat1 = _radians(a.latitude);
    final lat2 = _radians(b.latitude);
    final h =
        math.sin(deltaLat / 2) * math.sin(deltaLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(deltaLng / 2) *
            math.sin(deltaLng / 2);
    return 2 * earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
  }

  static double _radians(double degrees) => degrees * math.pi / 180;
}

/// Speaks [VoiceAnnouncement]s with the on-device TTS engine.
/// Fully offline: no network is used; the only requirement is a
/// voice for the language installed on the phone.
class TripVoiceGuidance {
  TripVoiceGuidance._();

  static final TripVoiceGuidance instance = TripVoiceGuidance._();

  final FlutterTts _tts = FlutterTts();
  bool _configured = false;
  bool? _burmeseAvailable;
  String? _language;

  Future<void> speakAnnouncement(
    VoiceAnnouncement announcement,
    String localeCode,
  ) async {
    try {
      await _configure();
      var language = 'en-US';
      var text = announcement.textEn;
      if (localeCode != 'en' && await _isBurmeseAvailable()) {
        language = 'my-MM';
        text = announcement.textMy;
      }
      if (_language != language) {
        await _tts.setLanguage(language);
        _language = language;
      }
      await _tts.speak(text);
    } catch (_) {
      // Voice guidance must never break trip recording; a missing
      // TTS engine/voice simply stays silent.
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> _configure() async {
    if (_configured) return;
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    // Queue announcements (e.g. kilometre + turn together) instead
    // of cutting the previous one off.
    await _tts.setQueueMode(1);
    await _tts.awaitSpeakCompletion(false);
    // Only mark configured after every call succeeded, so a TTS
    // engine that was not ready yet is retried on the next
    // announcement instead of staying silent for the whole trip.
    _configured = true;
  }

  Future<bool> _isBurmeseAvailable() async {
    final cached = _burmeseAvailable;
    if (cached != null) return cached;
    var available = false;
    try {
      final result = await _tts.isLanguageAvailable('my-MM');
      available = result == true || result == 1;
    } catch (_) {}
    _burmeseAvailable = available;
    return available;
  }
}
