import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/routes/navigation_route_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/widgets/place_gallery_sheet.dart';

/// "Recommended" badge shown on recommended cards and the detail header.
/// Command/badge labels stay English in both locales.
class RecommendedBadge extends StatelessWidget {
  const RecommendedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Brand.gold,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star, size: 13, color: Brand.terracotta),
          SizedBox(width: 4),
          Text(
            'Recommended',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Brand.terracotta,
            ),
          ),
        ],
      ),
    );
  }
}

/// Detail for one recommended place: names, city/region/country, map
/// pin, why-visit / beauty / about sections in the current locale
/// (English text when the row carries it, Burmese otherwise), and the
/// same location + directions action as the existing place detail.
///
/// The place passed in (from the list or the offline cache) renders
/// immediately; when logged in, `GET /recommended-places/:id` refreshes
/// it in the background and any failure keeps the passed-in copy.
class RecommendedPlaceDetailPage extends StatefulWidget {
  const RecommendedPlaceDetailPage({
    super.key,
    required this.place,
    this.city,
  });

  final RecommendedPlace place;
  final RecommendedCity? city;

  @override
  State<RecommendedPlaceDetailPage> createState() =>
      _RecommendedPlaceDetailPageState();
}

class _RecommendedPlaceDetailPageState
    extends State<RecommendedPlaceDetailPage> {
  late RecommendedPlace _place = widget.place;
  final _mapController = MapController();
  bool _satellite = false;
  double _rotation = 0;
  bool _locating = false;

  Future<void> _goToMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final current = await const LocationService().current();
      if (!mounted) return;
      _mapController.move(current, 15);
    } catch (_) {
      // GPS denied/off: stay on the place pin.
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (!ApiClient.instance.isLoggedIn) return;
    try {
      final fresh = await ApiClient.instance.recommendedPlace(_place.id);
      if (mounted && fresh.id == _place.id) {
        // Keep the bundled/cached photo if this backend has no
        // photoUrls yet.
        setState(() => _place = fresh.withPhotoFallback(_place));
      }
    } catch (_) {
      // Offline or old backend: the list/cache copy stays on screen.
    }
  }

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';

  @override
  Widget build(BuildContext context) {
    final place = _place;
    final city = widget.city;
    final cityLine = [
      if (city != null) city.displayName(isMy: _isMy),
      if (city != null) city.regionName(isMy: _isMy),
      // Country context for Thailand/Czechia places.
      if (!place.isMyanmar) place.countryName(isMy: _isMy),
    ].where((text) => text.isNotEmpty).join('  •  ');
    return Scaffold(
      appBar: AppBar(title: Text(place.displayName(isMy: _isMy))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Brand.terracotta, Color(0xFFC25E33)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const RecommendedBadge(),
                const SizedBox(height: 14),
                Text(
                  place.displayName(isMy: _isMy),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (place.secondaryName(isMy: _isMy).isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    place.secondaryName(isMy: _isMy),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Brand.cream,
                    ),
                  ),
                ],
                if (cityLine.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_city_outlined,
                        size: 18,
                        color: Brand.gold,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          cityLine,
                          style: const TextStyle(color: Brand.cream),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (place.galleryPhotos.isNotEmpty) ...[
            const SizedBox(height: 16),
            PlacePhotoGallery(
              photos: place.galleryPhotos,
              title: place.displayName(isMy: _isMy),
              height: 220,
            ),
          ],
          const SizedBox(height: 16),
          // သွားချင်သည် / ရောက်ပြီး — same toggles (and server
          // place-state sync) as catalog place detail.
          PlaceActions(place: place.toPagoda(isMy: _isMy)),
          const SizedBox(height: 16),
          if (place.hasLocation) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 220,
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: place.point!,
                        initialZoom: 13,
                        maxZoom: MapBasemap.maxZoomFor(_satellite),
                        onMapEvent: (event) {
                          final next = event.camera.rotation;
                          if ((next - _rotation).abs() > 0.2) {
                            setState(() => _rotation = next);
                          }
                        },
                      ),
                      children: [
                        MapBasemap.layer(satellite: _satellite),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: place.point!,
                              width: 44,
                              height: 44,
                              child: const Icon(
                                Icons.location_on,
                                size: 40,
                                color: Brand.terracotta,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: MapControlsColumn(
                        satellite: _satellite,
                        heroPrefix: 'recommended-detail',
                        rotation: _rotation,
                        locating: _locating,
                        onSatelliteToggle: () {
                          final next = !_satellite;
                          setState(() => _satellite = next);
                          MapBasemap.clampZoom(
                            _mapController,
                            satellite: next,
                          );
                        },
                        onCompass: () {
                          _mapController.rotate(0);
                          setState(() => _rotation = 0);
                        },
                        onMyLocation: _goToMyLocation,
                      ),
                    ),
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: MapAttribution(satellite: _satellite),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            child: ListTile(
              leading: Icon(
                place.hasLocation
                    ? Icons.location_on_outlined
                    : Icons.location_off_outlined,
                color: Brand.terracotta,
              ),
              title: Text(context.l10n.location),
              subtitle: Text(
                place.hasLocation
                    ? '${place.latitude!.toStringAsFixed(5)}, '
                          '${place.longitude!.toStringAsFixed(5)}'
                    : context.l10n.noLocationYet,
              ),
              trailing: place.hasLocation
                  ? const Icon(Icons.directions, color: Brand.terracotta)
                  : null,
              onTap: place.hasLocation
                  ? () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => NavigationRoutePage(
                          destination: place.toPagoda(isMy: _isMy),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
          if (place.hasLocation) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      NavigationRoutePage(
                        destination: place.toPagoda(isMy: _isMy),
                      ),
                ),
              ),
              icon: const Icon(Icons.directions_outlined),
              label: Text(context.l10n.directionsAction),
            ),
          ],
          if (place.whyVisitText(isMy: _isMy).isNotEmpty)
            _Section(
              icon: Icons.favorite_outline,
              title: context.l10n.whyVisit,
              body: place.whyVisitText(isMy: _isMy),
            ),
          if (place.beautyText(isMy: _isMy).isNotEmpty)
            _Section(
              icon: Icons.auto_awesome_outlined,
              title: context.l10n.beautyDescription,
              body: place.beautyText(isMy: _isMy),
            ),
          if (place.descriptionText(isMy: _isMy).isNotEmpty)
            _Section(
              icon: Icons.menu_book_outlined,
              title: context.l10n.aboutThisPlace,
              body: place.descriptionText(isMy: _isMy),
            ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Brand.terracotta.withValues(alpha: 0.14),
                child: Icon(icon, size: 18, color: Brand.terracotta),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Brand.terracotta,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(height: 1.55),
          ),
        ],
      ),
    );
  }
}
