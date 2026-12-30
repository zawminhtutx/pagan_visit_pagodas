import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/widgets/map/pagoda_map_pin.dart';
import 'package:bagan_pilgrimage/widgets/place_gallery_sheet.dart';
import 'package:bagan_pilgrimage/widgets/searchable_select_box.dart';

/// Trip name auto-built from the checked locations, in check order:
/// `A → B → C`. Blank names are skipped.
String customTripAutoName(Iterable<String> placeNames) => [
  for (final name in placeNames)
    if (name.trim().isNotEmpty) name.trim(),
].join(' → ');

/// Whether a selection change may rewrite the trip-name field: only
/// while it is empty or still holds the previous auto-generated name.
/// Once the user types their own name it is never overwritten.
bool customTripNameIsAuto(String current, String lastAuto) =>
    current.trim().isEmpty || current == lastAuto;

/// One-shot guard for the Save action. Saving used to await a
/// fresh GPS fix (up to ~20s) with both Save buttons still
/// enabled and no feedback, so a second tap started a second
/// save; both then popped the navigator — the second pop removed
/// the home shell itself and left a black screen that never
/// came back. Only the first tap may proceed.
class CustomTripSaveGuard {
  bool _saving = false;
  bool get isSaving => _saving;

  /// True only for the first caller until [reset].
  bool tryBegin() {
    if (_saving) return false;
    _saving = true;
    return true;
  }

  void reset() => _saving = false;
}

/// Default country/city for a new custom trip: the user's current
/// GPS location wins over the browsing selection, so the select
/// boxes open on the country/city the user is actually in. Without
/// a GPS city, fall back to the selected browsing city/country.
({String countryId, String cityId}) customTripDefaultCountryCity({
  TripCity? gpsCity,
  TripCity? selectedCity,
  String selectedCountryId = '',
}) {
  if (gpsCity != null) {
    return (countryId: gpsCity.countryId, cityId: gpsCity.id);
  }
  if (selectedCity != null) {
    return (countryId: selectedCity.countryId, cityId: selectedCity.id);
  }
  return (
    countryId: selectedCountryId.isNotEmpty
        ? selectedCountryId
        : TravelCountry.defaultCountryId,
    cityId: '',
  );
}

/// Every city offered for [countryId]: local/catalog/custom cities,
/// the server's city list for that country, and recommended-dataset
/// cities, deduped by id/name. Sorted nearest to [origin] (the
/// user's GPS location) first, then by name.
List<TripCity> customTripCitiesForCountry({
  required Iterable<TripCity> local,
  required Iterable<TripCity> remote,
  required Iterable<RecommendedCity> recommended,
  required String countryId,
  LatLng? origin,
}) {
  final country = normalizeRecommendedCountryId(countryId);
  bool inCountry(String id) => normalizeRecommendedCountryId(id) == country;
  final seenIds = <String>{};
  final seenNames = <String>{};
  final cities = <TripCity>[];
  void add(TripCity city) {
    if (city.id.isEmpty || !inCountry(city.countryId)) return;
    final nameKey =
        '${city.mmName.trim().toLowerCase()}|${city.engName.trim().toLowerCase()}';
    if (!seenIds.add(city.id) || !seenNames.add(nameKey)) return;
    cities.add(city);
  }

  for (final city in local) {
    add(city);
  }
  for (final city in remote) {
    add(city);
  }
  for (final city in recommended) {
    add(
      TripCity(
        id: city.catalogCityId.isNotEmpty
            ? city.catalogCityId
            : (city.id.startsWith('city-') ? city.id.substring(5) : city.id),
        mmName: city.mmName,
        engName: city.engName,
        latitude: city.latitude ?? 0,
        longitude: city.longitude ?? 0,
        countryId: city.countryId,
      ),
    );
  }
  cities.sort((a, b) {
    if (origin != null) {
      final byDistance = LocationService.metersBetween(
        origin,
        a.point,
      ).compareTo(LocationService.metersBetween(origin, b.point));
      if (byDistance != 0) return byDistance;
    }
    return a.engName.compareTo(b.engName);
  });
  return cities;
}

