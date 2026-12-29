import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/city/city_select_page.dart';
import 'package:bagan_pilgrimage/screens/explore/place_filter.dart';
import 'package:bagan_pilgrimage/screens/explore/recommended_places_section.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/city_transit_card.dart';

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
  // Three visit-state tabs; မရောက်ဖူး is the opening tab.
  PlaceStateFilter _stateFilter = PlaceStateFilter.notVisited;
  List<Pagoda> _community = const [];
  int _refreshSeq = 0;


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

  void _clearKind() {
    if (_kindFilter == null) return;
    _selectKind(null);
  }

  IconData _stateIcon(PlaceStateFilter filter) => switch (filter) {
    PlaceStateFilter.all => Icons.apps_outlined,
    PlaceStateFilter.notVisited => Icons.explore_outlined,
    PlaceStateFilter.wantToGo => Icons.bookmark_border,
    PlaceStateFilter.visited => Icons.check_circle_outline,
  };

  static const _tabs = [
    PlaceStateFilter.notVisited,
    PlaceStateFilter.wantToGo,
    PlaceStateFilter.visited,
  ];

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';

  String _stateLabel(PlaceStateFilter filter) => switch (filter) {
    PlaceStateFilter.all => context.l10n.all,
    PlaceStateFilter.notVisited => _isMy ? 'မရောက်ဖူး' : 'Not visited',
    PlaceStateFilter.wantToGo => _isMy ? 'သွားချင်သည်' : 'Want to go',
    PlaceStateFilter.visited => context.l10n.visited,
  };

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

  /// Catalog + custom + community places, merged into the recommended
  /// cards by [RecommendedPlacesSection] (BaganMap pagodas become part
  /// of Recommended Bagan). City/search/state/kind filtering happens
  /// there, on the merged cards.
  List<Pagoda> _localPlaces() {
    final extras =
        _journey?.customPlaces.map(Pagoda.fromLocalJson).toList() ?? const [];
    // Trip points live embedded in their trip unit (route waypoints),
    // never as individual places. Legacy copies may still sit in
    // customPlaces or come back in _community as shared places with
    // the same clientId; keep those out of Explore entirely (all
    // tabs) so trip locations cannot mix into recommended places.
    return Pagoda.mergeUnique([
      ...widget.data.places,
      ...extras.where(isExploreCardPlace),
      ..._community.where(isExploreCardPlace),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: SearchBar(
            leading: const Icon(Icons.search, color: Brand.terracotta),
            hintText: context.l10n.searchByPlaceName,
            onChanged: widget.onQueryChanged,
          ),
        ),
        // Three visit-state tabs: မရောက်ဖူး / သွားချင်သည် / ရောက်ပြီး.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Brand.cream,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Brand.terracotta.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                for (final tab in _tabs)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => setState(() => _stateFilter = tab),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _stateFilter == tab
                              ? Brand.terracotta
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _stateIcon(tab),
                              size: 16,
                              color: _stateFilter == tab
                                  ? Brand.gold
                                  : Brand.terracotta,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                _stateLabel(tab),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _stateFilter == tab
                                      ? Brand.cream
                                      : Brand.terracotta,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _kindSelectBox(context)),
              const SizedBox(width: 8),
              _nearbyButton(context),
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
        // Selected city's transit lines (Yangon YBS / Bangkok /
        // Prague), right in Explore — selecting the city must
        // surface its lines here, wherever the user physically is.
        if (TripSession.hasCity &&
            transitEntryCityIdFor(
                  TripSession.city.id,
                  engName: TripSession.city.engName,
                ) !=
                null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: CityTransitCard(city: TripSession.city),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: RecommendedPlacesSection(
            query: widget.query,
            // The manually selected city is authoritative for
            // browsing: its recommended places show even when the
            // stored selected country is stale (e.g. Thailand left
            // over while Yangon is picked), which used to filter
            // every recommended place out. The country scope follows
            // the selected city; with no city selected it follows
            // the stored country selection.
            selectedCityId: TripSession.hasCity ? TripSession.city.id : '',
            selectedCityLabel: TripSession.hasCity
                ? (_isMy
                      ? TripSession.city.mmName
                      : TripSession.city.engName)
                : '',
            selectedCountryId: TripSession.hasCity
                ? TripSession.city.countryId
                : AppSettings.instance.selectedCountryId,
            localPlaces: _localPlaces(),
            journey: _journey,
            stateFilter: _stateFilter,
            kindFilter: _kindFilter,
            nearbyOrigin: _nearby ? _origin : null,
            onPlaceReturned: _refresh,
            onClearKind: _clearKind,
          ),
        ),
      ],
    );
  }

  /// Place-kind select box with icon (all kinds, grouped order).
  Widget _kindSelectBox(BuildContext context) {
    final selected = _kindFilter;
    return DropdownButtonFormField<PlaceKind?>(
      key: ValueKey('explore-kind-${selected?.id ?? 'all'}'),
      initialValue: selected,
      isExpanded: true,
      menuMaxHeight: 420,
      icon: const Icon(Icons.expand_more, color: Brand.terracotta),
      decoration: InputDecoration(
        labelText: _isMy ? 'အမျိုးအစား' : 'Kind',
        prefixIcon: Icon(
          selected?.icon ?? Icons.category_outlined,
          color: selected?.color ?? Brand.terracotta,
        ),
        filled: true,
        fillColor: Brand.cream,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: Brand.terracotta.withValues(alpha: 0.45),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: Brand.terracotta.withValues(alpha: 0.45),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Brand.terracotta, width: 1.6),
        ),
      ),
      items: [
        DropdownMenuItem<PlaceKind?>(
          value: null,
          child: Row(
            children: [
              const Icon(
                Icons.apps_outlined,
                size: 18,
                color: Brand.terracotta,
              ),
              const SizedBox(width: 8),
              Text(_isMy ? 'အမျိုးအစားအားလုံး' : 'All kinds'),
            ],
          ),
        ),
        for (final kind in PlaceKind.values)
          DropdownMenuItem<PlaceKind?>(
            value: kind,
            child: Row(
              children: [
                Icon(kind.icon, size: 18, color: kind.color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(kind.label, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
      ],
      onChanged: _selectKind,
    );
  }

  Widget _nearbyButton(BuildContext context) {
    return FilterChip(
      avatar: _locating
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.near_me_outlined, size: 18),
      label: const Text('Nearby'),
      selected: _nearby,
      selectedColor: Brand.terracotta.withValues(alpha: 0.18),
      checkmarkColor: Brand.terracotta,
      side: BorderSide(color: Brand.terracotta.withValues(alpha: 0.45)),
      onSelected: (value) {
        if (value) {
          _enableNearby();
        } else {
          setState(() {
            _nearby = false;
            _locationError = null;
          });
        }
      },
    );
  }
}
