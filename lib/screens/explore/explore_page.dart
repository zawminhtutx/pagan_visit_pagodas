import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/city/city_select_page.dart';
import 'package:bagan_pilgrimage/screens/explore/place_filter.dart';
import 'package:bagan_pilgrimage/screens/explore/recommended_places_section.dart';
import 'package:bagan_pilgrimage/screens/places/add_custom_place_page.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';

class PlacesSelectPage extends StatefulWidget {
  const PlacesSelectPage({super.key, required this.bagan});

  final BaganData bagan;

  @override
  State<PlacesSelectPage> createState() => _PlacesSelectPageState();
}

class _PlacesSelectPageState extends State<PlacesSelectPage> {
  String _query = '';

  Future<void> _pickCity() async {
    final city = await Navigator.of(context).push<TripCity>(
      MaterialPageRoute(builder: (_) => const CitySelectPage()),
    );
    if (city == null || !mounted) return;
    TripSession.city = city;
    await JourneyStore.setActiveCity(city.id);
    if (mounted) setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final city = TripSession.city;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.cityPlacesTitle(city.mmName)),
        actions: [
          IconButton(
            tooltip: context.l10n.addCity,
            icon: const Icon(Icons.location_city_outlined),
            onPressed: _pickCity,
          ),
        ],
      ),
      body: ExplorePage(
        key: ValueKey(city.id),
        data: widget.bagan.forCity(city.id),
        query: _query,
        onQueryChanged: (value) => setState(() => _query = value),
      ),
    );
  }
}

class ExplorePage extends StatefulWidget {
  const ExplorePage({
    super.key,
    required this.data,
    required this.query,
    required this.onQueryChanged,
  });
  final BaganData data;
  final String query;
  final ValueChanged<String> onQueryChanged;

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  // Built per use so the journey always belongs to the currently selected
  // city, even if this page is reused after a city change.
  JourneyStore get _store => JourneyStore();
  final _location = const LocationService();
  bool _nearby = false;
  bool _locating = false;
  LatLng? _origin;
  String? _locationError;
  UserJourney? _journey;
  PlaceKind? _kindFilter;
  PlaceStateFilter _stateFilter = PlaceStateFilter.all;
  List<Pagoda> _community = const [];
  int _refreshSeq = 0;

  /// Recommended cards currently visible in the section above; plain
  /// catalog/community rows for the same places are hidden below so a
  /// place is shown once, as its recommended card.
  List<RecommendedPlace> _visibleRecommended = const [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    // Guard against out-of-order completions when the kind filter changes
    // quickly: only the latest refresh may replace the community list.
    final seq = ++_refreshSeq;
    final journey = await _store.load();
    var community = const <Pagoda>[];
    try {
      final cityId = TripSession.hasCity ? TripSession.city.id : '';
      final rows = await ApiClient.instance.sharedPlaces(
        cityId: cityId,
        kind: _kindFilter?.id ?? '',
      );
      community = [for (final row in rows) Pagoda.fromSharedJson(row)];
    } catch (_) {}
    if (mounted && seq == _refreshSeq) {
      setState(() {
        _journey = journey;
        _community = community;
      });
    }
  }

  void _selectKind(PlaceKind? kind) {
    if (_kindFilter == kind) return;
    setState(() => _kindFilter = kind);
    _refresh();
  }

  bool get _hasActiveFilters =>
      _stateFilter != PlaceStateFilter.all ||
      _kindFilter != null ||
      widget.query.trim().isNotEmpty;

  void _clearFilters() {
    final hadKind = _kindFilter != null;
    setState(() {
      _stateFilter = PlaceStateFilter.all;
      _kindFilter = null;
    });
    if (hadKind) _refresh();
  }

  IconData _stateIcon(PlaceStateFilter filter) => switch (filter) {
    PlaceStateFilter.all => Icons.apps_outlined,
    PlaceStateFilter.notVisited => Icons.explore_outlined,
    PlaceStateFilter.wantToGo => Icons.bookmark_border,
    PlaceStateFilter.visited => Icons.check_circle_outline,
  };

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';

  String _stateLabel(PlaceStateFilter filter) => switch (filter) {
    PlaceStateFilter.all => context.l10n.all,
    PlaceStateFilter.notVisited => _isMy ? 'မရောက်ဖူး' : 'Not visited',
    PlaceStateFilter.wantToGo => context.l10n.wantToGo,
    PlaceStateFilter.visited => context.l10n.visited,
  };

