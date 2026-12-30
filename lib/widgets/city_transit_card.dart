import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/routes/transit_routes_page.dart';
import 'package:bagan_pilgrimage/screens/routes/ybs_routes_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Transit entry card for one city — Yangon YBS, Bangkok BTS/MRT/…,
/// Prague Metro/Tram/…, or any admin-added city discovered from the
/// backend city index (e.g. Mandalay, with a generic title/badge) —
/// or nothing when the city has no transit lines.
///
/// Used for both the GPS (current-location) city and the manually
/// selected browsing city, on the Trips and Explore screens, so
/// selecting a transit city always surfaces its lines even when the
/// user is physically somewhere else. The current location stays
/// authoritative for trip filing; this card only makes the selected
/// city's lines reachable for browsing.
///
/// [transitIndex] is the discovered city index (cached, then
/// refreshed by the screen). With an empty index — guest, offline
/// with no cache, or a failed fetch — the seeded Yangon/Bangkok/
/// Prague cards still show exactly as before.
class CityTransitCard extends StatelessWidget {
  const CityTransitCard({
    super.key,
    required this.city,
    this.center,
    this.isCurrentLocation = false,
    this.transitIndex = const [],
  });

  final TripCity city;

  /// Map centre for the transit page. Defaults to the city pin;
  /// the Trips screen passes the GPS fix for the local city so the
  /// map centres on the user.
  final LatLng? center;

  /// True when [city] is where the user actually is (GPS), so the
  /// card can say so next to a browsing-city card.
  final bool isCurrentLocation;

  /// Discovered transit cities from `GET /transit/cities`.
  final List<TransitCityIndexEntry> transitIndex;

  @override
  Widget build(BuildContext context) {
    final entryId = transitEntryCityIdFor(
      city.id,
      engName: city.engName,
      index: transitIndex,
    );
    if (entryId == null) return const SizedBox.shrink();
    final indexEntry = transitIndexEntryFor(
      city.id,
      engName: city.engName,
      index: transitIndex,
    );
    final isYangon = entryId == 'yangon';
    final isBangkok = entryId == 'bangkok';
    final isPrague = entryId == 'prague';
    // Names: the catalog city first, then the index row (a city
    // synthesized from the index may only carry one of the two).
    final mmName = city.mmName.isNotEmpty
        ? city.mmName
        : (indexEntry?.mmName ?? '');
    final engName = city.engName.isNotEmpty
        ? city.engName
        : (indexEntry?.engName ?? '');
    final displayName = mmName.isNotEmpty ? mmName : engName;
    final title = isYangon
        ? 'YBS ယာဉ်လိုင်းများ'
        : '$displayName သယ်ယူပို့ဆောင်ရေး လိုင်းများ';
    final routeCount = indexEntry?.routeCount;
    final stopCount = indexEntry?.stopCount;
    final subtitle = isYangon
        ? 'ရန်ကုန် bus လမ်းကြောင်းနှင့် မှတ်တိုင်များ'
        : isPrague
        ? 'Metro A/B/C · Tram · ရထား လိုင်းများနှင့် ဘူတာများ'
        : isBangkok
        ? 'BTS · MRT · Airport Rail Link · လှေ · '
              'ရထား လိုင်းများနှင့် ဘူတာများ'
        : routeCount != null && stopCount != null
        ? 'ယာဉ်လိုင်း $routeCount လိုင်း · မှတ်တိုင် $stopCount ခု'
        : routeCount != null
        ? 'ယာဉ်လိုင်း $routeCount လိုင်းနှင့် မှတ်တိုင်များ'
        : 'ယာဉ်လိုင်းများနှင့် မှတ်တိုင်များ';
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => isYangon
                ? const YbsRoutesPage()
                : TransitRoutesPage(
                    cityId: entryId,
                    cityNameMy: mmName.isNotEmpty ? mmName : engName,
                    cityNameEn: engName.isNotEmpty ? engName : mmName,
                    center: center ?? city.point,
                  ),
          ),
        ),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Brand.cream, Color(0xFFF3E2C7)],
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              TransitBadge(
                // Discovered cities get the generic transit icon —
                // never Bangkok's BTS / Prague's Metro branding.
                mode: isYangon
                    ? 'bus'
                    : isPrague
                    ? 'tram'
                    : isBangkok
                    ? 'metro'
                    : '',
                shortName: isYangon
                    ? 'YBS'
                    : isPrague
                    ? 'A'
                    : isBangkok
                    ? 'BTS'
                    : _genericBadgeLabel(engName, entryId),
                colorValue: isPrague
                    ? 0xFF00A550
                    : isBangkok
                    ? 0xFF8DC63F
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(
                            color: Brand.terracotta,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isCurrentLocation
                          ? 'လက်ရှိနေရာ · $subtitle'
                          : subtitle,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Brand.terracotta),
            ],
          ),
        ),
      ),
    );
  }

  /// Badge pill for a discovered city: the first letters of its
  /// English name (`Mandalay` -> `MAN`), falling back to the city id.
  static String _genericBadgeLabel(String engName, String entryId) {
    final letters = engName.replaceAll(RegExp(r'[^A-Za-z]'), '');
    final source = letters.isNotEmpty ? letters : entryId;
    final label = source.length <= 3 ? source : source.substring(0, 3);
    return label.toUpperCase();
  }
}


/// Icon-only transit entry, sized to sit beside a select box
/// (56x56, same 14px radius / cream fill / terracotta border as
/// the Explore kind dropdown). Tooltip carries the city name;
/// tapping opens the same transit page as [CityTransitCard].
class CityTransitIconButton extends StatelessWidget {
  const CityTransitIconButton({
    super.key,
    required this.city,
    this.transitIndex = const [],
  });

  final TripCity city;
  final List<TransitCityIndexEntry> transitIndex;

  @override
  Widget build(BuildContext context) {
    final entryId = transitEntryCityIdFor(
      city.id,
      engName: city.engName,
      index: transitIndex,
    );
    if (entryId == null) return const SizedBox.shrink();
    final indexEntry = transitIndexEntryFor(
      city.id,
      engName: city.engName,
      index: transitIndex,
    );
    final mmName = city.mmName.isNotEmpty
        ? city.mmName
        : (indexEntry?.mmName ?? '');
    final engName = city.engName.isNotEmpty
        ? city.engName
        : (indexEntry?.engName ?? '');
    final displayName = mmName.isNotEmpty ? mmName : engName;
    final icon = entryId == 'prague'
        ? Icons.tram_outlined
        : entryId == 'bangkok'
        ? Icons.subway_outlined
        : Icons.directions_bus_outlined;
    return Tooltip(
      message: entryId == 'yangon'
          ? 'YBS ယာဉ်လိုင်းများ'
          : '$displayName ယာဉ်လိုင်းများ',
      child: Material(
        color: Brand.cream,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => entryId == 'yangon'
                  ? const YbsRoutesPage()
                  : TransitRoutesPage(
                      cityId: entryId,
                      cityNameMy: mmName.isNotEmpty ? mmName : engName,
                      cityNameEn: engName.isNotEmpty ? engName : mmName,
                      center: city.point,
                    ),
            ),
          ),
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Brand.terracotta.withValues(alpha: 0.45),
              ),
            ),
            child: Icon(icon, size: 26, color: Brand.terracotta),
          ),
        ),
      ),
    );
  }
}
