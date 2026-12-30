import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/screens/explore/recommended_place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/routes/navigation_route_page.dart';
import 'package:bagan_pilgrimage/services/bundled_pilgrimage.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/place_gallery_sheet.dart';

/// Recommended India + Nepal Buddhist pilgrimage route: the stops in
/// visiting order (bundled order; server places/photos win when the
/// dataset carries them). Tapping a stop opens its place detail.
///
/// The four great holy sites run Lumbini (birth) -> Bodh Gaya
/// (enlightenment) -> Sarnath, Varanasi (first sermon) -> Kushinagar
/// (parinirvana), with Kapilavastu, Sravasti, Sankassa, Vaishali,
/// Rajgir and Nalanda between them and Kathmandu at the end.
class PilgrimageRoutePage extends StatelessWidget {
  const PilgrimageRoutePage({super.key, this.places = const []});

  /// Loaded recommended places (server + bundled merged), used to
  /// resolve each stop to its place detail/photo. Stops still render
  /// from the bundled order when this is empty.
  final List<RecommendedPlace> places;

  RecommendedPlace? _placeFor(PilgrimageRouteStop stop) {
    for (final place in places) {
      if (place.id == stop.placeId) return place;
    }
    for (final place in bundledPilgrimagePlaces) {
      if (place.id == stop.placeId) return place;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isMy = Localizations.localeOf(context).languageCode == 'my';
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMy
              ? 'အိန္ဒိယ + နီပေါ ဘုရားဖူးခရီးစဉ်'
              : 'India + Nepal Pilgrimage Route',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Card(
            color: Brand.cream,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: Brand.terracotta.withValues(alpha: 0.3),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                isMy
                    ? 'မဟာဌာနလေးဆူ အစီအစဉ်: လုမ္ဗိနီ (ဖွားမြင်ရာ) → '
                          'ဗောဓိဂယာ (ဗောဓိညာဏ်ရရာ) → '
                          'မိဂဒါဝုန်၊ ဗာရာဏသီ (ဓမ္မစကြာတရားဦး) → '
                          'ကုသိနာရုံ (ပရိနိဗ္ဗာန်ပြုရာ)။ '
                          'အောက်ပါအတိုင်း အစဉ်လိုက် သွားပါ။'
                    : 'Four great holy sites in order: Lumbini (birth) → '
                          'Bodh Gaya (enlightenment) → Sarnath, Varanasi '
                          '(first sermon) → Kushinagar (parinirvana). '
                          'Visit the stops below in this order.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (final stop in bundledPilgrimageRouteStops) ...[
            _StopTile(
              stop: stop,
              place: _placeFor(stop),
              isMy: isMy,
              isLast: stop.order == bundledPilgrimageRouteStops.length,
            ),
          ],
        ],
      ),
    );
  }
}

class _StopTile extends StatelessWidget {
  const _StopTile({
    required this.stop,
    required this.place,
    required this.isMy,
    required this.isLast,
  });

  final PilgrimageRouteStop stop;
  final RecommendedPlace? place;
  final bool isMy;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final photoUrl = place?.photoUrl ?? '';
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Brand.terracotta,
                child: Text(
                  '${stop.order}',
                  style: const TextStyle(
                    color: Brand.cream,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: Brand.terracotta.withValues(alpha: 0.35),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                clipBehavior: Clip.antiAlias,
                color: Brand.cream,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: Brand.terracotta.withValues(alpha: 0.28),
                  ),
                ),
                child: InkWell(
                  onTap: place == null
                      ? null
                      : () async {
                          final action = await showPlaceGallerySheet(
                            context,
                            title: place!.displayName(isMy: isMy),
                            subtitle: stop.note(isMy: isMy),
                            snippet: place!.snippetText(isMy: isMy),
                            photos: place!.galleryPhotos,
                            primaryLabel: place!.hasLocation
                                ? context.l10n.directionsAction
                                : null,
                            secondaryLabel: context.l10n.viewDetails,
                          );
                          if (!context.mounted || action == null) return;
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  action == PlaceGalleryAction.primary
                                  ? NavigationRoutePage(
                                      destination: place!.toPagoda(
                                        isMy: isMy,
                                      ),
                                    )
                                  : RecommendedPlaceDetailPage(
                                      place: place!,
                                    ),
                            ),
                          );
                        },
                  child: Row(
                    children: [
                      if (photoUrl.isNotEmpty)
                        Image.network(
                          photoUrl,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox(
                            width: 72,
                            height: 72,
                            child: Icon(
                              Icons.temple_buddhist_outlined,
                              color: Brand.terracotta,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                stop.name(isMy: isMy),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                stop.note(isMy: isMy),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: Brand.terracotta),
                              ),
                              if (place != null &&
                                  place!.displayName(isMy: isMy) !=
                                      stop.name(isMy: isMy)) ...[
                                const SizedBox(height: 2),
                                Text(
                                  place!.displayName(isMy: isMy),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (place != null)
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(
                            Icons.chevron_right,
                            color: Brand.terracotta,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
