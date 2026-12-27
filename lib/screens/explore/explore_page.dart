import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/city/city_select_page.dart';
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
        title: Text('${city.mmName} လည်ပတ်စရာ'),
        actions: [
          IconButton(
            tooltip: 'မြို့ထည့်ရန်',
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
  final _store = JourneyStore();
  final _location = const LocationService();
  bool _nearby = false;
  bool _locating = false;
  LatLng? _origin;
  String? _locationError;
  UserJourney? _journey;
  PlaceKind? _kindFilter;
  List<Pagoda> _community = const [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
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
    if (mounted) {
      setState(() {
        _journey = journey;
        _community = community;
      });
    }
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
      SnackBar(content: Text('${result['mmName']} ကို သိမ်းပြီးပါပြီ။')),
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
    final extras =
        _journey?.customPlaces.map(Pagoda.fromLocalJson).toList() ?? const [];
    final catalog = widget.data.search(widget.query);
    final custom = extras.where(_matchesQuery);
    final community = _community.where(_matchesQuery);
    final merged = Pagoda.mergeUnique([...catalog, ...custom, ...community]);
    final kind = _kindFilter;
    final filtered = kind == null
        ? merged
        : [for (final place in merged) if (place.kind == kind) place];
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
            hintText: 'နေရာအမည်ဖြင့် ရှာရန်',
            onChanged: widget.onQueryChanged,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              FilterChip(
                label: const Text('အားလုံး'),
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
                label: const Text('အနီးအနား'),
                selected: _nearby,
                onSelected: (_) => _enableNearby(),
              ),
              const Spacer(),
              Text(
                '${places.length} နေရာ',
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
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: const Text('အားလုံး'),
                  selected: _kindFilter == null,
                  onSelected: (_) {
                    setState(() => _kindFilter = null);
                    _refresh();
                  },
                ),
              ),
              for (final kind in PlaceKind.spotlight)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(kind.icon, size: 18, color: kind.color),
                    label: Text(kind.label),
                    selected: _kindFilter == kind,
                    onSelected: (_) {
                      setState(() {
                        _kindFilter = _kindFilter == kind ? null : kind;
                      });
                      _refresh();
                    },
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
                    ? '${TripSession.city.mmName} တွင် လည်ပတ်ကောင်းသော နေရာကို ထည့်ပြီး အားလုံး သို့မဟုတ် သူငယ်ချင်းများနှင့် မျှဝေပါ။ ဘုရား၊ စားသောက်ဆိုင်၊ ရှုခင်း၊ ကစားကွင်း စသဖြင့် ထည့်နိုင်သည်။'
                    : 'နေရာတစ်ခုကို ဖွင့်ပြီး မျှဝေနိုင်သည်။ မရောက်ဖူးသေးသော နေရာများကို ရှာကြည့်ပါ။',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  onPressed: _addPlace,
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('နေရာထည့်ရန်'),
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
        const SizedBox(height: 6),
        Expanded(
          child: places.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'ဤမြို့တွင် နေရာမရှိသေးပါ။ လည်ပတ်ကောင်းတဲ့ နေရာ ထည့်ပြီး အသုံးပြုသူများ သို့မဟုတ် သူငယ်ချင်းများနှင့် မျှဝေပါ။',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _addPlace,
                          icon: const Icon(Icons.add_location_alt_outlined),
                          label: const Text('နေရာထည့်ရန်'),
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
                    if (place.isShared && place.authorName.isNotEmpty)
                      place.authorName,
                    place.engName,
                    if (distance != null && distance.isNotEmpty) distance,
                  ].where((text) => text.isNotEmpty).join('  •  '),
                ),
                trailing: const Icon(Icons.chevron_right),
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