  /// Full kind picker: every [PlaceKind], grouped by [PlaceGroup], with
  /// search. The chip row only shows the spotlight kinds for quick access.
  Future<void> _showKindPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var kindQuery = '';
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final kinds = PlaceKind.matching(kindQuery);
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.75,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _isMy ? 'အမျိုးအစား ရွေးရန်' : 'Choose a kind',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: SearchBar(
                        leading: const Icon(Icons.search),
                        hintText: _isMy ? 'အမျိုးအစား ရှာရန်' : 'Search kinds',
                        onChanged: (value) =>
                            setSheetState(() => kindQuery = value),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        children: [
                          ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.apps_outlined),
                            ),
                            title: Text(context.l10n.all),
                            trailing: _kindFilter == null
                                ? const Icon(Icons.check)
                                : null,
                            onTap: () {
                              _selectKind(null);
                              Navigator.of(sheetContext).pop();
                            },
                          ),
                          for (final group in PlaceGroup.values)
                            if (kinds.any((kind) => kind.group == group)) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  16,
                                  16,
                                  4,
                                ),
                                child: Text(
                                  group.label,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.labelLarge,
                                ),
                              ),
                              for (final kind in kinds.where(
                                (kind) => kind.group == group,
                              ))
                                ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: kind.color.withValues(
                                      alpha: 0.18,
                                    ),
                                    child: Icon(kind.icon, color: kind.color),
                                  ),
                                  title: Text(kind.label),
                                  trailing: _kindFilter == kind
                                      ? const Icon(Icons.check)
                                      : null,
                                  onTap: () {
                                    _selectKind(kind);
                                    Navigator.of(sheetContext).pop();
                                  },
                                ),
                            ],
                          if (kinds.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                _isMy ? 'ကိုက်ညီသော အမျိုးအစား မရှိပါ။' : 'No matching kind.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _addPlace() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const AddCustomPlacePage()),
    );
    if (result == null) return;
    await _store.addCustomPlace(const UserJourney.empty(), result);
    try {
      await ApiClient.instance.publishSharedPlaceIfVisible(result);
    } catch (_) {}
    await _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.placeSaved('${result['mmName']}'))),
    );
  }

  Future<void> _enableNearby() async {
    setState(() {
      _nearby = true;
      _locating = true;
      _locationError = null;
    });
    try {
      final origin = await _location.current();
      if (!mounted) return;
      setState(() {
        _origin = origin;
        _locating = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  List<Pagoda> _places() {
    // City and search are applied per source (catalog data is already the
    // selected city's, custom places come from that city's journey, and
    // community places are fetched with cityId + kind), then state + kind
    // are applied together on the merged list, so all four compose.
    final extras =
        _journey?.customPlaces.map(Pagoda.fromLocalJson).toList() ?? const [];
    final catalog = widget.data.search(widget.query);
    final custom = extras.where(_matchesQuery);
    final community = _community.where(_matchesQuery);
    final merged = Pagoda.mergeUnique([
      ...catalog,
      ...custom,
      ...community,
    ]).where(
      (place) => !_visibleRecommended.any(
        (recommended) => recommendedMatchesPagoda(recommended, place),
      ),
    );
    final filtered = [
      for (final place in merged)
        if (placeMatchesFilters(
          place,
          journey: _journey,
          state: _stateFilter,
          kind: _kindFilter,
        ))
          place,
    ];
    if (_nearby && _origin != null) {
      return widget.data.nearby(filtered, _origin!);
    }
    return filtered;
  }

  bool _matchesQuery(Pagoda place) {
    final normalized = widget.query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return place.mmName.toLowerCase().contains(normalized) ||
        place.engName.toLowerCase().contains(normalized) ||
        place.kind.label.toLowerCase().contains(normalized) ||
        place.authorName.toLowerCase().contains(normalized);
  }

  @override
  Widget build(BuildContext context) {
    final places = _places();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SearchBar(
            leading: const Icon(Icons.search),
            hintText: context.l10n.searchByPlaceName,
            onChanged: widget.onQueryChanged,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              FilterChip(
                label: Text(context.l10n.all),
                selected: !_nearby,
                onSelected: (_) => setState(() {
                  _nearby = false;
                  _locationError = null;
                }),
              ),
              const SizedBox(width: 8),
              FilterChip(
                avatar: _locating
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.near_me_outlined, size: 18),
                label: Text(context.l10n.nearby),
                selected: _nearby,
                onSelected: (_) => _enableNearby(),
              ),
              const Spacer(),
              Text(
                context.l10n.placeCount(places.length),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final filter in PlaceStateFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(_stateIcon(filter), size: 18),
                    label: Text(_stateLabel(filter)),
                    selected: _stateFilter == filter,
                    onSelected: (_) =>
                        setState(() => _stateFilter = filter),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(context.l10n.all),
                  selected: _kindFilter == null,
                  onSelected: (_) => _selectKind(null),
                ),
              ),
              for (final kind in PlaceKind.spotlight)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(kind.icon, size: 18, color: kind.color),
                    label: Text(kind.label),
                    selected: _kindFilter == kind,
                    onSelected: (_) =>
                        _selectKind(_kindFilter == kind ? null : kind),
                  ),
                ),
              // A kind picked from the full list stays visible (and
              // clearable) in the chip row.
              if (_kindFilter != null &&
                  !PlaceKind.spotlight.contains(_kindFilter))
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(
                      _kindFilter!.icon,
                      size: 18,
                      color: _kindFilter!.color,
                    ),
                    label: Text(_kindFilter!.label),
                    selected: true,
                    onSelected: (_) => _selectKind(null),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: const Icon(Icons.category_outlined, size: 18),
                  label: Text(_isMy ? 'အမျိုးအစားအားလုံး' : 'All kinds'),
                  onPressed: _showKindPicker,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.data.places.isEmpty
                    ? context.l10n.exploreEmptyCityHint(TripSession.city.mmName)
                    : context.l10n.exploreHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  onPressed: _addPlace,
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: Text(context.l10n.addPlace),
                ),
              ),
            ],
          ),
        ),
        if (_locationError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              _locationError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        RecommendedPlacesSection(
          query: widget.query,
          // Default the recommended filter to the selected city; no
          // city selected means all recommended places show.
          selectedCityId: TripSession.hasCity ? TripSession.city.id : '',
          onVisiblePlacesChanged: (visible) {
            if (mounted) {
              setState(() => _visibleRecommended = visible);
            }
          },
        ),
        Expanded(
          child: places.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _hasActiveFilters
                              ? _isMy
                                  ? 'စစ်ထုတ်မှုနှင့် ကိုက်ညီသော နေရာမရှိပါ။ အခြေအနေ သို့မဟုတ် အမျိုးအစား ပြောင်းကြည့်ပါ။'
                                  : 'No places match these filters. Try a different state or kind.'
                              : context.l10n.exploreNoPlaces,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        if (_stateFilter != PlaceStateFilter.all ||
                            _kindFilter != null) ...[
                          FilledButton.tonalIcon(
                            onPressed: _clearFilters,
                            icon: const Icon(Icons.filter_alt_off),
                            label: Text(_isMy ? 'စစ်ထုတ်မှု ရှင်းရန်' : 'Clear filters'),
                          ),
                          const SizedBox(height: 8),
                        ],
                        FilledButton.icon(
                          onPressed: _addPlace,
                          icon: const Icon(Icons.add_location_alt_outlined),
                          label: Text(context.l10n.addPlace),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: places.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final place = places[index];
              final distance = _nearby && _origin != null && place.point != null
                  ? LocationService.formatDistance(
                      LocationService.metersBetween(_origin!, place.point!),
                    )
                  : null;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                leading: CircleAvatar(
                  backgroundColor: place.kind.color.withValues(alpha: 0.18),
                  child: Icon(
                    place.hasLocation
                        ? place.kind.icon
                        : Icons.location_off_outlined,
                    color: place.kind.color,
                  ),
                ),
                title: Text(place.mmName),
                subtitle: Text(
                  [
                    place.kind.label,
                    if (placeMatchesState(
                      place,
                      _journey,
                      PlaceStateFilter.wantToGo,
                    ))
                      context.l10n.wantToGo,
                    if (placeMatchesState(
                      place,
                      _journey,
                      PlaceStateFilter.visited,
                    ))
                      context.l10n.visited,
                    if (place.isShared && place.authorName.isNotEmpty)
                      place.authorName,
                    place.engName,
                    if (distance != null && distance.isNotEmpty) distance,
                  ].where((text) => text.isNotEmpty).join('  •  '),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (placeMatchesState(
                      place,
                      _journey,
                      PlaceStateFilter.wantToGo,
                    ))
                      Icon(
                        Icons.bookmark,
                        size: 18,
                        color: Colors.amber,
                        semanticLabel: context.l10n.wantToGo,
                      ),
                    if (placeMatchesState(
                      place,
                      _journey,
                      PlaceStateFilter.visited,
                    ))
                      Icon(
                        Icons.check_circle,
                        size: 18,
                        color: Colors.green,
                        semanticLabel: context.l10n.visited,
                      ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PlaceDetailPage(place: place),
                    ),
                  );
                  await _refresh();
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
