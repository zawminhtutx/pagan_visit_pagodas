import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/city/city_select_page.dart';
import 'package:bagan_pilgrimage/screens/explore/place_filter.dart';
import 'package:bagan_pilgrimage/screens/explore/recommended_places_section.dart';
import 'package:bagan_pilgrimage/screens/routes/create_custom_route_page.dart'
    show customTripCitiesForCountry, customTripDefaultCountryCity;
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/business_places.dart';
import 'package:bagan_pilgrimage/widgets/city_transit_card.dart';
import 'package:bagan_pilgrimage/widgets/searchable_select_box.dart';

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
  // Explore is browsing only: the selected city decides what shows,
  // never the user's current location (no Nearby/GPS filtering).
  UserJourney? _journey;
  PlaceKind? _kindFilter;
  // Three visit-state tabs; မရောက်ဖူး is the opening tab.
  PlaceStateFilter _stateFilter = PlaceStateFilter.notVisited;
  List<Pagoda> _community = const [];
  List<Pagoda> _approvedSubmissions = const [];
  int _refreshSeq = 0;

  /// Country/city select boxes above the place search. The default
  /// selection prioritizes the user's current GPS location (its
  /// country + nearest city); without a GPS city it falls back to
  /// the browsing city / stored country. Picking by hand stops GPS
  /// from overriding the boxes.
  // India/Nepal are always selectable (bundled pilgrimage), even
  // before the backend country list carries them.
  List<TravelCountry> _countries = withPilgrimageCountries(const [
    TravelCountry.myanmar,
  ]);
  List<TripCity> _remoteCities = const [];
  // Seeded with the bundled pilgrimage cities so the city select
  // shows Bodh Gaya/Lumbini/... before the dataset download lands;
  // the loader merge replaces this with server + bundled.
  List<RecommendedCity> _recommendedCities = bundledPilgrimageCities;
  String _countryId = TravelCountry.defaultCountryId;
  String _cityId = '';
  TripCity? _selectedCity;
  LatLng? _origin = TripSession.here;
  bool _userPickedCountryCity = false;

  /// Cities with admin transit lines, discovered from the backend
  /// (`GET /transit/cities`): cached copy first (offline), then a
  /// fresh fetch on every screen load — switching back to Explore
  /// recreates this state, so a newly added city (e.g. Mandalay)
  /// appears without an app restart. Empty (guest / offline with no
  /// cache / fetch failed) still shows the seeded Yangon/Bangkok/
  /// Prague cards.
  List<TransitCityIndexEntry> _transitIndex = const [];

  @override
  void initState() {
    super.initState();
    final defaults = customTripDefaultCountryCity(
      gpsCity: TripSession.here == null
          ? null
          : TripSession.nearestKnownCity(TripSession.here!),
      selectedCity: TripSession.hasCity ? TripSession.city : null,
      selectedCountryId: AppSettings.instance.selectedCountryId,
    );
    _countryId = defaults.countryId;
    _cityId = defaults.cityId;
    _selectedCity = _cityId.isEmpty ? null : cityById(_cityId);
    _refresh();
    _loadCountriesCities();
    _loadGpsDefault();
    _loadTransitIndex();
  }

  List<TripCity> get _cities => customTripCitiesForCountry(
    local: CityRegistry.all,
    remote: _remoteCities,
    recommended: _recommendedCities,
    countryId: _countryId,
    origin: _origin,
  );

  TripCity? get _cityObject {
    for (final city in _cities) {
      if (city.id == _cityId) return city;
    }
    return _selectedCity?.id == _cityId ? _selectedCity : null;
  }

  /// Cached city index first, then a fresh fetch; rebuilds only
  /// when the index actually changed, so this never loops.
  Future<void> _loadTransitIndex() async {
    final cached = await TransitCache.cachedCityIndex();
    if (!mounted) return;
    if (cached.isNotEmpty &&
        transitCityIndexSignature(cached) !=
            transitCityIndexSignature(_transitIndex)) {
      setState(() => _transitIndex = cached);
    }
    final fresh = await TransitCache.refreshCityIndex();
    if (!mounted || fresh == null) return;
    if (transitCityIndexSignature(fresh) !=
        transitCityIndexSignature(_transitIndex)) {
      setState(() => _transitIndex = fresh);
    }
  }

  /// Seeded transit city of a country, synthesized so its card
  /// never waits on (or disappears with) the catalog/index.
  TripCity? _seededTransitCity(String countryId) =>
      switch (normalizeTransitCountryId(countryId)) {
        'thailand' => const TripCity(
          id: 'bangkok',
          mmName: 'ဘန်ကောက်',
          engName: 'Bangkok',
          latitude: 13.7563,
          longitude: 100.5018,
          countryId: 'thailand',
        ),
        'czechia' => const TripCity(
          id: 'prague',
          mmName: 'ပရက်ဂ်',
          engName: 'Prague',
          latitude: 50.0755,
          longitude: 14.4378,
          countryId: 'czechia',
        ),
        'myanmar' => const TripCity(
          id: 'yangon',
          mmName: 'ရန်ကုန်',
          engName: 'Yangon',
          latitude: 16.8409,
          longitude: 96.1735,
          countryId: 'myanmar',
        ),
        _ => null,
      };

  /// Transit cards to show: the selected city when it has lines
  /// (seeded, or discovered in the backend index — e.g. Mandalay);
  /// in the all-cities view, every transit city of the selected
  /// country: catalog cities with lines, index cities of that
  /// country not in the catalog list yet (synthesized from the
  /// index row), and always the country's seeded city so Yangon /
  /// Bangkok / Prague never disappear.
  List<TripCity> get _transitCities {
    final selected = _cityObject;
    if (_cityId.isNotEmpty) {
      if (selected != null) {
        return transitEntryCityIdFor(
                  selected.id,
                  engName: selected.engName,
                  index: _transitIndex,
                ) !=
                null
            ? [selected]
            : const [];
      }
      // Selected id known but its city object has not loaded yet:
      // a seeded/index match still surfaces the card.
      final entry = transitIndexEntryFor(_cityId, index: _transitIndex);
      final entryId = transitEntryCityIdFor(_cityId, index: _transitIndex);
      if (entryId == null) return const [];
      final known = cityById(entryId);
      if (known != null) return [known];
      return [
        TripCity(
          id: entryId,
          mmName: entry?.mmName ?? '',
          engName: entry?.engName ?? '',
          latitude: 0,
          longitude: 0,
          countryId: entry?.countryId ?? _countryId,
        ),
      ];
    }
    final found = <String, TripCity>{};
    for (final city in _cities) {
      final entry = transitEntryCityIdFor(
        city.id,
        engName: city.engName,
        index: _transitIndex,
      );
      if (entry != null) found.putIfAbsent(entry, () => city);
    }
    for (final entry in _transitIndex) {
      if (normalizeTransitCountryId(entry.countryId) !=
          normalizeTransitCountryId(_countryId)) {
        continue;
      }
      if (found.containsKey(entry.cityId)) continue;
      // Prefer a known city (real pin/names) over the bare index row.
      final known = cityById(entry.cityId);
      found[entry.cityId] =
          known ??
          TripCity(
            id: entry.cityId,
            mmName: entry.mmName,
            engName: entry.engName,
            latitude: 0,
            longitude: 0,
            countryId: entry.countryId,
          );
    }
    final seeded = _seededTransitCity(_countryId);
    if (seeded != null) found.putIfAbsent(seeded.id, () => seeded);
    return found.values.toList();
  }

  /// Fresh GPS fix: until the user picks by hand, the country/city
  /// shown follow their current location.
  Future<void> _loadGpsDefault() async {
    final origin = await const LocationService().currentOrNull();
    if (!mounted || origin == null) return;
    TripSession.here = origin;
    final gpsCity = TripSession.nearestKnownCity(origin);
    setState(() {
      _origin = origin;
      if (!_userPickedCountryCity && gpsCity != null) {
        _countryId = gpsCity.countryId;
        _cityId = gpsCity.id;
        _selectedCity = gpsCity;
      }
    });
    if (!_userPickedCountryCity && gpsCity != null) {
      await _loadRemoteCities();
      _refresh();
    }
  }

  Future<void> _loadCountriesCities() async {
    try {
      final countries = await ApiClient.instance.countries();
      if (!mounted) return;
      if (countries.isNotEmpty) {
        setState(() {
          _countries = withPilgrimageCountries(countries);
          // Stored ids can be ISO codes (MM) while the catalog uses
          // names (myanmar): adopt the catalog's own id.
          for (final country in countries) {
            if (normalizeRecommendedCountryId(country.id) ==
                normalizeRecommendedCountryId(_countryId)) {
              _countryId = country.id;
              break;
            }
          }
          if (!countries.any((country) => country.id == _countryId)) {
            _countries = withPilgrimageCountries([
              TravelCountry(
                id: _countryId,
                mmName: _countryId,
                engName: _countryId,
              ),
              ...countries,
            ]);
          }
        });
      }
    } catch (_) {
      // Offline / old backend: Myanmar + local cities still work.
      if (mounted && _countryId != TravelCountry.defaultCountryId) {
        setState(
          () => _countries = withPilgrimageCountries([
            TravelCountry(
              id: _countryId,
              mmName: _countryId,
              engName: _countryId,
            ),
            TravelCountry.myanmar,
          ]),
        );
      }
    }
    if (ApiClient.instance.isLoggedIn) {
      try {
        final data = await RecommendedPlacesLoader().load();
        if (mounted) {
          setState(() => _recommendedCities = data.cities);
        }
      } catch (_) {
        // City options still come from local/remote catalogs; the
        // recommended section reports its own load state.
      }
    }
    await _loadRemoteCities();
  }

  Future<void> _loadRemoteCities() async {
    try {
      final cities = await ApiClient.instance.citiesByCountry(_countryId);
      if (!mounted) return;
      setState(() => _remoteCities = cities);
    } catch (_) {
      if (mounted) setState(() => _remoteCities = const []);
    }
  }

  Future<void> _syncBrowsingCity(TripCity? city) async {
    if (city == null) return;
    TripSession.city = city;
    await JourneyStore.setActiveCity(city.id);
  }

  Future<void> _pickCountry(String? countryId) async {
    if (countryId == null || countryId == _countryId) return;
    final gpsCity = _origin == null
        ? null
        : TripSession.nearestKnownCity(_origin!);
    final inGpsCountry =
        gpsCity != null &&
        normalizeRecommendedCountryId(gpsCity.countryId) ==
            normalizeRecommendedCountryId(countryId);
    setState(() {
      _userPickedCountryCity = true;
      _countryId = countryId;
      _remoteCities = const [];
      // Back in the GPS country, default to the GPS city again;
      // otherwise all cities of the picked country (so its
      // recommended places show instead of an empty city).
      _cityId = inGpsCountry ? gpsCity.id : '';
      _selectedCity = inGpsCountry ? gpsCity : null;
    });
    await AppSettings.instance.setSelectedCountryId(countryId);
    await AppSettings.instance.setManualCountryCitySelection(true);
    await _syncBrowsingCity(_selectedCity);
    await _loadRemoteCities();
    _refresh();
  }

  Future<void> _pickCity(String? cityId) async {
    if (cityId == null || cityId == _cityId) return;
    TripCity? city;
    for (final candidate in _cities) {
      if (candidate.id == cityId) city = candidate;
    }
    setState(() {
      _userPickedCountryCity = true;
      _cityId = cityId;
      _selectedCity = city;
    });
    await AppSettings.instance.setManualCountryCitySelection(true);
    await _syncBrowsingCity(city);
    _refresh();
  }

  Future<void> _refresh() async {
    // Guard against out-of-order completions when the kind filter changes
    // quickly: only the latest refresh may replace the community list.
    final seq = ++_refreshSeq;
    final journey = await _store.load();
    var community = const <Pagoda>[];
    try {
      final cityId = _cityId;
      final rows = await ApiClient.instance.sharedPlaces(
        cityId: cityId,
        kind: _kindFilter?.id ?? '',
      );
      community = [for (final row in rows) Pagoda.fromSharedJson(row)];
    } catch (_) {}
    // Approved Add Location submissions as Explore cards
    // (audience-filtered by the server; login required, so
    // guest/offline simply adds none).
    var approved = const <Pagoda>[];
    if (AppSettings.instance.isLoggedIn) {
      try {
        final items = await ApiClient.instance.approvedPlaceSubmissions(
          cityId: _cityId,
        );
        approved = [
          for (final item in items) item.toPagoda(cityFallback: _cityId),
        ];
      } catch (_) {}
    }
    if (mounted && seq == _refreshSeq) {
      setState(() {
        _journey = journey;
        _community = community;
        _approvedSubmissions = approved;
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

  /// Catalog + custom + community places, merged into the recommended
  /// cards by [RecommendedPlacesSection] (Bagan pagodas are part of
  /// Recommended Bagan). City/search/state/kind filtering happens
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
      // Deduped by submission-<id> in mergeUnique.
      ..._approvedSubmissions.where(isExploreCardPlace),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Country + city select boxes above the place search,
        // defaulting to the user's current GPS country/city.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(
            children: [
              Expanded(child: _countrySelectBox(context)),
              const SizedBox(width: 10),
              Expanded(child: _citySelectBox(context)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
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
        // Kind select box with icon-only transit button(s) beside
        // it (same height/radius as the select box): one per
        // transit city — the selected city, or every transit city
        // of the country in the all-cities view. No transit city =
        // the select box keeps the full width.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _kindSelectBox(context)),
              for (final transitCity in _transitCities) ...[
                const SizedBox(width: 10),
                CityTransitIconButton(
                  city: transitCity,
                  transitIndex: _transitIndex,
                ),
              ],
            ],
          ),
        ),
        // Sponsored/business listings for the selected city (the
        // selected country in the all-cities view). Empty city =
        // nothing shown; the recommended list below is untouched
        // either way. Advertise banner is in Settings.
        BusinessPlacesSection(
          key: ValueKey('business-$_cityId-$_countryId'),
          cityKeys: _cityId.isEmpty
              ? const []
              : [
                  if ((_cityObject?.engName ?? '').isNotEmpty)
                    _cityObject!.engName,
                  _cityId,
                  if ((_cityObject?.mmName ?? '').isNotEmpty)
                    _cityObject!.mmName,
                ],
          countryKey: _countryId,
        ),
        const SizedBox(height: 6),
        Expanded(
          child: RecommendedPlacesSection(
            query: widget.query,
            // The country/city select boxes above the search drive
            // browsing (GPS country/city by default).
            selectedCityId: _cityId,
            selectedCityLabel: _cityObject == null
                ? ''
                : (_isMy ? _cityObject!.mmName : _cityObject!.engName),
            selectedCityMmName: _cityObject?.mmName ?? '',
            selectedCityEngName: _cityObject?.engName ?? '',
            // Country scope applies to the all-cities view; a
            // selected city shows all of its recommended places.
            selectedCountryId: _countryId,
            localPlaces: _localPlaces(),
            journey: _journey,
            stateFilter: _stateFilter,
            kindFilter: _kindFilter,
            onPlaceReturned: _refresh,
            onClearKind: _clearKind,
          ),
        ),
      ],
    );
  }


  String _countryName(TravelCountry country) => _isMy
      ? (country.mmName.isNotEmpty ? country.mmName : country.engName)
      : (country.engName.isNotEmpty ? country.engName : country.mmName);

  String _cityName(TripCity city) => _isMy
      ? (city.mmName.isNotEmpty ? city.mmName : city.engName)
      : (city.engName.isNotEmpty ? city.engName : city.mmName);

  Widget _countrySelectBox(BuildContext context) {
    final options = _countries.any((c) => c.id == _countryId)
        ? _countries
        : [
            TravelCountry(
              id: _countryId,
              mmName: _countryId,
              engName: _countryId,
            ),
            ..._countries,
          ];
    return SearchableSelectBox(
      key: ValueKey('explore-country-$_countryId-${options.length}'),
      label: _isMy ? 'နိုင်ငံ' : 'Country',
      icon: Icons.public_outlined,
      value: _countryId,
      searchHint: _isMy ? 'ရှာရန်' : 'search',
      options: [
        for (final country in options)
          SearchableSelectOption(
            value: country.id,
            label: _countryName(country),
            searchText: '${country.mmName} ${country.engName}',
          ),
      ],
      onChanged: _pickCountry,
    );
  }

  Widget _citySelectBox(BuildContext context) {
    final cities = [
      // Keep the GPS/selected city visible before remote lists load.
      if (_cityObject != null && !_cities.any((c) => c.id == _cityId))
        _cityObject!,
      ..._cities,
    ];
    final value = _cityId.isEmpty || cities.any((c) => c.id == _cityId)
        ? _cityId
        : '';
    return SearchableSelectBox(
      key: ValueKey('explore-city-$value-${cities.length}-$_countryId'),
      label: _isMy ? 'မြို့' : 'City',
      icon: Icons.location_city_outlined,
      value: value,
      searchHint: _isMy ? 'ရှာရန်' : 'search',
      options: [
        SearchableSelectOption(
          value: '',
          label: _isMy ? 'မြို့အားလုံး' : 'All cities',
          searchText: 'all cities မြို့အားလုံး',
        ),
        for (final city in cities)
          SearchableSelectOption(
            value: city.id,
            label: _cityName(city),
            searchText: '${city.mmName} ${city.engName}',
          ),
      ],
      onChanged: _pickCity,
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

}
