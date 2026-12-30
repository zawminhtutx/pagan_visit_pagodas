import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/theme/brand.dart';

/// One stop that can be found from a transit map's stop search.
///
/// [names] holds every searchable spelling (e.g. Burmese + English);
/// [name] is the one shown on the highlight label. The same physical
/// stop usually appears on many lines, so hits are deduplicated by
/// name + position and their [routeLabels] merged — but same-name
/// stops at different positions (opposite sides of the road, or the
/// same name in another part of town) all stay, so every one of them
/// is highlighted on the map.
class TransitStopHit {
  const TransitStopHit({
    required this.name,
    required this.point,
    this.names = const [],
    this.routeLabels = const [],
  });

  final String name;
  final LatLng point;
  final List<String> names;
  final List<String> routeLabels;

  TransitStopHit withRouteLabels(List<String> labels) => TransitStopHit(
    name: name,
    point: point,
    names: names,
    routeLabels: labels,
  );
}

String normalizeTransitStopQuery(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Stops matching [query] (substring, case-insensitive, any of the
/// hit's names), exact matches first, then prefix, then substring.
/// The same name at the same position from several lines collapses
/// into one hit carrying all those line labels; the same name at
/// different positions is kept once per position.
List<TransitStopHit> transitStopSearchHits(
  Iterable<TransitStopHit> all,
  String query,
) {
  final needle = normalizeTransitStopQuery(query);
  if (needle.isEmpty) return const [];
  final byKey = <String, TransitStopHit>{};
  final rank = <String, int>{};
  for (final hit in all) {
    final names = [hit.name, ...hit.names]
        .map(normalizeTransitStopQuery)
        .where((name) => name.isNotEmpty)
        .toSet();
    int? best;
    for (final name in names) {
      final score = name == needle
          ? 0
          : name.startsWith(needle)
          ? 1
          : name.contains(needle)
          ? 2
          : null;
      if (score != null && (best == null || score < best)) best = score;
    }
    if (best == null) continue;
    // ~1 m buckets: identical stop coordinates from different lines
    // merge, opposite-road stops a few metres apart do not.
    final key =
        '${normalizeTransitStopQuery(hit.name)}|'
        '${hit.point.latitude.toStringAsFixed(5)}|'
        '${hit.point.longitude.toStringAsFixed(5)}';
    final existing = byKey[key];
    if (existing == null) {
      byKey[key] = hit;
      rank[key] = best;
    } else {
      final labels = {...existing.routeLabels, ...hit.routeLabels}.toList()
        ..sort();
      byKey[key] = existing.withRouteLabels(labels);
      if (best < rank[key]!) rank[key] = best;
    }
  }
  final hits = byKey.entries.toList()
    ..sort((a, b) {
      final byRank = rank[a.key]!.compareTo(rank[b.key]!);
      return byRank != 0
          ? byRank
          : a.value.name.compareTo(b.value.name);
    });
  return [for (final entry in hits) entry.value];
}

/// Search box pinned over the top of a transit map. Typing searches
/// stop names; the clear button empties it and drops the highlights.
class TransitStopSearchBar extends StatelessWidget {
  const TransitStopSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(28),
      color: Brand.cream,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Icon(Icons.search, color: Brand.terracotta),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Clear',
                    onPressed: onClear,
                    icon: const Icon(Icons.close),
                  ),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}

/// Gold-ringed pin + name label marking one search hit on the map.
/// Every same-name stop gets its own marker, so all of them stand
/// out at once instead of only the first match.
class TransitStopHighlightMarker extends StatelessWidget {
  const TransitStopHighlightMarker({super.key, required this.hit});

  final TransitStopHit hit;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Brand.terracotta,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Brand.gold, width: 1.6),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x44000000),
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              hit.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                height: 1.15,
                fontWeight: FontWeight.w800,
                color: Brand.cream,
              ),
            ),
          ),
          const Icon(
            Icons.location_pin,
            size: 34,
            color: Brand.terracotta,
            shadows: [
              Shadow(color: Brand.gold, blurRadius: 6),
              Shadow(color: Color(0x66000000), blurRadius: 3),
            ],
          ),
        ],
      ),
    );
  }
}
