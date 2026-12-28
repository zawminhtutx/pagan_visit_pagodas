import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/trip_summary.dart';

/// Auto-generated travel-blog caption for a finished trip.
///
/// Pure and offline: everything comes from the local [TripLog] (and
/// the visited places derived from its track), so guest and offline
/// trips get a caption too. The finish share prompt shows it in an
/// editable field; the confirmed text is saved on the trip and
/// synced as the post / replay-Clip caption.
///
/// A few template variants are picked deterministically from the
/// trip id + start day, so captions do not all read identically but
/// regenerating for the same trip is stable.
abstract final class TripBlogCaption {
  static String generate(
    TripLog log, {
    List<TripVisitedPlace> visited = const [],
    String languageCode = 'my',
    DateTime? now,
  }) {
    final en = languageCode == 'en';
    final start = _clean(log.startPlaceName);
    var end = _clean(log.endPlaceName);
    final placeNames = <String>[];
    for (final place in visited) {
      final name = _clean(place.nameFor(languageCode));
      if (name.isNotEmpty && !placeNames.contains(name)) {
        placeNames.add(name);
      }
    }
    // Before finish sync the end place may not be reverse-geocoded
    // yet; the last visited place is where the trip effectively ended.
    if (end.isEmpty && placeNames.isNotEmpty) end = placeNames.last;
    // Start/end names are journey endpoints, not "places visited"
    // highlights, when catalog places were found.
    final highlights = [
      for (final name in placeNames)
        if (name != start && name != end) name,
    ];
    final shownPlaces = highlights.isNotEmpty ? highlights : placeNames;
    final km = log.distanceKm;
    final duration = TripSummary.durationOf(log);
    final photos = log.media.where((m) => !m.isVideo).length;
    final videos = log.media.where((m) => m.isVideo).length;
    final variant = _variant(log);

    return en
        ? _english(
            variant: variant,
            start: start,
            end: end,
            km: km,
            duration: duration,
            mode: log.mode,
            places: shownPlaces,
            photos: photos,
            videos: videos,
            routeName: _clean(log.routeName),
          )
        : _burmese(
            variant: variant,
            start: start,
            end: end,
            km: km,
            duration: duration,
            mode: log.mode,
            places: shownPlaces,
            photos: photos,
            videos: videos,
            routeName: _clean(log.routeName),
          );
  }