class CreateCustomRoutePage extends StatefulWidget {
  const CreateCustomRoutePage({
    super.key,
    required this.data,
    required this.extraPlaces,
    this.existing,
  });
  final BaganData data;
  final List<Pagoda> extraPlaces;
  final TravelRoute? existing;

  @override
  State<CreateCustomRoutePage> createState() => _CreateCustomRoutePageState();
}

class _CreateCustomRoutePageState extends State<CreateCustomRoutePage> {
  final _name = TextEditingController();
  final _query = TextEditingController();
  /// Checked place ids in check order (Dart sets keep insertion
  /// order), so the auto trip name lists them A → B → C as checked.
  final _selected = <String>{};

  /// Last name this page auto-filled; a manual edit diverging from
  /// it stops auto-filling (the field stays editable).
  String _lastAutoName = '';
  List<RecommendedPlace> _recommended = const [];

  /// User's own added locations from every city journey (not just
  /// the selected city's), for the map picker.
  List<Pagoda> _ownPlaces = const [];
  // Bundled pilgrimage cities seed the city select before the
  // recommended dataset download lands.
  Map<String, RecommendedCity> _citiesById = {
    for (final city in bundledPilgrimageCities) city.id: city,
  };
  bool _loadingRecommended = false;
  bool _needsLogin = false;

