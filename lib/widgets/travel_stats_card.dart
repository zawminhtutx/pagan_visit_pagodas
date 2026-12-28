import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Polished lifetime-totals card (total km, cities, countries,
/// trips) in the same terracotta/gold/cream heritage language as
/// the start-trip card. Server totals (`GET /me/stats`) win when
/// they arrive; until then — and whenever the server is absent,
/// offline, or the user is a guest — locally computed totals from
/// on-device trip logs are shown, with a note saying so. Command
/// labels (Retry) stay English; descriptive text is localized.
class TravelStatsCard extends StatefulWidget {
  const TravelStatsCard({super.key});

  @override
  State<TravelStatsCard> createState() => _TravelStatsCardState();
}

class _TravelStatsCardState extends State<TravelStatsCard> {
  TravelStats? _stats;
  bool _loading = true;
  bool _serverUnavailable = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<TravelStats> _localStats() async {
    final app = await JourneyStore.loadApp();
    return TravelStats.fromLocal(
      logsByCity: {
        for (final entry in app.cities.entries)
          entry.key: entry.value.tripLogs,
      },
      countryOf: (cityId) =>
          cityById(cityId)?.countryId ?? TravelCountry.defaultCountryId,
      visitedCityIds: {
        for (final entry in app.cities.entries)
          if (entry.value.visitedPlaceIds.isNotEmpty) entry.key,
      },
    );
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final local = await _localStats();
    if (!mounted) return;
    // Show real local numbers immediately; never a blank card while
    // the network decides.
    setState(() {
      _stats = local;
      _loading = false;
      _serverUnavailable = false;
    });
    if (!ApiClient.instance.isLoggedIn) {
      if (mounted) setState(() => _serverUnavailable = true);
      return;
    }
    try {
      final server = await ApiClient.instance.myStats();
      if (!mounted) return;
      if (server == null) {
        setState(() => _serverUnavailable = true);
      } else {
        setState(() => _stats = server.mergedWithLocal(local));
      }
    } catch (_) {
      if (mounted) setState(() => _serverUnavailable = true);
    }
  }

  String _kmLabel(double km) {
    if (km <= 0) return '0 km';
    if (km < 10) return '${km.toStringAsFixed(1)} km';
    return '${km.round()} km';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stats = _stats;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFB8542F), Brand.terracotta, Color(0xFF7A2E18)],
        ),
        boxShadow: [
          BoxShadow(
            color: Brand.terracotta.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -24,
              top: -24,
              child: Icon(
                Icons.temple_buddhist,
                size: 140,
                color: Brand.gold.withValues(alpha: 0.16),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Brand.gold,
                        ),
                        child: const Icon(
                          Icons.explore_rounded,
                          color: Brand.terracotta,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.statsTitle,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Brand.cream,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      if (_loading)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Brand.cream,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (stats == null)
                    const _StatsSkeleton()
                  else ...[
                    Row(
                      children: [
                        _StatTile(
                          icon: Icons.route_rounded,
                          value: _kmLabel(stats.totalKm),
                          label: l10n.statsTotalKm,
                        ),
                        _StatTile(
                          icon: Icons.location_city_rounded,
                          value: '${stats.citiesVisited}',
                          label: l10n.statsCitiesVisited,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _StatTile(
                          icon: Icons.public_rounded,
                          value: '${stats.countriesVisited}',
                          label: l10n.statsCountriesVisited,
                        ),
                        _StatTile(
                          icon: Icons.flag_rounded,
                          value: '${stats.tripCount}',
                          label: l10n.statsTrips,
                        ),
                      ],
                    ),
                    if (stats.byTransport.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        l10n.statsByTransportTitle,
                        style: TextStyle(
                          color: Brand.cream.withValues(alpha: 0.92),
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final row in stats.byTransport)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Brand.cream.withValues(alpha: 0.14),
                                  border: Border.all(
                                    color: Brand.gold.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Icon(
                                  row.mode.icon,
                                  color: Brand.gold,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  row.mode.label,
                                  style: const TextStyle(
                                    color: Brand.cream,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${_kmLabel(row.totalKm)}  •  '
                                '${l10n.statsPlacesCount(row.placesReached)}  •  '
                                '${l10n.statsTripsCount(row.tripCount)}',
                                style: TextStyle(
                                  color: Brand.cream.withValues(alpha: 0.9),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    if (stats.isEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        l10n.statsEmptyHint,
                        style: TextStyle(
                          color: Brand.cream.withValues(alpha: 0.88),
                          height: 1.45,
                        ),
                      ),
                    ],
                    if (_serverUnavailable) ...[
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 18,
                            color: Brand.cream.withValues(alpha: 0.85),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.statsOfflineNote,
                              style: TextStyle(
                                color: Brand.cream.withValues(alpha: 0.88),
                                height: 1.4,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _loading ? null : _load,
                            style: TextButton.styleFrom(
                              foregroundColor: Brand.gold,
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Brand.cream.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Brand.gold.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Brand.gold, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Brand.cream,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Brand.cream.withValues(alpha: 0.85),
                fontSize: 12.5,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsSkeleton extends StatelessWidget {
  const _StatsSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width) => Container(
      width: width,
      height: 18,
      decoration: BoxDecoration(
        color: Brand.cream.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(9),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bar(180),
        const SizedBox(height: 12),
        bar(240),
        const SizedBox(height: 12),
        bar(140),
      ],
    );
  }
}
