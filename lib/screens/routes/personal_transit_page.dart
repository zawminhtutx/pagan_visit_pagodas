import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/personal_transit.dart';
import 'package:bagan_pilgrimage/services/local_db.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';

/// The user's own transit lines for one city, stored only in the
/// per-account local database. Admin lines from the server are shown
/// on the YBS/transit maps for everyone; these personal lines are
/// visible only to their owner and work fully offline.
class PersonalTransitPage extends StatefulWidget {
  const PersonalTransitPage({
    super.key,
    required this.cityId,
    required this.cityName,
    required this.center,
  });

  final String cityId;
  final String cityName;
  final LatLng center;

  @override
  State<PersonalTransitPage> createState() => _PersonalTransitPageState();
}

class _PersonalTransitPageState extends State<PersonalTransitPage> {
  late Future<List<PersonalTransitLine>> _lines = LocalDb.instance
      .personalTransitLines(widget.cityId);

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';

  void _reload() {
    setState(() {
      _lines = LocalDb.instance.personalTransitLines(widget.cityId);
    });
  }

  Future<void> _edit([PersonalTransitLine? line]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _PersonalTransitEditPage(
          cityId: widget.cityId,
          center: widget.center,
          line: line,
        ),
      ),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _delete(PersonalTransitLine line) async {
    final isMy = _isMy;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isMy ? 'ဖျက်မှာလား?' : 'Delete this line?'),
        content: Text(line.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await LocalDb.instance.deletePersonalTransitLine(line.id);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final isMy = _isMy;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isMy
              ? '${widget.cityName} ကိုယ်ပိုင် ယဉ်လိုင်းများ'
              : '${widget.cityName} my lines',
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: Text(isMy ? 'လိုင်း ထည့်မည်' : 'Add line'),
      ),
      body: FutureBuilder<List<PersonalTransitLine>>(
        future: _lines,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final lines = snapshot.data ?? const [];
          if (lines.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  isMy
                      ? 'ကိုယ်ပိုင် ယဉ်လိုင်း မရှိသေးပါ။\n'
                            'ထည့်ထားတဲ့ လိုင်းတွေကို ကိုယ်တစ်ယောက်ထဲပဲ မြင်ရပြီး '
                            'internet မလိုဘဲ သုံးလို့ရတယ်။'
                      : 'No personal lines yet.\n'
                            'Lines you add are visible only to you and '
                            'work offline.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: lines.length,
            itemBuilder: (context, index) {
              final line = lines[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Brand.terracotta,
                    foregroundColor: Brand.cream,
                    child: Icon(
                      line.mode == 'train' || line.mode == 'metro'
                          ? Icons.train
                          : line.mode == 'ferry'
                          ? Icons.directions_ferry
                          : Icons.directions_bus,
                    ),
                  ),
                  title: Text(line.name),
                  subtitle: Text(
                    '${line.from} → ${line.to}\n'
                    '${isMy ? 'မှတ်တိုင်' : 'Stops'} ${line.stops.length}',
                  ),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') _edit(line);
                      if (value == 'delete') _delete(line);
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(isMy ? 'ပြင်မည်' : 'Edit'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(isMy ? 'ဖျက်မည်' : 'Delete'),
                      ),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => _PersonalTransitDetailPage(
                        line: line,
                        center: widget.center,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _PersonalTransitDetailPage extends StatelessWidget {
  const _PersonalTransitDetailPage({required this.line, required this.center});

  final PersonalTransitLine line;
  final LatLng center;

  @override
  Widget build(BuildContext context) {
    final isMy = Localizations.localeOf(context).languageCode == 'my';
    final mapCenter = line.stops.isEmpty ? center : line.stops.first.point;
    return Scaffold(
      appBar: AppBar(title: Text(line.name)),
      body: Column(
        children: [
          SizedBox(
            height: 320,
            child: FlutterMap(
              options: MapOptions(initialCenter: mapCenter, initialZoom: 12),
              children: [
                MapBasemap.layer(satellite: false),
                if (line.line.length > 1)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: line.line,
                        strokeWidth: 5,
                        color: Brand.terracotta,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    for (final stop in line.stops)
                      Marker(
                        point: stop.point,
                        width: 28,
                        height: 28,
                        child: const Icon(
                          Icons.location_on,
                          color: Brand.terracotta,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: line.stops.length,
              itemBuilder: (context, index) {
                final stop = line.stops[index];
                return ListTile(
                  leading: CircleAvatar(child: Text('${index + 1}')),
                  title: Text(stop.name),
                  subtitle: Text(
                    '${stop.latitude.toStringAsFixed(5)}, '
                    '${stop.longitude.toStringAsFixed(5)}',
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              isMy
                  ? 'ကိုယ်ပိုင် လိုင်း — ကိုယ်တစ်ယောက်ထဲပဲ မြင်ရတယ်။'
                  : 'Personal line — visible only to you.',
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonalTransitEditPage extends StatefulWidget {
  const _PersonalTransitEditPage({
    required this.cityId,
    required this.center,
    this.line,
  });

  final String cityId;
  final LatLng center;
  final PersonalTransitLine? line;

  @override
  State<_PersonalTransitEditPage> createState() =>
      _PersonalTransitEditPageState();
}

class _StopRow {
  _StopRow([PersonalTransitStop? stop])
    : name = TextEditingController(text: stop?.name ?? ''),
      latitude = TextEditingController(
        text: stop == null ? '' : '${stop.latitude}',
      ),
      longitude = TextEditingController(
        text: stop == null ? '' : '${stop.longitude}',
      );

  final TextEditingController name;
  final TextEditingController latitude;
  final TextEditingController longitude;

  bool get isEmpty =>
      name.text.trim().isEmpty &&
      latitude.text.trim().isEmpty &&
      longitude.text.trim().isEmpty;

  void dispose() {
    name.dispose();
    latitude.dispose();
    longitude.dispose();
  }
}

class _PersonalTransitEditPageState extends State<_PersonalTransitEditPage> {
  late final _name = TextEditingController(text: widget.line?.name ?? '');
  // One row per stop: name | latitude | longitude | '+' (add next stop).
  late final List<_StopRow> _stopRows = widget.line == null
      ? [_StopRow(), _StopRow()]
      : [for (final stop in widget.line!.stops) _StopRow(stop)];
  late String _mode = widget.line?.mode ?? 'bus';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    for (final row in _stopRows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addStopAfter(int index) {
    setState(() => _stopRows.insert(index + 1, _StopRow()));
  }

  String get _stopsText => [
    for (final row in _stopRows)
      if (!row.isEmpty)
        '${row.name.text.trim()}, ${row.latitude.text.trim()}, '
            '${row.longitude.text.trim()}',
  ].join('\n');

  Future<void> _save() async {
    final isMy = Localizations.localeOf(context).languageCode == 'my';
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(
        () => _error = isMy ? 'လိုင်းအမည် ထည့်ပါ။' : 'Enter a line name.',
      );
      return;
    }
    final List<PersonalTransitStop> stops;
    try {
      stops = parsePersonalStopsText(_stopsText);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
      return;
    }
    if (stops.length < 2) {
      setState(
        () => _error = isMy
            ? 'မှတ်တိုင် အနည်းဆုံး ၂ ခု ထည့်ပါ။'
            : 'Add at least 2 stops.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    await LocalDb.instance.savePersonalTransitLine(
      PersonalTransitLine(
        id:
            widget.line?.id ??
            'personal-${DateTime.now().microsecondsSinceEpoch}',
        cityId: widget.cityId,
        name: name,
        mode: _mode,
        colorValue: widget.line?.colorValue,
        stops: stops,
      ),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isMy = Localizations.localeOf(context).languageCode == 'my';
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.line == null
              ? (isMy ? 'ကိုယ်ပိုင် လိုင်း ထည့်မည်' : 'Add personal line')
              : (isMy ? 'ကိုယ်ပိုင် လိုင်း ပြင်မည်' : 'Edit personal line'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: isMy ? 'လိုင်းအမည် / နံပါတ်' : 'Line name / number',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _mode,
            decoration: InputDecoration(
              labelText: isMy ? 'အမျိုးအစား' : 'Mode',
              border: const OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'bus', child: Text('Bus')),
              DropdownMenuItem(value: 'train', child: Text('Train')),
              DropdownMenuItem(value: 'metro', child: Text('Metro')),
              DropdownMenuItem(value: 'tram', child: Text('Tram')),
              DropdownMenuItem(value: 'ferry', child: Text('Ferry')),
            ],
            onChanged: (value) => setState(() => _mode = value ?? 'bus'),
          ),
          const SizedBox(height: 16),
          Text(
            isMy ? 'မှတ်တိုင်များ' : 'Stops',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _stopRows.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Name gets the widest box; latitude/longitude are
                // shorter numbers, so their boxes are narrower.
                Expanded(
                  flex: 4,
                  child: TextField(
                    controller: _stopRows[i].name,
                    decoration: InputDecoration(
                      labelText: isMy ? 'အမည်' : 'Name',
                      hintText: i == 0 ? 'Sule' : null,
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _stopRows[i].latitude,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Latitude',
                      hintText: i == 0 ? '16.7740' : null,
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _stopRows[i].longitude,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Longitude',
                      hintText: i == 0 ? '96.1580' : null,
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 44,
                  height: 48,
                  child: FilledButton(
                    onPressed: () => _addStopAfter(i),
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: Brand.terracotta,
                      foregroundColor: Brand.cream,
                    ),
                    child: const Icon(Icons.add),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save),
            label: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
