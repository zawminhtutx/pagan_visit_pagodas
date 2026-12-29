import 'dart:math' as math;
import 'dart:typed_data';

import 'package:bagan_pilgrimage/models/models.dart';

/// Presentation choices that make an auto-created trip blog feel
/// like a short travel film instead of a data dump: cover photo,
/// template, hook caption and background music.
///
/// Pure/offline: no network, no bundled audio files. Music is
/// synthesized on-device (see [TripBlogMusic.synthesizeWav]) so it
/// works in airplane mode and adds nothing to the APK size.
///
/// Premium tie-in: two templates and two music tracks are marked
/// premium. Tapping them shows the upsell (unlimited photos/videos
/// per trip, HD, all templates/tracks) instead of applying them;
/// the free experience stays complete, just with fewer styles.
enum TripBlogTemplate {
  heritage('heritage', premium: false),
  photoJournal('photo_journal', premium: false),
  sunset('sunset', premium: true),
  midnight('midnight', premium: true);

  const TripBlogTemplate(this.id, {required this.premium});

  final String id;
  final bool premium;

  static TripBlogTemplate fromId(String? id) => values.firstWhere(
    (t) => t.id == id,
    orElse: () => TripBlogTemplate.heritage,
  );

  String nameFor(String languageCode) => switch ((this, languageCode)) {
    (TripBlogTemplate.heritage, 'en') => 'Heritage',
    (TripBlogTemplate.heritage, _) => 'ရှေးဟောင်း',
    (TripBlogTemplate.photoJournal, 'en') => 'Photo journal',
    (TripBlogTemplate.photoJournal, _) => 'ဓာတ်ပုံမှတ်တမ်း',
    (TripBlogTemplate.sunset, 'en') => 'Sunset',
    (TripBlogTemplate.sunset, _) => 'နေဝင်ချိန်',
    (TripBlogTemplate.midnight, 'en') => 'Midnight',
    (TripBlogTemplate.midnight, _) => 'ညဉ့်နက်',
  };
}

enum TripBlogMusicTrack {
  none('none', premium: false),
  calm('calm', premium: false),
  warm('warm', premium: false),
  sunrise('sunrise', premium: true),
  celebration('celebration', premium: true);

  const TripBlogMusicTrack(this.id, {required this.premium});

  final String id;
  final bool premium;

  static TripBlogMusicTrack fromId(String? id) => values.firstWhere(
    (t) => t.id == id,
    orElse: () => TripBlogMusicTrack.calm,
  );

  String nameFor(String languageCode) => switch ((this, languageCode)) {
    (TripBlogMusicTrack.none, 'en') => 'No music',
    (TripBlogMusicTrack.none, _) => 'ဂီတမပါ',
    (TripBlogMusicTrack.calm, 'en') => 'Calm',
    (TripBlogMusicTrack.calm, _) => 'အေးချမ်း',
    (TripBlogMusicTrack.warm, 'en') => 'Warm',
    (TripBlogMusicTrack.warm, _) => 'နွေးထွေး',
    (TripBlogMusicTrack.sunrise, 'en') => 'Sunrise',
    (TripBlogMusicTrack.sunrise, _) => 'နေထွက်',
    (TripBlogMusicTrack.celebration, 'en') => 'Celebration',
    (TripBlogMusicTrack.celebration, _) => 'ပျော်ရွှင်',
  };
}

abstract final class TripBlogStyle {
  /// Premium price shown in the upsell until the server premium
  /// config is wired into this surface. Admin-configurable price
  /// (default 25,000 MMK/month) lives on the backend; keep this
  /// fallback in sync with that default.
  static const premiumPriceMmk = 25000;

  static String premiumPriceLabel(String languageCode) =>
      languageCode == 'en'
      ? '25,000 MMK / month'
      : 'တစ်လ ၂၅,၀၀၀ ကျပ်';

  /// Photo moments that can serve as a cover, best first.
  ///
  /// Scoring favours what makes a viewer stop scrolling: a photo
  /// the user captioned, a larger (sharper) file, one taken in
  /// golden-hour light, and one from the middle of the trip rather
  /// than the car park at the start. The user can still pick any
  /// photo by hand in the share preview; this only chooses the
  /// default so the first thing seen is already the best shot.
  static List<TripMedia> coverCandidates(TripLog log) {
    final photos = [
      for (final item in log.timeline)
        if (!item.isVideo &&
            (item.relativePath.isNotEmpty ||
                item.remoteUrl.startsWith('http')))
          item,
    ];
    if (photos.length < 2) return photos;
    final start = log.startedAt;
    final end = log.endedAt ?? photos.last.capturedAt;
    final spanMs = math.max(1, end.difference(start).inMilliseconds);
    double score(TripMedia item) {
      var value = 0.0;
      if (item.caption.trim().isNotEmpty) value += 3;
      final size = item.sizeBytes ?? 0;
      if (size > 0) value += math.min(2, size / (1024 * 1024));
      final hour = item.capturedAt.hour + item.capturedAt.minute / 60;
      // Golden hour: early morning and late afternoon light.
      if ((hour >= 5.5 && hour <= 8) || (hour >= 16.5 && hour <= 18.5)) {
        value += 1.5;
      }
      final at = item.capturedAt.difference(start).inMilliseconds / spanMs;
      // Middle of the journey beats the first/last minutes.
      value += 1 - (at - 0.5).abs() * 2;
      if (item.latitude != null && item.longitude != null) value += 0.5;
      return value;
    }

    final ranked = [...photos]
      ..sort((a, b) => score(b).compareTo(score(a)));
    return ranked;
  }