  static int _variant(TripLog log) {
    var hash = log.startedAt.year * 372 + log.startedAt.month * 31 + log.startedAt.day;
    for (final unit in log.id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash % 4;
  }

  static String _clean(String value) => value.trim();

  static String _km(double km) {
    if (km <= 0) return '';
    if (km < 10) return '${km.toStringAsFixed(1)} km';
    return '${km.round()} km';
  }

  static String _durationMy(Duration d) {
    if (d.inMinutes < 1) return '';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    if (h == 0) return '$m မိနစ်';
    if (m == 0) return '$h နာရီ';
    return '$h နာရီ $m မိနစ်';
  }

  static String _durationEn(Duration d) {
    if (d.inMinutes < 1) return '';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    if (h == 0) return '$m min';
    if (m == 0) return h == 1 ? '1 hour' : '$h hours';
    return '${h}h ${m}m';
  }

  static String _modeEn(TransportMode mode) => switch (mode) {
    TransportMode.car => 'by car',
    TransportMode.motorcycle => 'by motorbike',
    TransportMode.eBike => 'by e-bike',
    TransportMode.bicycle => 'by bicycle',
    TransportMode.walk => 'on foot',
    TransportMode.bus => 'by bus',
    TransportMode.train => 'by train',
    TransportMode.boat => 'by boat',
    TransportMode.plane => 'by plane',
  };

  static String _joinMy(List<String> parts) =>
      parts.where((p) => p.isNotEmpty).join('၊ ');

  static String _joinEn(List<String> parts) =>
      parts.where((p) => p.isNotEmpty).join(', ');

  static String _placesMy(List<String> places) {
    if (places.isEmpty) return '';
    if (places.length == 1) return '${places.first} ကို ရောက်ခဲ့တယ်';
    if (places.length == 2) {
      return '${places[0]} နဲ့ ${places[1]} ကို ရောက်ခဲ့တယ်';
    }
    final head = places.take(3).join('၊ ');
    final rest = places.length - 3;
    return rest > 0
        ? '$head အပါအဝင် နေရာ ${places.length} ခု ရောက်ခဲ့တယ်'
        : '$head ကို ရောက်ခဲ့တယ်';
  }

  static String _placesEn(List<String> places) {
    if (places.isEmpty) return '';
    if (places.length == 1) return 'stopped at ${places.first}';
    if (places.length == 2) return 'stopped at ${places[0]} and ${places[1]}';
    final head = places.take(3).join(', ');
    final rest = places.length - 3;
    return rest > 0
        ? 'visited ${places.length} places including $head'
        : 'visited $head';
  }

  static String _mediaMy(int photos, int videos) {
    final parts = <String>[
      if (photos > 0) 'ဓာတ်ပုံ $photos ပုံ',
      if (videos > 0) 'ဗီဒီယို $videos ခု',
    ];
    return parts.isEmpty ? '' : '${parts.join('၊ ')} မှတ်တမ်းတင်ထားတယ်';
  }

  static String _mediaEn(int photos, int videos) {
    final parts = <String>[
      if (photos > 0) photos == 1 ? '1 photo' : '$photos photos',
      if (videos > 0) videos == 1 ? '1 video' : '$videos videos',
    ];
    return parts.isEmpty ? '' : 'captured ${parts.join(' and ')} along the way';
  }

  static String _burmese({
    required int variant,
    required String start,
    required String end,
    required double km,
    required Duration duration,
    required TransportMode mode,
    required List<String> places,
    required int photos,
    required int videos,
    required String routeName,
  }) {
    final route = start.isNotEmpty && end.isNotEmpty && start != end
        ? '$start ကနေ $end'
        : end.isNotEmpty
        ? '$end ခရီး'
        : start.isNotEmpty
        ? '$start က စတဲ့ ခရီး'
        : routeName;
    final facts = _joinMy([
      _km(km),
      if (_durationMy(duration).isNotEmpty) '${_durationMy(duration)} ကြာတယ်',
      '${mode.label}နဲ့ သွားခဲ့တယ်',
    ]);
    final placeText = _placesMy(places);
    final mediaText = _mediaMy(photos, videos);
    final sentences = switch (variant) {
      0 => [
        if (route.isNotEmpty) '$route ခရီးစဉ် ပြီးဆုံးပါပြီ။',
        if (facts.isNotEmpty) '$facts။',
        if (placeText.isNotEmpty) '$placeText။',
        if (mediaText.isNotEmpty) '$mediaText။',
      ],
      1 => [
        if (route.isNotEmpty) 'ဒီနေ့ $route သွားခဲ့တယ်။',
        if (placeText.isNotEmpty) '$placeText။',
        if (facts.isNotEmpty) 'စုစုပေါင်း $facts။',
        if (mediaText.isNotEmpty) '$mediaText။',
      ],
      2 => [
        if (route.isNotEmpty) '$route — မှတ်တမ်းတင်ထားတဲ့ ခရီးတစ်ခု။',
        if (facts.isNotEmpty) '$facts။',
        if (placeText.isNotEmpty) 'လမ်းမှာ $placeText။',
        if (mediaText.isNotEmpty) '$mediaText။',
      ],
      _ => [
        if (placeText.isNotEmpty) '$placeText။',
        if (route.isNotEmpty) '$route ခရီးပါ။',
        if (facts.isNotEmpty) '$facts။',
        if (mediaText.isNotEmpty) '$mediaText။',
      ],
    };
    final text = sentences.join(' ').trim();
    return text.isEmpty ? 'ခရီးစဉ် ပြီးဆုံးပါပြီ။' : text;
  }

  static String _english({
    required int variant,
    required String start,
    required String end,
    required double km,
    required Duration duration,
    required TransportMode mode,
    required List<String> places,
    required int photos,
    required int videos,
    required String routeName,
  }) {
    final route = start.isNotEmpty && end.isNotEmpty && start != end
        ? 'from $start to $end'
        : end.isNotEmpty
        ? 'to $end'
        : start.isNotEmpty
        ? 'starting from $start'
        : routeName;
    final facts = _joinEn([
      _km(km),
      _durationEn(duration),
      _modeEn(mode),
    ]);
    final placeText = _placesEn(places);
    final mediaText = _mediaEn(photos, videos);
    String cap(String s) =>
        s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
    final sentences = switch (variant) {
      0 => [
        if (route.isNotEmpty) 'Trip ${route.startsWith('from') ? route : route} — done.',
        if (facts.isNotEmpty) '${cap(facts)}.',
        if (placeText.isNotEmpty) '${cap(placeText)}.',
        if (mediaText.isNotEmpty) '${cap(mediaText)}.',
      ],
      1 => [
        if (route.isNotEmpty) 'Went $route today.',
        if (placeText.isNotEmpty) '${cap(placeText)}.',
        if (facts.isNotEmpty) 'In total: $facts.',
        if (mediaText.isNotEmpty) '${cap(mediaText)}.',
      ],
      2 => [
        if (route.isNotEmpty) '${cap(route)} — a trip worth remembering.',
        if (facts.isNotEmpty) '${cap(facts)}.',
        if (placeText.isNotEmpty) 'On the way, $placeText.',
        if (mediaText.isNotEmpty) '${cap(mediaText)}.',
      ],
      _ => [
        if (placeText.isNotEmpty) '${cap(placeText)}.',
        if (route.isNotEmpty) 'A trip $route.',
        if (facts.isNotEmpty) '${cap(facts)}.',
        if (mediaText.isNotEmpty) '${cap(mediaText)}.',
      ],
    };
    final text = sentences.join(' ').trim();
    return text.isEmpty ? 'Trip finished.' : text;
  }
}
