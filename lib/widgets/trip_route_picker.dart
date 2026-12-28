import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Result of [showTripRoutePicker]: exactly one of [log] / [route]
/// is set, or [remove] is true to detach the current trip.
class TripRoutePick {
  const TripRoutePick.log(this.log) : route = null, remove = false;
  const TripRoutePick.route(this.route) : log = null, remove = false;
  const TripRoutePick.remove() : log = null, route = null, remove = true;

  final TripLog? log;
  final TravelRoute? route;
  final bool remove;
}

/// Recommended trip/route picker for create-post: every catalog
/// (recommended) route across all cities, the user's own routes and
/// their finished trips, with a search box filtering by name,
/// description and city — there can be many routes. Descriptive
/// text is localized my/en; command labels stay English.
Future<TripRoutePick?> showTripRoutePicker(
  BuildContext context, {
  required List<TravelRoute> seedRoutes,
  required List<TripLog> logs,
  required AppUserData app,
  String? selectedLogId,
  String? selectedRouteId,
  bool hasSelection = false,
}) {
  return showModalBottomSheet<TripRoutePick>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _TripRoutePicker(
      seedRoutes: seedRoutes,
      logs: logs,
      app: app,
      selectedLogId: selectedLogId,
      selectedRouteId: selectedRouteId,
      hasSelection: hasSelection,
    ),
  );
}

class _TripRoutePicker extends StatefulWidget {
  const _TripRoutePicker({
    required this.seedRoutes,
    required this.logs,
    required this.app,
    this.selectedLogId,
    this.selectedRouteId,
    this.hasSelection = false,
  });

  final List<TravelRoute> seedRoutes;
  final List<TripLog> logs;
  final AppUserData app;
  final String? selectedLogId;
  final String? selectedRouteId;
  final bool hasSelection;

  @override
  State<_TripRoutePicker> createState() => _TripRoutePickerState();
}

class _TripRoutePickerState extends State<_TripRoutePicker> {
  final _query = TextEditingController();
  List<TravelRoute> _routes = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRoutes();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// All recommended routes: full catalog (every city, cache/bundled
  /// so it works offline) merged with whatever the caller already
  /// had and the user's own routes from every city store.
  Future<void> _loadRoutes() async {
    var catalog = const <TravelRoute>[];
    try {
      catalog = (await BaganRepository.loadLocal()).routes;
    } catch (_) {}
    final byId = <String, TravelRoute>{};
    for (final route in [
      ...catalog,
      ...widget.seedRoutes,
      for (final journey in widget.app.cities.values)
        for (final raw in journey.customRoutes)
          TravelRoute.fromLocalJson(raw),
    ]) {
      if (route.id.isNotEmpty) byId[route.id] = route;
    }
    final routes = byId.values.toList()
      ..sort((a, b) {
        final city = _cityName(a).compareTo(_cityName(b));
        return city != 0 ? city : a.name.compareTo(b.name);
      });
    if (!mounted) return;
    setState(() {
      _routes = routes;
      _loading = false;
    });
  }

  String _cityName(TravelRoute route) {
    final city = cityById(route.cityId);
    if (city == null) return route.cityId;
    return AppSettings.instance.localeCode == 'en' && city.engName.isNotEmpty
        ? city.engName
        : city.mmName;
  }

  bool _matches(String query, Iterable<String> fields) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return fields.any((field) => field.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final query = _query.text.trim();
    final logs = [
      for (final log in widget.logs)
        if (_matches(query, [
          log.routeName,
          log.startPlaceName,
          log.endPlaceName,
          log.mode.label,
        ]))
          log,
    ];
    final routes = [
      for (final route in _routes)
        if (_matches(query, [
          route.name,
          route.description,
          _cityName(route),
          cityById(route.cityId)?.engName ?? '',
          cityById(route.cityId)?.mmName ?? '',
        ]))
          route,
    ];
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Brand.gold, Brand.terracotta],
                      ),
                    ),
                    child: const Icon(
                      Icons.route_rounded,
                      color: Brand.cream,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.tripPickerTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: TextField(
                controller: _query,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.tripPickerSearchHint,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: Brand.terracotta,
                  ),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () => setState(_query.clear),
                        ),
                  filled: true,
                  fillColor: Brand.cream,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Brand.terracotta,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      children: [
                        if (widget.hasSelection)
                          _tile(
                            icon: Icons.close_rounded,
                            title: 'Remove trip',
                            selected: false,
                            onTap: () => Navigator.of(
                              context,
                            ).pop(const TripRoutePick.remove()),
                          ),
                        if (logs.isNotEmpty) ...[
                          _section(l10n.tripPickerYourTrips),
                          for (final log in logs)
                            _tile(
                              icon: log.mode.icon,
                              title: log.routeName,
                              subtitle:
                                  '${TripLog.formatKm(log.distanceMeters)}  ·  '
                                  '${TripLog.formatClock(log.movingDurationAt(log.endedAt ?? DateTime.now()))}'
                                  '${log.endPlaceName.isEmpty ? '' : '  ·  ${log.endPlaceName}'}',
                              selected: widget.selectedLogId == log.id,
                              onTap: () => Navigator.of(
                                context,
                              ).pop(TripRoutePick.log(log)),
                            ),
                        ],
                        if (routes.isNotEmpty) ...[
                          _section(l10n.tripPickerRecommended),
                          for (final route in routes)
                            _tile(
                              icon: Icons.route_outlined,
                              title: route.name,
                              subtitle: [
                                _cityName(route),
                                if (route.placeIds.isNotEmpty)
                                  l10n.tripPickerPlaces(route.placeIds.length),
                                if (route.description.trim().isNotEmpty)
                                  route.description.trim(),
                              ].join('  ·  '),
                              selected:
                                  widget.selectedRouteId == route.id &&
                                  widget.selectedLogId == null,
                              onTap: () => Navigator.of(
                                context,
                              ).pop(TripRoutePick.route(route)),
                            ),
                        ],
                        if (logs.isEmpty && routes.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.search_off_rounded,
                                  size: 44,
                                  color: Brand.terracotta,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  l10n.tripPickerEmpty,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: const Color(0xFF6B4A3A),
                                    height: 1.4,
                                  ),
                                ),
                              ],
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

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Brand.terracotta,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
    ),
  );

  Widget _tile({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? Brand.terracotta : Brand.cream,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? Brand.terracotta
                    : Brand.gold.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: selected
                      ? Brand.cream.withValues(alpha: 0.22)
                      : Brand.gold.withValues(alpha: 0.30),
                  child: Icon(
                    icon,
                    size: 20,
                    color: selected ? Brand.cream : Brand.terracotta,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected
                              ? Brand.cream
                              : const Color(0xFF3E2A20),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null && subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected
                                ? Brand.cream.withValues(alpha: 0.9)
                                : const Color(0xFF8A6A58),
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Brand.cream,
                    size: 22,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