  static TripMedia? bestCover(TripLog log) {
    final candidates = coverCandidates(log);
    return candidates.isEmpty ? null : candidates.first;
  }

  /// One short hook line for the opening scene / share card: place
  /// first, then the numbers that make it feel like a journey.
  /// Deliberately much shorter than the full blog caption.
  static String hookCaption(
    TripLog log, {
    List<String> placeNames = const [],
    String languageCode = 'my',
  }) {
    final en = languageCode == 'en';
    final end = log.endPlaceName.trim();
    final start = log.startPlaceName.trim();
    final place = placeNames.where((n) => n.trim().isNotEmpty).firstOrNull;
    final where = end.isNotEmpty
        ? end
        : (place?.trim() ?? (start.isNotEmpty ? start : log.routeName.trim()));
    final km = log.distanceKm;
    final kmText = km <= 0
        ? ''
        : km < 10
        ? '${km.toStringAsFixed(1)} km'
        : '${km.round()} km';
    final photos = log.media.where((m) => !m.isVideo).length;
    if (en) {
      final bits = [
        if (where.isNotEmpty) where,
        if (kmText.isNotEmpty) kmText,
        if (photos > 0) '$photos photos',
      ];
      return bits.isEmpty ? 'A trip to remember' : bits.join(' • ');
    }
    final bits = [
      if (where.isNotEmpty) where,
      if (kmText.isNotEmpty) kmText,
      if (photos > 0) 'ဓာတ်ပုံ $photos ပုံ',
    ];
    return bits.isEmpty ? 'မမေ့နိုင်တဲ့ ခရီးတစ်ခု' : bits.join(' • ');
  }
}

/// On-device synthesized background music for replay/blog playback.
///
/// A gentle chord arpeggio per track, rendered as 16-bit mono WAV
/// bytes the caller writes to a temp file and loops. Original,
/// royalty-free by construction, and offline.
abstract final class TripBlogMusic {
  static const sampleRate = 22050;

  /// Chord roots (Hz) cycled per track; calm/warm stay low and
  /// slow, premium tracks brighter/faster.
  static List<double> _roots(TripBlogMusicTrack track) => switch (track) {
    TripBlogMusicTrack.calm => [261.63, 220.0, 174.61, 196.0],
    TripBlogMusicTrack.warm => [293.66, 246.94, 220.0, 261.63],
    TripBlogMusicTrack.sunrise => [329.63, 261.63, 293.66, 392.0],
    TripBlogMusicTrack.celebration => [392.0, 329.63, 349.23, 440.0],
    TripBlogMusicTrack.none => const [],
  };

  static double _noteSeconds(TripBlogMusicTrack track) => switch (track) {
    TripBlogMusicTrack.calm => 1.6,
    TripBlogMusicTrack.warm => 1.25,
    TripBlogMusicTrack.sunrise => 1.0,
    TripBlogMusicTrack.celebration => 0.8,
    TripBlogMusicTrack.none => 0,
  };

  /// One seamless loop (4 chords × 4 arpeggio notes) as WAV bytes.
  /// Empty for [TripBlogMusicTrack.none].
  static Uint8List synthesizeWav(TripBlogMusicTrack track) {
    final roots = _roots(track);
    if (roots.isEmpty) return Uint8List(0);
    final noteSeconds = _noteSeconds(track);
    final notesPerChord = 4;
    final totalNotes = roots.length * notesPerChord;
    final totalSamples = (totalNotes * noteSeconds * sampleRate).round();
    final samples = Float64List(totalSamples);
    // Major arpeggio over each root: 1 – 3 – 5 – 8.
    const ratios = [1.0, 1.2599, 1.4983, 2.0];
    for (var chord = 0; chord < roots.length; chord++) {
      for (var step = 0; step < notesPerChord; step++) {
        final freq = roots[chord] * ratios[step];
        final startSample =
            ((chord * notesPerChord + step) * noteSeconds * sampleRate)
                .round();
        final length = (noteSeconds * 1.8 * sampleRate).round();
        for (var i = 0; i < length; i++) {
          final index = startSample + i;
          if (index >= totalSamples) break;
          final t = i / sampleRate;
          // Soft attack, long decay: piano-like, never harsh.
          final envelope =
              math.min(1, t / 0.03) * math.exp(-2.2 * t / noteSeconds);
          samples[index] +=
              envelope *
              (math.sin(2 * math.pi * freq * t) * 0.55 +
                  math.sin(2 * math.pi * freq * 2 * t) * 0.18);
        }
      }
    }
    // Normalize gently and fade the loop seam.
    var peak = 0.0;
    for (final s in samples) {
      peak = math.max(peak, s.abs());
    }
    final gain = peak <= 0 ? 0.0 : 0.5 / peak;
    final fade = (0.25 * sampleRate).round();
    final data = ByteData(44 + totalSamples * 2);
    void ascii(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        data.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    data.setUint32(4, 36 + totalSamples * 2, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, 1, Endian.little); // mono
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(28, sampleRate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    data.setUint32(40, totalSamples * 2, Endian.little);
    for (var i = 0; i < totalSamples; i++) {
      var value = samples[i] * gain;
      if (i < fade) value *= i / fade;
      if (i > totalSamples - fade) {
        value *= (totalSamples - i) / fade;
      }
      data.setInt16(
        44 + i * 2,
        (value.clamp(-1, 1) * 32767).round(),
        Endian.little,
      );
    }
    return data.buffer.asUint8List();
  }
}