  /// Country/city select boxes. Defaults prioritize the user's
  /// current GPS location over the browsing selection.
  List<TravelCountry> _countries = withPilgrimageCountries(const [
    TravelCountry.myanmar,
  ]);
  List<TripCity> _remoteCities = const [];
  String _countryId = TravelCountry.defaultCountryId;
  String _cityId = '';
  LatLng? _origin = TripSession.here;
  bool _userPickedCountryCity = false;
  final _saveGuard = CustomTripSaveGuard();

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _name.text = existing.name;
      _selected.addAll(existing.placeIds);
      // If the saved name is exactly the auto name of its places,
      // keep auto-filling on further checks; a custom name is kept.
      final byId = {
        for (final place in [...widget.data.places, ...widget.extraPlaces])
          place.id: place,
      };
      final auto = customTripAutoName([
        for (final id in existing.placeIds)
          if (byId[id] != null) _placeName(byId[id]!),
      ]);
      if (auto.isNotEmpty && existing.name == auto) _lastAutoName = auto;
    }
    final defaults = customTripDefaultCountryCity(
      gpsCity: widget.existing == null && TripSession.here != null
          ? TripSession.nearestKnownCity(TripSession.here!)
          : null,
      selectedCity: TripSession.hasCity ? TripSession.city : null,
      selectedCountryId: AppSettings.instance.selectedCountryId,
    );
    _countryId = defaults.countryId;
    _cityId = defaults.cityId;
    _loadRecommended();
    _loadOwnPlaces();
    _loadCountriesCities();
    if (widget.existing == null) _loadGpsDefault();
  }

  /// Fresh GPS fix: if the user has not touched the select boxes
  /// yet, the country/city shown follow their current location.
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
      }
    });
    if (!_userPickedCountryCity && gpsCity != null) {
      await _loadRemoteCities();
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
              TravelCountry(id: _countryId, mmName: _countryId, engName: _countryId),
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
            TravelCountry(id: _countryId, mmName: _countryId, engName: _countryId),
            TravelCountry.myanmar,
          ]),
        );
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

  List<TripCity> get _cities => customTripCitiesForCountry(
    local: CityRegistry.all,
    remote: _remoteCities,
    recommended: _citiesById.values,
    countryId: _countryId,
    origin: _origin,
  );

  TripCity? get _selectedCity {
    for (final city in _cities) {
      if (city.id == _cityId) return city;
    }
    return null;
  }

  String _cityName(TripCity city) =>
      AppSettings.instance.localeCode == 'en' && city.engName.isNotEmpty
      ? city.engName
      : (city.mmName.isNotEmpty ? city.mmName : city.engName);

  Future<void> _pickCountry(String? countryId) async {
    if (countryId == null || countryId == _countryId) return;
    final gpsCity = _origin == null
        ? null
        : TripSession.nearestKnownCity(_origin!);
    setState(() {
      _userPickedCountryCity = true;
      _countryId = countryId;
      _remoteCities = const [];
      // Back in the GPS country, default to the GPS city again;
      // otherwise show all cities of the picked country.
      _cityId =
          gpsCity != null &&
              normalizeRecommendedCountryId(gpsCity.countryId) ==
                  normalizeRecommendedCountryId(countryId)
          ? gpsCity.id
          : '';
    });
    await _loadRemoteCities();
  }

  Future<void> _loadOwnPlaces() async {
    try {
      final app = await JourneyStore.loadApp();
      final seen = <String>{};
      final own = <Pagoda>[];
      for (final journey in app.cities.values) {
        for (final raw in journey.customPlaces) {
          final place = Pagoda.fromLocalJson(raw);
          // Own added locations only: trip GPS points / recommended
          // snapshots embedded in trips are not standalone places.
          if (place.isTripPoint || !seen.add(place.id)) continue;
          own.add(place);
        }
      }
      if (mounted) setState(() => _ownPlaces = own);
    } catch (_) {
      // Picker still has catalog/recommended/extra places.
    }
  }

  /// Recommended places for the selected city/country. The catalog
  /// payload only has places for Bagan, so without this the picker
  /// was empty for every other city. Server places are login-only:
  /// guests keep the catalog/custom list and see a login hint.
  Future<void> _loadRecommended() async {
    if (!ApiClient.instance.isLoggedIn) {
      setState(() => _needsLogin = true);
      return;
    }
    setState(() => _loadingRecommended = true);
    try {
      final data = await RecommendedPlacesLoader().load();
      if (!mounted) return;
      setState(() {
        _recommended = data.places;
        _citiesById = data.citiesById;
      });
    } on ApiException catch (error) {
      if (mounted && error.statusCode == 401) {
        setState(() => _needsLogin = true);
      }
    } catch (_) {
      // Offline / old backend: catalog and custom places still work.
    } finally {
      if (mounted) setState(() => _loadingRecommended = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _query.dispose();
    super.dispose();
  }

  /// Places for the country/city chosen in the select boxes.
  /// Recommended places are scoped by the picker itself; catalog
  /// and own places are scoped here so another city's places do
  /// not leak into the list.
  List<Pagoda> get _allPlaces {
    final places = tripPickerPlaces(
      catalog: widget.data.places,
      extra: widget.extraPlaces,
      recommended: _recommended,
      cityId: _cityId,
      countryId: _countryId,
      isMy: AppSettings.instance.localeCode != 'en',
      citiesById: _citiesById,
    );
    return [
      for (final place in places)
        if (place.isRecommendedSnapshot || _placeInScope(place)) place,
    ];
  }

  bool _placeInScope(Pagoda place) {
    if (_cityId.isNotEmpty) {
      return place.cityId == _cityId ||
          place.cityId == 'city-$_cityId' ||
          'city-${place.cityId}' == _cityId;
    }
    final city = cityById(place.cityId);
    if (city != null) {
      return normalizeRecommendedCountryId(city.countryId) ==
          normalizeRecommendedCountryId(_countryId);
    }
    // Unknown city: catalog places are Myanmar (Bagan).
    return normalizeRecommendedCountryId(_countryId) == 'myanmar';
  }

  /// Map picker places: ALL recommended locations in the whole
  /// selected country (every city, not just the selected one) plus
  /// the user's own added locations and the catalog places.
  List<Pagoda> get _mapPlaces => tripPickerPlaces(
    catalog: widget.data.places,
    extra: [
      for (final place in [...widget.extraPlaces, ..._ownPlaces])
        if (_placeInCountry(place)) place,
    ],
    recommended: _recommended,
    cityId: '',
    countryId: _countryId,
    isMy: AppSettings.instance.localeCode != 'en',
    citiesById: _citiesById,
  );

  /// Every place a checked id can resolve to (list + map picker),
  /// so a place picked on the map in another city still names and
  /// saves with the trip.
  bool _placeInCountry(Pagoda place) {
    final city = cityById(place.cityId);
    if (city == null) {
      return normalizeRecommendedCountryId(_countryId) == 'myanmar';
    }
    return normalizeRecommendedCountryId(city.countryId) ==
        normalizeRecommendedCountryId(_countryId);
  }

  List<Pagoda> get _knownPlaces {
    final seen = <String>{};
    return [
      for (final place in [
        ..._mapPlaces,
        ..._allPlaces,
        // Checked places stay resolvable (name/save) even after the
        // user switches the country/city select boxes.
        ...widget.data.places,
        ...widget.extraPlaces,
        ..._ownPlaces,
        ...tripPickerPlaces(
          catalog: const [],
          extra: const [],
          recommended: _recommended,
          isMy: AppSettings.instance.localeCode != 'en',
          citiesById: _citiesById,
        ),
      ])
        if (seen.add(place.id)) place,
    ];
  }

  List<Pagoda> get _places {
    final all = _allPlaces;
    final query = _query.text.trim().toLowerCase();
    if (query.isEmpty) return all;
    return [
      for (final place in all)
        if (place.mmName.toLowerCase().contains(query) ||
            place.engName.toLowerCase().contains(query))
          place,
    ];
  }

  String _placeName(Pagoda place) =>
      AppSettings.instance.localeCode == 'en' && place.engName.isNotEmpty
      ? place.engName
      : place.mmName;

  /// Checking/unchecking a location rewrites the trip name with the
  /// checked location names in check order (A → B → C), unless the
  /// user has typed their own name.
  void _syncAutoName() {
    if (!customTripNameIsAuto(_name.text, _lastAutoName)) return;
    final byId = {for (final place in _knownPlaces) place.id: place};
    // A checked place not loaded yet (recommended still fetching)
    // must not drop out of the name; wait until all resolve.
    if (_selected.any((id) => byId[id] == null)) return;
    final auto = customTripAutoName([
      for (final id in _selected)
        if (byId[id] != null) _placeName(byId[id]!),
    ]);
    _lastAutoName = auto;
    _name.value = TextEditingValue(
      text: auto,
      selection: TextSelection.collapsed(offset: auto.length),
    );
  }

  void _togglePlace(String id, bool checked) {
    setState(() {
      if (checked) {
        _selected.add(id);
      } else {
        _selected.remove(id);
      }
      _syncAutoName();
    });
  }

  /// Long-press a place row: photo drawer (tap/checkbox still
  /// selects). The drawer's action adds/removes it from the trip.
  Future<void> _showPlaceDrawer(Pagoda place) async {
    final selected = _selected.contains(place.id);
    final action = await showPlaceGallerySheet(
      context,
      title: _placeName(place),
      subtitle: place.kind.label,
      snippet: place.description ?? '',
      photos: place.galleryPhotos,
      primaryLabel: selected
          ? context.l10n.removeFromTrip
          : context.l10n.addToTrip,
      primaryIcon: selected
          ? Icons.remove_circle_outline
          : Icons.add_circle_outline,
    );
    if (!mounted || action != PlaceGalleryAction.primary) return;
    _togglePlace(place.id, !selected);
  }

  /// Map icon beside place search: opens a map showing every
  /// recommended location in the whole country plus the user's own
  /// added locations, each with its name label; tapping a label/pin
  /// checks/unchecks it and the route is drawn nearest-first from
  /// the current location. Done returns the selection in that
  /// visit order so locations and the auto trip name update together.
  Future<void> _openMapPicker() async {
    final places = [
      for (final place in _mapPlaces)
        if (place.hasLocation) place,
    ];
    final picked = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute(
        builder: (_) => _TripPlaceMapPickerPage(
          places: places,
          selected: {..._selected},
          center: _origin ?? _selectedCity?.point ?? TripSession.city.point,
          nameOf: _placeName,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selected
        ..clear()
        ..addAll(picked);
      _syncAutoName();
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('ခရီးစဉ်အမည် ထည့်ပါ။')));
      return;
    }
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('နေရာအနည်းဆုံး တစ်ခု ရွေးပါ။')),
      );
      return;
    }
    // One save only: a second tap while saving must not start a
    // second pop (that removed the home shell -> black screen).
    if (!_saveGuard.tryBegin()) return;
    setState(() {});
    var popped = false;
    try {
      final selected = [
        for (final place in _knownPlaces)
          if (_selected.contains(place.id)) place,
      ];
      // Never block saving on a fresh GPS fix: the origin loaded
      // for the select boxes is enough to order stops nearest
      // first. Only with no known origin, try briefly.
      var origin = _origin ?? TripSession.here;
      if (origin == null) {
        try {
          origin = await const LocationService().currentOrNull().timeout(
            const Duration(seconds: 3),
            onTimeout: () => null,
          );
        } catch (_) {
          origin = null;
        }
      }
      final ordered = widget.data.arranged(selected, start: origin);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      if (!navigator.canPop()) return;
      popped = true;
      navigator.pop(<String, dynamic>{
        'id':
            widget.existing?.id ??
            'local-route-${DateTime.now().microsecondsSinceEpoch}',
        'name': name,
        'description':
            widget.existing?.description ?? 'ကိုယ်တိုင်ဖန်တီးထားသော ခရီးစဉ်',
        'placeIds': [for (final place in ordered) place.id],
        'countryId': _countryId,
        'cityId': _cityId,
        // Snapshots of picked recommended places, embedded in the
        // trip unit as waypoints by JourneyStore so its stops
        // resolve offline / after restart without becoming
        // individual places.
        'places': [
          for (final place in ordered)
            if (place.isRecommendedSnapshot) place.toLocalJson(),
        ],
      });
    } finally {
      // Save did not leave the page (error / cannot pop): allow
      // trying again instead of staying stuck disabled.
      if (!popped) {
        _saveGuard.reset();
        if (mounted) setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final places = _places;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'ကိုယ်ပိုင်ခရီးစဉ်' : 'ခရီးစဉ်ပြင်ဆင်ရန်',
        ),
        actions: [
          TextButton(
            onPressed: _saveGuard.isSaving ? null : _save,
            child: const Text('သိမ်းမည်'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'ခရီးစဉ်အမည် *',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: SearchableSelectBox(
                    key: ValueKey('country-$_countryId-${_countries.length}'),
                    label: 'နိုင်ငံ',
                    icon: Icons.public_outlined,
                    value: _countries.any(
                          (country) => country.id == _countryId,
                        )
                        ? _countryId
                        : '',
                    options: [
                      for (final country in _countries)
                        SearchableSelectOption(
                          value: country.id,
                          label:
                              AppSettings.instance.localeCode == 'en' &&
                                  country.engName.isNotEmpty
                              ? country.engName
                              : country.displayName,
                          searchText:
                              '${country.mmName} ${country.engName}',
                        ),
                    ],
                    onChanged: _pickCountry,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SearchableSelectBox(
                    key: ValueKey('city-$_countryId-$_cityId-${_cities.length}'),
                    label: 'မြို့',
                    icon: Icons.location_city_outlined,
                    value:
                        _cityId.isEmpty ||
                            _cities.any((city) => city.id == _cityId)
                        ? _cityId
                        : '',
                    options: [
                      const SearchableSelectOption(
                        value: '',
                        label: 'မြို့အားလုံး',
                        searchText: 'all cities မြို့အားလုံး',
                      ),
                      for (final city in _cities)
                        SearchableSelectOption(
                          value: city.id,
                          label: _cityName(city),
                          searchText: '${city.mmName} ${city.engName}',
                        ),
                    ],
                    onChanged: (cityId) => setState(() {
                      _userPickedCountryCity = true;
                      _cityId = cityId;
                    }),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _query,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'နေရာရှာရန်',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _openMapPicker,
                  tooltip: 'မြေပုံပေါ်မှာ ရွေးရန်',
                  icon: const Icon(Icons.location_on),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('ရွေးထားသောနေရာ ${_selected.length} ခု'),
            ),
          ),
          if (_loadingRecommended)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: LinearProgressIndicator(),
            )
          else if (_needsLogin)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('အကြံပြုနေရာများ ကြည့်ရန် login ဝင်ပါ။'),
              ),
            ),
          Expanded(
            child: ListView.builder(
              itemCount: places.length,
              itemBuilder: (context, index) {
                final place = places[index];
                return GestureDetector(
                  onLongPress: () => _showPlaceDrawer(place),
                  child: CheckboxListTile(
                  value: _selected.contains(place.id),
                  secondary: Icon(place.kind.icon, color: place.kind.color),
                  title: Text(place.mmName),
                  subtitle: Text(
                    [
                      if (place.isRecommendedSnapshot) 'အကြံပြု',
                      place.kind.label,
                      if (place.engName.isNotEmpty) place.engName,
                    ].join('  •  '),
                  ),
                    onChanged: (checked) =>
                        _togglePlace(place.id, checked == true),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: _saveGuard.isSaving ? null : _save,
            child: _saveGuard.isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text('သိမ်းမည်  (${_selected.length} နေရာ)'),
          ),
        ),
      ),
    );
  }
}

