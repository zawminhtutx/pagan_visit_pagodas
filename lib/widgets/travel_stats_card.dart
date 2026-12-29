import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/video/year_recap_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Light lifetime-totals card (total km, cities, countries,
/// trips) in a soft cream/terracotta/gold heritage language —
/// deliberately quiet on the profile, not a big signboard. Server totals (`GET /me/stats`) win when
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
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFBF5), Color(0xFFF7EDE1)],
        ),
        border: Border.all(
          color: Brand.terracotta.withValues(alpha: 0.16),
        ),
        boxShadow: [
          BoxShadow(
            color: Brand.terracotta.withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Brand.gold.withValues(alpha: 0.28),
                  ),
                  child: const Icon(
                    Icons.explore_rounded,
                    color: Brand.terracotta,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.statsTitle,
                    style: const TextStyle(
                      color: Color(0xFF5C2E1E),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_loading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Brand.terracotta,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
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
              const SizedBox(height: 8),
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
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const YearRecapPage(),
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.terracotta,
                    foregroundColor: Brand.cream,
                  ),
                  icon: const Icon(Icons.movie_creation_outlined),
                  label: const Text('Recap Trip video'),
                ),
              ),
              if (stats.byTransport.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  l10n.statsByTransportTitle,
                  style: const TextStyle(
                    color: Color(0xFF5C2E1E),
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 6),
                for (final row in stats.byTransport)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Brand.gold.withValues(alpha: 0.24),
                          ),
                          child: Icon(
                            row.mode.icon,
                            color: Brand.terracotta,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            row.mode.label,
                            style: const TextStyle(
                              color: Color(0xFF5C2E1E),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '${_kmLabel(row.totalKm)}  •  '
                          '${l10n.statsPlacesCount(row.placesReached)}  •  '
                          '${l10n.statsTripsCount(row.tripCount)}',
                          style: TextStyle(
                            color: const Color(0xFF5C2E1E)
                                .withValues(alpha: 0.72),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (stats.isEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.statsEmptyHint,
                  style: TextStyle(
                    color: const Color(0xFF5C2E1E)
                        .withValues(alpha: 0.72),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
              if (_serverUnavailable) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 16,
                      color: Brand.terracotta.withValues(alpha: 0.75),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.statsOfflineNote,
                        style: TextStyle(
                          color: const Color(0xFF5C2E1E)
                              .withValues(alpha: 0.72),
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _loading ? null : _load,
                      style: TextButton.styleFrom(
                        foregroundColor: Brand.terracotta,
                        visualDensity: VisualDensity.compact,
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
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Brand.terracotta.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: Brand.terracotta, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF5C2E1E),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFF5C2E1E).withValues(alpha: 0.66),
                      fontSize: 11.5,
                      height: 1.25,
                    ),
                  ),
                ],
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
      height: 14,
      decoration: BoxDecoration(
        color: Brand.terracotta.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bar(160),
        const SizedBox(height: 10),
        bar(220),
        const SizedBox(height: 10),
        bar(140),
      ],
    );
  }
}
