import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/city/add_custom_city_page.dart';

class CitySelectPage extends StatefulWidget {
  const CitySelectPage({super.key});

  @override
  State<CitySelectPage> createState() => _CitySelectPageState();
}

class _CitySelectPageState extends State<CitySelectPage> {
  final _query = TextEditingController();
  final _location = const LocationService();
  LatLng? _origin;
  bool _locating = true;
  bool _loadingCities = true;

  // Country -> city picker (နိုင်ငံ ရွေး → မြို့ ရွေး). Myanmar is the
  // default and the fallback when the backend has no /countries yet.
  List<TravelCountry> _countries = const [TravelCountry.myanmar];
  String _countryId = AppSettings.instance.selectedCountryId;
  List<TripCity> _remoteCities = const [];
  bool _loadingCountries = true;

  TravelCountry get _country => _countries.firstWhere(
    (country) => country.id == _countryId,
    orElse: () => TravelCountry.myanmar,
  );

  @override
  void initState() {
    super.initState();
    _loadOrigin();
    _loadCountries();
    JourneyStore.loadApp().then((_) {
      if (mounted) setState(() => _loadingCities = false);
    });
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _loadOrigin() async {
    final origin = await _location.currentOrNull();
    if (!mounted) return;
    setState(() {
      _origin = origin;
      _locating = false;
    });
  }

  Future<void> _loadCountries() async {
    try {
      final countries = await ApiClient.instance.countries();
      if (!mounted) return;
      if (countries.isEmpty) throw StateError('No countries');
      setState(() {
        _countries = countries;
        _loadingCountries = false;
        if (!countries.any((country) => country.id == _countryId)) {
          _countryId = countries
              .firstWhere(
                (country) =>
                    country.id == TravelCountry.defaultCountryId,
                orElse: () => countries.first,
              )
              .id;
        }
      });
    } catch (_) {
      // Old backend / offline: keep the existing Myanmar city list, and
      // keep a previously selected country selectable from cached cities.
      if (!mounted) return;
      setState(() {
        _countries = [
          TravelCountry.myanmar,
          if (_countryId != TravelCountry.defaultCountryId)
            TravelCountry(
              id: _countryId,
              mmName: _countryId,
              engName: _countryId,
            ),
        ];
        _loadingCountries = false;
      });
    }
    await _loadRemoteCities();
  }

  Future<void> _loadRemoteCities() async {
    try {
      final cities = await ApiClient.instance.citiesByCountry(_countryId);
      if (!mounted) return;
      setState(() => _remoteCities = cities);
    } catch (_) {
      // Fall back to the local / cached city list for this country.
      if (mounted) setState(() => _remoteCities = const []);
    }
  }

  Future<void> _pickCountry() async {
    final picked = await showModalBottomSheet<TravelCountry>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text(
                'ခရီးသွားနိုင်ငံ ရွေးရန်',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final country in _countries)
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.public)),
                title: Text(country.displayName),
                subtitle: Text(
                  [
                    if (country.engName.isNotEmpty &&
                        country.engName != country.displayName)
                      country.engName,
                    if (country.cityCount > 0)
                      'မြို့ ${country.cityCount} မြို့',
                  ].join('  •  '),
                ),
                trailing: country.id == _countryId
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.of(context).pop(country),
              ),
          ],
        ),
      ),
    );
    if (!mounted || picked == null || picked.id == _countryId) return;
    setState(() {
      _countryId = picked.id;
      _remoteCities = const [];
    });
    await AppSettings.instance.setSelectedCountryId(picked.id);
    await _loadRemoteCities();
  }

  Future<void> _openCity(TripCity city) async {
    Navigator.of(context).pop(city);
  }

  Future<void> _addCity({TripCity? existing}) async {
    final city = await Navigator.of(context).push<TripCity>(
      MaterialPageRoute(
        builder: (_) =>
            AddCustomCityPage(existing: existing, countryId: _countryId),
      ),
    );
    if (!mounted || city == null) return;
    if (existing == null) {
      Navigator.of(context).pop(city);
      return;
    }
    setState(() {});
  }

  Future<void> _deleteCity(TripCity city) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('မြို့ဖျက်မည်'),
        content: Text('${city.mmName} နှင့် ဤမြို့ထဲက မှတ်တမ်းများကို ဖျက်မည်။'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('မလုပ်တော့ပါ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ဖျက်မည်'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await JourneyStore.removeCustomCity(city.id);
    if (TripSession.city.id == city.id) {
      TripSession.clearCity();
      await JourneyStore.clearActiveCity();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final localCities = citiesMatching(
      _query.text,
      origin: _origin,
      countryId: _countryId,
    );
    final localIds = {for (final city in localCities) city.id};
    final cities = [
      ...localCities,
      for (final city in _remoteCities)
        if (city.countryId == _countryId &&
            !localIds.contains(city.id) &&
            city.matches(_query.text))
          city,
    ];
    if (_origin != null) {
      cities.sort(
        (a, b) => LocationService.metersBetween(
          _origin!,
          a.point,
        ).compareTo(LocationService.metersBetween(_origin!, b.point)),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('ခရီးစဉ်မြို့ ရွေးရန်')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addCity(),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('မြို့ထည့်ရန်'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.public)),
                title: const Text('ခရီးသွားနိုင်ငံ'),
                subtitle: Text(
                  [
                    _country.displayName,
                    if (_country.engName.isNotEmpty &&
                        _country.engName != _country.displayName)
                      _country.engName,
                  ].join('  •  '),
                ),
                trailing: _loadingCountries
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.expand_more),
                onTap: _pickCountry,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'မြို့ရှာရန်  (ပုဂံ၊ ရန်ကုန်၊ အင်းလေး)',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'စာရင်းမှာ မပါသော မြို့ကို ကိုယ်တိုင် ထည့်၍ ဤစက်တွင် သုံးနိုင်သည်။',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
          if (_locating || _loadingCities)
            const LinearProgressIndicator()
          else if (_origin != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'လက်ရှိနေရာနှင့် အနီးဆုံးက စီထားသည်။',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          Expanded(
            child: cities.isEmpty && !_loadingCities
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'ဤနိုင်ငံတွင် မြို့ မရှိသေးပါ။\n'
                        'အောက်က “မြို့ထည့်ရန်” ဖြင့် ကိုယ်တိုင် ထည့်နိုင်သည်။',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: cities.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final city = cities[index];
                final isRemote = _remoteCities.any(
                  (remote) => remote.id == city.id,
                );
                final distance = _origin == null
                    ? null
                    : LocationService.formatDistance(
                        LocationService.metersBetween(_origin!, city.point),
                      );
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: city.available
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: Icon(
                      city.hasCatalog
                          ? Icons.temple_buddhist
                          : Icons.location_city,
                      color: city.hasCatalog
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  title: Text(city.mmName),
                  subtitle: Text(
                    [
                      city.engName,
                      if (distance != null && distance.isNotEmpty) distance,
                      if (city.hasCatalog || isRemote)
                        'အကြံပြုခရီးစဉ် ပါရှိသည်'
                      else if (city.isCustom)
                        'ကိုယ်ထည့်မြို့  •  ဤစက်တွင် သိမ်းသည်'
                      else
                        'ကိုယ်တိုင် နေရာထည့်၍ သုံးနိုင်သည်',
                    ].join('  •  '),
                  ),
                  trailing: city.isCustom && !isRemote
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'ပြင်ဆင်ရန်',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _addCity(existing: city),
                            ),
                            IconButton(
                              tooltip: 'ဖျက်ရန်',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deleteCity(city),
                            ),
                          ],
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: () => _openCity(city),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