/// Full-screen map picker: every recommended location in the whole
/// country plus the user's own added locations, each shown as a
/// name label pin. Tapping a label/pin selects or deselects it;
/// the route is drawn from the current location through the
/// selected places nearest-first (nearest to current first, then
/// nearest-neighbour), numbered in visit order. Done returns the
/// selected ids in that nearest-first order.
class _TripPlaceMapPickerPage extends StatefulWidget {
  const _TripPlaceMapPickerPage({
    required this.places,
    required this.selected,
    required this.center,
    required this.nameOf,
  });
  final List<Pagoda> places;
  final Set<String> selected;
  final LatLng center;
  final String Function(Pagoda) nameOf;

  @override
  State<_TripPlaceMapPickerPage> createState() =>
      _TripPlaceMapPickerPageState();
}

class _TripPlaceMapPickerPageState extends State<_TripPlaceMapPickerPage> {
  final _mapController = MapController();
  bool _satellite = false;
  double _rotation = 0;
  bool _locating = false;
  late final _selected = {...widget.selected};
  LatLng? _current = TripSession.here;
  List<LatLng> _routePoints = const [];
  double? _routeKm;
  bool _routing = false;
  int _routeSeq = 0;

  List<Pagoda> get _selectedPlaces => [
    for (final place in widget.places)
      if (_selected.contains(place.id)) place,
  ];

