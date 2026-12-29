import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/routes/transit_routes_page.dart';
import 'package:bagan_pilgrimage/screens/routes/ybs_routes_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Transit entry card for one city — Yangon YBS, Bangkok BTS/MRT/…,
/// Prague Metro/Tram/… — or nothing when the city has no seeded
/// transit lines.
///
/// Used for both the GPS (current-location) city and the manually
/// selected browsing city, on the Trips and Explore screens, so
/// selecting Yangon / Bangkok / Prague always surfaces its lines
/// even when the user is physically somewhere else. The current
/// location stays authoritative for trip filing; this card only
/// makes the selected city's lines reachable for browsing.
class CityTransitCard extends StatelessWidget {
  const CityTransitCard({
    super.key,
    required this.city,
    this.center,
    this.isCurrentLocation = false,
  });

  final TripCity city;

  /// Map centre for the transit page. Defaults to the city pin;
  /// the Trips screen passes the GPS fix for the local city so the
  /// map centres on the user.
  final LatLng? center;

  /// True when [city] is where the user actually is (GPS), so the
  /// card can say so next to a browsing-city card.
  final bool isCurrentLocation;

  @override
  Widget build(BuildContext context) {
    final entryId = transitEntryCityIdFor(city.id, engName: city.engName);
    if (entryId == null) return const SizedBox.shrink();
    final isYangon = entryId == 'yangon';
    final isPrague = entryId == 'prague';
    final title = isYangon
        ? 'YBS ယာဉ်လိုင်းများ'
        : '${city.mmName} သယ်ယူပို့ဆောင်ရေး လိုင်းများ';
    final subtitle = isYangon
        ? 'ရန်ကုန် bus လမ်းကြောင်းနှင့် မှတ်တိုင်များ'
        : isPrague
        ? 'Metro A/B/C · Tram · ရထား လိုင်းများနှင့် ဘူတာများ'
        : 'BTS · MRT · Airport Rail Link · လှေ · '
              'ရထား လိုင်းများနှင့် ဘူတာများ';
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
                    cityNameMy: city.mmName,
                    cityNameEn: city.engName,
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
                mode: isYangon
                    ? 'bus'
                    : isPrague
                    ? 'tram'
                    : 'metro',
                shortName: isYangon
                    ? 'YBS'
                    : isPrague
                    ? 'A'
                    : 'BTS',
                colorValue: isYangon
                    ? null
                    : isPrague
                    ? 0xFF00A550
                    : 0xFF8DC63F,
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
}
