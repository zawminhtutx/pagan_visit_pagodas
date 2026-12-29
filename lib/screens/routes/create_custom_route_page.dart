import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';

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
  final _selected = <String>{};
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
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _selected.add(place.id);
                    } else {
                      _selected.remove(place.id);
                    }
                  }),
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