  /// Selected places in visit order: nearest to the current
  /// location first, then nearest-neighbour between stops.
  List<Pagoda> get _orderedSelected {
    final places = _selectedPlaces;
    final orderedPoints = MapDirection.orderNearestFirst(
      [for (final place in places) place.point!],
      current: _current,
    );
    final byPoint = <LatLng, List<Pagoda>>{};
    for (final place in places) {
      byPoint.putIfAbsent(place.point!, () => []).add(place);
    }
    return [
      for (final point in orderedPoints)
        if (byPoint[point]!.isNotEmpty) byPoint[point]!.removeAt(0),
    ];
  }

  @override
  void initState() {
    super.initState();
    unawaited(_refreshRoute());
  }

  Future<void> _goToMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final current = await const LocationService().current();
      if (!mounted) return;
      setState(() => _current = current);
      _mapController.move(current, 13);
      unawaited(_refreshRoute());
    } catch (_) {
      // GPS denied/off: stay on the country view.
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Long-press a pin: photo drawer (tap still selects/deselects).
  Future<void> _showPlaceDrawer(Pagoda place) async {
    final selected = _selected.contains(place.id);
    final action = await showPlaceGallerySheet(
      context,
      title: widget.nameOf(place),
      subtitle: place.kind.label,
      snippet: place.description ?? '',
      photos: place.galleryPhotos,
      primaryLabel: selected
          ? context.l10n.removeFromTrip
          : context.l10n.addToTrip,
      primaryIcon: selected
          ? Icons.remove_circle_outline
          : Icons.add_circle_outline,
    );
    if (!mounted || action != PlaceGalleryAction.primary) return;
    _toggle(place);
  }

  void _toggle(Pagoda place) {
    setState(() {
      if (!_selected.remove(place.id)) _selected.add(place.id);
    });
    unawaited(_refreshRoute());
  }

  /// Draw the route current location -> nearest selected -> next
  /// nearest ... Road route via OSRM, straight lines as the
  /// immediate/offline fallback (same as the map screen).
  Future<void> _refreshRoute() async {
    final seq = ++_routeSeq;
    if (_current == null) {
      final current = await const LocationService().currentOrNull();
      if (!mounted || seq != _routeSeq) return;
      if (current != null) {
        TripSession.here = current;
        setState(() => _current = current);
      }
    }
    if (!mounted || seq != _routeSeq) return;
    final waypoints = <LatLng>[
      ?_current,
      for (final place in _orderedSelected) place.point!,
    ];
    if (waypoints.length < 2) {
      setState(() {
        _routePoints = const [];
        _routeKm = null;
        _routing = false;
      });
      return;
    }
    setState(() {
      _routePoints = waypoints;
      _routeKm = MapDirection.straightDistanceKm(waypoints);
      _routing = true;
    });
    try {
      final response = await http
          .get(
            MapDirection.osrmUri(waypoints),
            headers: const {
              'User-Agent': 'com.baganpilgrimage.bagan_pilgrimage',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted || seq != _routeSeq) return;
      if (response.statusCode != 200) {
        throw Exception('route unavailable');
      }
      final parsed = OsrmRoute.parse(response.body);
      setState(() {
        _routePoints = parsed.points;
        _routeKm = parsed.distanceKm;
        _routing = false;
      });
    } catch (_) {
      if (!mounted || seq != _routeSeq) return;
      setState(() => _routing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ordered = _orderedSelected;
    final orderById = {
      for (final (index, place) in ordered.indexed) place.id: index + 1,
    };
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.pickPlaceOnMapTitle)),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _current ?? widget.center,
              // Whole-country view: every recommended/own label is
              // on the map; zoom in to tap crowded labels.
              initialZoom: 7,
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
              if (_routePoints.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 9,
                      color: Colors.white,
                    ),
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 6,
                      color: const Color(0xFF1A73E8),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  // Name label for every place; tap label/pin to
                  // select or deselect.
                  for (final place in widget.places)
                    Marker(
                      point: place.point!,
                      width: 112,
                      height: 24,
                      alignment: Alignment.center,
                      rotate: true,
                      child: PagodaMapPin(
                        name: widget.nameOf(place),
                        icon: _selected.contains(place.id)
                            ? Icons.check_circle
                            : place.isCustom
                            ? Icons.person_pin_circle
                            : place.kind.icon,
                        color: _selected.contains(place.id)
                            ? scheme.primary
                            : place.kind.color,
                        onTap: () => _toggle(place),
                        onLongPress: () => _showPlaceDrawer(place),
                      ),
                    ),
                  // Visit-order numbers, nearest to current first.
                  for (final place in ordered)
                    Marker(
                      point: place.point!,
                      width: 30,
                      height: 30,
                      alignment: const Alignment(1.4, -1.4),
                      child: GestureDetector(
                        onTap: () => _toggle(place),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A73E8),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${orderById[place.id]}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_current != null)
                    Marker(
                      point: _current!,
                      width: 28,
                      height: 28,
                      child: const Icon(
                        Icons.my_location,
                        color: Color(0xFF1A73E8),
                        size: 24,
                      ),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: MapAttribution(satellite: _satellite),
          ),
          Positioned(
            right: 12,
            top: 12,
            child: MapControlsColumn(
              satellite: _satellite,
              heroPrefix: 'custom-trip-picker',
              rotation: _rotation,
              locating: _locating,
              onSatelliteToggle: () {
                final next = !_satellite;
                setState(() => _satellite = next);
                MapBasemap.clampZoom(_mapController, satellite: next);
              },
              onCompass: () {
                _mapController.rotate(0);
                setState(() => _rotation = 0);
              },
              onMyLocation: _goToMyLocation,
            ),
          ),
          if (_selected.isNotEmpty)
            Positioned(
              left: 12,
              right: 64,
              bottom: 12,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Text(
                    [
                      'ရွေးထားသော ${_selected.length} နေရာ',
                      if (_routeKm != null)
                        '${_routeKm!.toStringAsFixed(1)} km',
                      if (_routing) 'လမ်းကြောင်း ရှာနေသည်…',
                    ].join('  •  '),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: () => Navigator.of(
              context,
            ).pop({for (final place in ordered) place.id}),
            child: Text('ပြီးပြီ  (${_selected.length} နေရာ)'),
          ),
        ),
      ),
    );
  }
}
