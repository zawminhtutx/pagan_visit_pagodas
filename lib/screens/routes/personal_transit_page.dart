import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/personal_transit.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/local_db.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';

/// The user's own transit lines for one city, stored in the
/// per-account local database and usable offline. When online the
/// owner can post/share a line to friends or public; the Shared tab
/// lists lines other users shared in this city, which can be viewed
/// and saved as a local copy. Admin lines from the server are shown
/// on the YBS/transit maps for everyone.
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
  Future<List<SharedTransitLine>>? _shared;
  int _tab = 0; // 0 = my lines, 1 = shared lines
  bool _busy = false;

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';

  void _reload() {
    setState(() {
      _lines = LocalDb.instance.personalTransitLines(widget.cityId);
    });
  }

  void _reloadShared() {
    setState(() {
      _shared = ApiClient.instance.sharedTransitLines(cityId: widget.cityId);
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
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

  /// Post/share to friends or public (online + login), change the
  /// audience, re-share after editing, or withdraw the share.
  Future<void> _share(PersonalTransitLine line) async {
    final isMy = _isMy;
    if (!ApiClient.instance.isLoggedIn) {
      _snack(
        isMy
            ? 'မျှဝေဖို့ အကောင့်ဝင်ပြီး internet လိုပါတယ်။'
            : 'Log in and connect to the internet to share.',
      );
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                isMy ? '“${line.name}” မျှဝေမည်' : 'Share “${line.name}”',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text(
                isMy
                    ? 'internet မိမှ တင်လို့ရမယ်။ သူတို့ ကြည့်ပြီး '
                          'ကိုယ်ပိုင်လိုင်းအဖြစ် သိမ်းသုံးလို့ရမယ်။'
                    : 'Posted online. Others can view it and save '
                          'a copy to use.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.people),
              title: Text(isMy ? 'သူငယ်ချင်းများသို့' : 'Friends'),
              trailing: line.sharedVisibility == 'FRIENDS'
                  ? const Icon(Icons.check, color: Brand.terracotta)
                  : null,
              onTap: () => Navigator.pop(context, 'FRIENDS'),
            ),
            ListTile(
              leading: const Icon(Icons.public),
              title: Text(
                isMy ? 'အများပြည်သူ (အကောင့်ဝင်ထားသူအားလုံး)' : 'Public',
              ),
              trailing: line.sharedVisibility == 'PUBLIC'
                  ? const Icon(Icons.check, color: Brand.terracotta)
                  : null,
              onTap: () => Navigator.pop(context, 'PUBLIC'),
            ),
            if (line.isShared)
              ListTile(
                leading: const Icon(Icons.visibility_off),
                title: Text(isMy ? 'မျှဝေမှု ပြန်ရုပ်မည်' : 'Stop sharing'),
                onTap: () => Navigator.pop(context, 'PRIVATE'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    setState(() => _busy = true);
    try {
      if (choice == 'PRIVATE') {
        await ApiClient.instance.unshareTransitLine(line.sharedId);
        await LocalDb.instance.savePersonalTransitLine(
          line.copyWith(clearShared: true),
        );
        _snack(isMy ? 'မျှဝေမှု ပြန်ရုပ်ပြီးပြီ။' : 'Sharing stopped.');
      } else {
        final shared = await ApiClient.instance.publishSharedTransitLine(
          line,
          choice,
        );
        await LocalDb.instance.savePersonalTransitLine(
          line.copyWith(
            sharedId: shared.id,
            sharedVisibility: shared.visibility,
            sharedDirty: false,
          ),
        );
        _snack(
          isMy
              ? (choice == 'FRIENDS'
                    ? 'သူငယ်ချင်းများသို့ မျှဝေပြီးပြီ။'
                    : 'အများပြည်သူသို့ မျှဝေပြီးပြီ။')
              : 'Shared.',
        );
      }
      _reload();
      if (_shared != null) _reloadShared();
    } on ApiException catch (error) {
      _snack(error.message);
    } catch (_) {
      _snack(
        isMy
            ? 'မျှဝေလို့ မရသေးပါ။ internet စစ်ပြီး ပြန်ကြိုးစားပါ။'
            : 'Could not share. Check your connection and retry.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(PersonalTransitLine line) async {
    final isMy = _isMy;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isMy ? 'ဖျက်မှာလား?' : 'Delete this line?'),
        content: Text(
          line.isShared
              ? (isMy
                    ? '${line.name}\nမျှဝေထားတဲ့ server copy ပါ ဖျက်မယ်။'
                    : '${line.name}\nThe shared server copy is deleted too.')
              : line.name,
        ),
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
    if (line.isShared) {
      try {
        await ApiClient.instance.deleteSharedTransitLine(line.sharedId);
      } on ApiException catch (error) {
        _snack(error.message);
        return;
      }
    }
    await LocalDb.instance.deletePersonalTransitLine(line.id);
    if (mounted) {
      _reload();
      if (_shared != null) _reloadShared();
    }
  }

  /// Save someone else's shared line as an editable local copy.
  Future<void> _saveCopy(SharedTransitLine shared) async {
    final isMy = _isMy;
    final mine = await LocalDb.instance.personalTransitLines(widget.cityId);
    if (mine.any((line) => line.copiedFromId == shared.id)) {
      _snack(
        isMy ? 'သိမ်းပြီးသား လိုင်းပါ။' : 'Already saved to your lines.',
      );
      return;
    }
    await LocalDb.instance.savePersonalTransitLine(shared.toPersonalCopy());
    _reload();
    _snack(
      isMy
          ? 'ကိုယ်ပိုင် လိုင်းများထဲ သိမ်းပြီးပြီ။'
          : 'Saved to your lines.',
    );
  }

  IconData _modeIcon(String mode) =>
      mode == 'train' || mode == 'metro'
      ? Icons.train
      : mode == 'ferry'
      ? Icons.directions_ferry
      : Icons.directions_bus;

  String _sharedStatus(PersonalTransitLine line, bool isMy) {
    if (!line.isShared) {
      return line.copiedFromName.isEmpty
          ? ''
          : (isMy
                ? '\n${line.copiedFromName} မျှဝေထားတာကို သိမ်းထားတာ'
                : '\nSaved from ${line.copiedFromName}');
    }
    final audience = line.sharedVisibility == 'FRIENDS'
        ? (isMy ? 'သူငယ်ချင်းများသို့ မျှဝေထားတယ်' : 'Shared with friends')
        : (isMy ? 'အများပြည်သူသို့ မျှဝေထားတယ်' : 'Shared publicly');
    final dirty = line.sharedDirty
        ? (isMy ? ' • ပြင်ထားတာ ပြန်မျှဝေရန်' : ' • edited, re-share to update')
        : '';
    return '\n$audience$dirty';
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
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              onPressed: _busy ? null : () => _edit(),
              icon: const Icon(Icons.add),
              label: Text(isMy ? 'လိုင်း ထည့်မည်' : 'Add line'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 0,
                  icon: const Icon(Icons.directions_bus),
                  label: Text(isMy ? 'ကိုယ်ပိုင်' : 'My lines'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: const Icon(Icons.share),
                  label: Text(isMy ? 'မျှဝေထားသောလိုင်းများ' : 'Shared'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (values) {
                setState(() => _tab = values.first);
                if (_tab == 1 && _shared == null) _reloadShared();
              },
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(child: _tab == 0 ? _myLines(isMy) : _sharedLines(isMy)),
        ],
      ),
    );
  }

  Widget _myLines(bool isMy) {
    return FutureBuilder<List<PersonalTransitLine>>(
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
                          'ထည့်ထားတဲ့ လိုင်းတွေကို internet မလိုဘဲ သုံးလို့ရပြီး '
                          'internet မိတဲ့အခါ သူငယ်ချင်း/public သို့ '
                          'မျှဝေလို့ရတယ်။'
                    : 'No personal lines yet.\n'
                          'Lines you add work offline and can be shared '
                          'to friends or public when online.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          itemCount: lines.length,
          itemBuilder: (context, index) {
            final line = lines[index];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Brand.terracotta,
                  foregroundColor: Brand.cream,
                  child: Icon(_modeIcon(line.mode)),
                ),
                title: Text(line.name),
                subtitle: Text(
                  '${line.from} → ${line.to}\n'
                  '${isMy ? 'မှတ်တိုင်' : 'Stops'} ${line.stops.length}'
                  '${_sharedStatus(line, isMy)}',
                ),
                isThreeLine: true,
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'share') _share(line);
                    if (value == 'edit') _edit(line);
                    if (value == 'delete') _delete(line);
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'share',
                      child: Text(
                        line.isShared
                            ? (isMy ? 'မျှဝေမှု ပြင်မည်' : 'Sharing')
                            : (isMy ? 'မျှဝေမည်' : 'Share'),
                      ),
                    ),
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
                    builder: (_) => _TransitLineDetailPage(
                      name: line.name,
                      stops: line.stops,
                      center: widget.center,
                      footer: line.isShared
                          ? _sharedStatus(line, isMy).trim()
                          : (isMy
                                ? 'ကိုယ်ပိုင် လိုင်း — မမျှဝေရသေးပါ။'
                                : 'Personal line — not shared yet.'),
                      actionLabel: isMy ? 'မျှဝေမည်' : 'Share',
                      onAction: () => _share(line),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sharedLines(bool isMy) {
    if (!ApiClient.instance.isLoggedIn) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            isMy
                ? 'မျှဝေထားသော လိုင်းတွေ ကြည့်ဖို့ အကောင့်ဝင်ပါ။'
                : 'Log in to see shared lines.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return FutureBuilder<List<SharedTransitLine>>(
      future: _shared,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    error is ApiException
                        ? error.message
                        : (isMy
                              ? 'မျှဝေထားသော လိုင်းတွေ ယူလို့ မရသေးပါ။'
                              : 'Could not load shared lines.'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _reloadShared,
                    child: Text(isMy ? 'ပြန်ကြိုးစားမည်' : 'Retry'),
                  ),
                ],
              ),
            ),
          );
        }
        final lines = snapshot.data ?? const [];
        if (lines.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                isMy
                    ? 'ဒီမြို့မှာ မျှဝေထားသော လိုင်း မရှိသေးပါ။'
                    : 'No shared lines in this city yet.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reloadShared(),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            itemCount: lines.length,
            itemBuilder: (context, index) {
              final line = lines[index];
              final audience = line.visibility == 'FRIENDS'
                  ? (isMy ? 'သူငယ်ချင်း' : 'Friends')
                  : (isMy ? 'အများပြည်သူ' : 'Public');
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Brand.terracotta,
                    foregroundColor: Brand.cream,
                    child: Icon(_modeIcon(line.mode)),
                  ),
                  title: Text(line.name),
                  subtitle: Text(
                    '${line.from} → ${line.to}\n'
                    '${isMy ? 'မှတ်တိုင်' : 'Stops'} ${line.stops.length} • '
                    '${line.authorName} • $audience',
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(Icons.bookmark_add_outlined),
                    tooltip: isMy ? 'သိမ်းမည်' : 'Save copy',
                    onPressed: () => _saveCopy(line),
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => _TransitLineDetailPage(
                        name: line.name,
                        stops: line.stops,
                        center: widget.center,
                        footer: isMy
                            ? '${line.authorName} မျှဝေထားတာ • $audience'
                            : 'Shared by ${line.authorName} • $audience',
                        actionLabel: isMy ? 'ကိုယ်ပိုင်ထဲ သိမ်းမည်' : 'Save copy',
                        onAction: () => _saveCopy(line),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _TransitLineDetailPage extends StatefulWidget {
  const _TransitLineDetailPage({
    required this.name,
    required this.stops,
    required this.center,
    required this.footer,
    this.actionLabel,
    this.onAction,
  });

  final String name;
  final List<PersonalTransitStop> stops;
  final LatLng center;
  final String footer;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<_TransitLineDetailPage> createState() =>
      _TransitLineDetailPageState();
}

class _TransitLineDetailPageState extends State<_TransitLineDetailPage> {
  final _mapController = MapController();
  bool _satellite = false;
  double _rotation = 0;
  bool _locating = false;

  Future<void> _goToMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final current = await const LocationService().current();
      if (!mounted) return;
      _mapController.move(current, 15);
    } catch (_) {
      // GPS denied/off: stay on the line.
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stops = widget.stops;
    final mapCenter = stops.isEmpty ? widget.center : stops.first.point;
    final points = [for (final stop in stops) stop.point];
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: Column(
        children: [
          SizedBox(
            height: 320,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: mapCenter,
                    initialZoom: 12,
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
                if (points.length > 1)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: points,
                        strokeWidth: 5,
                        color: Brand.terracotta,
                      ),
                    ],
                  ),
                    MarkerLayer(
                      markers: [
                        for (final stop in stops)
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
                Positioned(
                  right: 12,
                  top: 12,
                  child: MapControlsColumn(
                    satellite: _satellite,
                    heroPrefix: 'personal-transit',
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
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: MapAttribution(satellite: _satellite),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: stops.length,
              itemBuilder: (context, index) {
                final stop = stops[index];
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
            child: Row(
              children: [
                Expanded(child: Text(widget.footer)),
                if (widget.actionLabel != null && widget.onAction != null)
                  FilledButton.icon(
                    onPressed: widget.onAction,
                    icon: const Icon(Icons.share),
                    label: Text(widget.actionLabel!),
                  ),
              ],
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
  // One row per stop: name | latitude | longitude | '-' | '+'.
  // '-' asks before deleting the stop; '+' adds the next stop.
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

  /// '-' beside '+': ask first (ဖျက်မှာလား) and only delete the
  /// stop when the user confirms. Cancelling keeps the row as-is.
  Future<void> _confirmRemoveStop(int index) async {
    final isMy = Localizations.localeOf(context).languageCode == 'my';
    final row = _stopRows[index];
    final name = row.name.text.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isMy ? 'ဖျက်မှာလား?' : 'Delete this stop?'),
        content: Text(
          isMy
              ? (name.isEmpty
                    ? 'ဒီမှတ်တိုင်ကို ဖျက်မှာလား?'
                    : '“$name” မှတ်တိုင်ကို ဖျက်မှာလား?')
              : (name.isEmpty
                    ? 'Delete this stop?'
                    : 'Delete the “$name” stop?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(isMy ? 'မဖျက်ပါ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Brand.terracotta,
              foregroundColor: Brand.cream,
            ),
            child: Text(isMy ? 'ဖျက်မည်' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      final removed = _stopRows.removeAt(index);
      removed.dispose();
      // Keep one blank row so the form stays usable.
      if (_stopRows.isEmpty) _stopRows.add(_StopRow());
    });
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
    final previous = widget.line;
    await LocalDb.instance.savePersonalTransitLine(
      PersonalTransitLine(
        id:
            previous?.id ??
            'personal-${DateTime.now().microsecondsSinceEpoch}',
        cityId: widget.cityId,
        name: name,
        mode: _mode,
        colorValue: previous?.colorValue,
        stops: stops,
        sharedId: previous?.sharedId ?? '',
        sharedVisibility: previous?.sharedVisibility ?? '',
        // Editing a shared line updates only the local copy until the
        // owner re-shares; flag it so the list can say so.
        sharedDirty:
            (previous?.sharedDirty ?? false) ||
            (previous?.isShared == true &&
                (previous!.name != name ||
                    previous.mode != _mode ||
                    personalStopsToText(previous.stops) !=
                        personalStopsToText(stops))),
        copiedFromId: previous?.copiedFromId ?? '',
        copiedFromName: previous?.copiedFromName ?? '',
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
                  width: 40,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => _confirmRemoveStop(i),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: Brand.terracotta,
                      side: const BorderSide(color: Brand.terracotta),
                    ),
                    child: const Icon(Icons.remove),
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
