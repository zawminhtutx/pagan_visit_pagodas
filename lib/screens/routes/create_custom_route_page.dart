import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/pagoda_map_pin.dart';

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
  Map<String, RecommendedCity> _citiesById = const {};
  bool _loadingRecommended = false;
  bool _needsLogin = false;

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
    _loadRecommended();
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

  List<Pagoda> get _allPlaces => tripPickerPlaces(
    catalog: widget.data.places,
    extra: widget.extraPlaces,
    recommended: _recommended,
    cityId: TripSession.hasCity ? TripSession.city.id : '',
    countryId: TripSession.hasCity
        ? TripSession.city.countryId
        : AppSettings.instance.selectedCountryId,
    isMy: AppSettings.instance.localeCode != 'en',
    citiesById: _citiesById,
  );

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
    final byId = {for (final place in _allPlaces) place.id: place};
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

  /// Map icon beside place search: opens a map of the same picker
  /// places; tapping a pin checks/unchecks it, and Done returns the
  /// selection (tap order kept) so locations and the auto trip name
  /// update together.
  Future<void> _openMapPicker() async {
    final places = [
      for (final place in _allPlaces)
        if (place.hasLocation) place,
    ];
    final picked = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute(
        builder: (_) => _TripPlaceMapPickerPage(
          places: places,
          selected: {..._selected},
          center: TripSession.city.point,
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
    final selected = [
      for (final place in _allPlaces)
        if (_selected.contains(place.id)) place,
    ];
    final origin = await const LocationService().currentOrNull();
    final ordered = widget.data.arranged(selected, start: origin);
    if (!mounted) return;
    Navigator.of(context).pop(<String, dynamic>{
      'id': widget.existing?.id ??
          'local-route-${DateTime.now().microsecondsSinceEpoch}',
      'name': name,
      'description':
          widget.existing?.description ?? 'ကိုယ်တိုင်ဖန်တီးထားသော ခရီးစဉ်',
      'placeIds': [for (final place in ordered) place.id],
      // Snapshots of picked recommended places, embedded in the trip
      // unit as waypoints by JourneyStore so its stops resolve
      // offline / after restart without becoming individual places.
      'places': [
        for (final place in ordered)
          if (place.isRecommendedSnapshot) place.toLocalJson(),
      ],
    });
  }

  @override
  Widget build(BuildContext context) {
    final places = _places;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'ကိုယ်ပိုင်ခရီးစဉ်' : 'ခရီးစဉ်ပြင်ဆင်ရန်',
        ),
        actions: [TextButton(onPressed: _save, child: const Text('သိမ်းမည်'))],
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
                return CheckboxListTile(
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
            onPressed: _save,
            child: Text('သိမ်းမည်  (${_selected.length} နေရာ)'),
          ),
        ),
      ),
    );
  }
}

/// Full-screen map of the picker places. Tapping a pin checks or
/// unchecks that place (selected pins turn terracotta with a check);
/// Done returns the checked ids in tap order.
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
  late final _selected = {...widget.selected};

  void _toggle(Pagoda place) => setState(() {
    if (!_selected.remove(place.id)) _selected.add(place.id);
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final firstSelected = widget.places
        .where((place) => _selected.contains(place.id))
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('မြေပုံပေါ်မှာ နေရာရွေးရန်')),
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: firstSelected?.point ?? widget.center,
              initialZoom: 12,
              maxZoom: MapBasemap.maxZoomFor(false),
            ),
            children: [
              MapBasemap.layer(satellite: false),
              MarkerLayer(
                markers: [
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
                            : place.kind.icon,
                        color: _selected.contains(place.id)
                            ? scheme.primary
                            : place.kind.color,
                        onTap: () => _toggle(place),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const Positioned(
            right: 8,
            bottom: 8,
            child: MapAttribution(satellite: false),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(_selected),
            child: Text('ပြီးပြီ  (${_selected.length} နေရာ)'),
          ),
        ),
      ),
    );
  }
}
