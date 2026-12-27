import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';

class AddCustomPlacePage extends StatefulWidget {
  const AddCustomPlacePage({
    super.key,
    this.initialPoint,
    this.satellite = false,
    this.existing,
  });
  final LatLng? initialPoint;
  final bool satellite;
  final Pagoda? existing;

  @override
  State<AddCustomPlacePage> createState() => _AddCustomPlacePageState();
}

class _AddCustomPlacePageState extends State<AddCustomPlacePage> {
  LatLng get _defaultCenter => TripSession.city.point;

  final _mm = TextEditingController();
  final _en = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _history = TextEditingController();
  final _mapController = MapController();
  final _mapTreeKey = GlobalKey();
  final _location = const LocationService();
  late LatLng _point;
  bool _mapReady = false;
  bool _mapFullscreen = false;
  late bool _satellite;
  double _rotation = 0;
  late bool _locating;
  String? _locationError;
  PlaceKind _kind = PlaceKind.other;
  final _kindQuery = TextEditingController();
  PostVisibility _visibility = PostVisibility.public;
  bool _checkingDuplicates = false;

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';
  String _t(String my, String en) => _isMy ? my : en;

  @override
  void initState() {
    super.initState();
    _satellite = widget.satellite;
    final existing = widget.existing;
    if (existing != null) {
      _kind = existing.kind;
      _mm.text = existing.mmName;
      _en.text = existing.engName;
      _history.text = existing.description ?? '';
      final point = existing.point ?? widget.initialPoint ?? _defaultCenter;
      _point = point;
      _locating = false;
      _lat.text = point.latitude.toStringAsFixed(6);
      _lng.text = point.longitude.toStringAsFixed(6);
    } else if (widget.initialPoint != null) {
      _point = widget.initialPoint!;
      _locating = false;
      _lat.text = widget.initialPoint!.latitude.toStringAsFixed(6);
      _lng.text = widget.initialPoint!.longitude.toStringAsFixed(6);
    } else {
      _point = _defaultCenter;
      _locating = true;
      _fillFromGps();
    }
  }

  @override
  void dispose() {
    _mm.dispose();
    _en.dispose();
    _lat.dispose();
    _lng.dispose();
    _history.dispose();
    _kindQuery.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _fillFromGps() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final current = await _location.current();
      if (!mounted) return;
      _applyPoint(current, fillFields: true, moveMap: true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationError = error.toString().replaceFirst('Exception: ', '');
      });
      _moveMap(_point);
    }
  }

  void _applyPoint(
    LatLng point, {
    required bool fillFields,
    required bool moveMap,
  }) {
    setState(() {
      _point = point;
      _locating = false;
      _locationError = null;
      if (fillFields) {
        _lat.text = point.latitude.toStringAsFixed(6);
        _lng.text = point.longitude.toStringAsFixed(6);
      }
    });
    if (moveMap) _moveMap(point);
  }

  void _moveMap(LatLng point) {
    if (!_mapReady) return;
    _mapController.move(point, 16);
  }

  void _toggleMapFullscreen() {
    setState(() => _mapFullscreen = !_mapFullscreen);
  }

  void _resetNorth() {
    _mapController.rotate(0);
    setState(() => _rotation = 0);
  }

  void _toggleSatellite() {
    final next = !_satellite;
    setState(() => _satellite = next);
    if (_mapReady) {
      MapBasemap.clampZoom(_mapController, satellite: next);
    }
  }

  void _onCoordTyped() {
    final latitude = double.tryParse(_lat.text.trim());
    final longitude = double.tryParse(_lng.text.trim());
    if (latitude == null || longitude == null) return;
    _applyPoint(
      LatLng(latitude, longitude),
      fillFields: false,
      moveMap: true,
    );
  }

  Future<void> _save() async {
    if (_checkingDuplicates) return;
    final name = _mm.text.trim();
    final latitude = double.tryParse(_lat.text.trim());
    final longitude = double.tryParse(_lng.text.trim());
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.enterMyanmarName)));
      return;
    }
    if (latitude == null || longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.enterLatLng)),
      );
      return;
    }
    // Duplicate warning (နေရာထပ်နေနိုင်သည်, roadmap item 7): only when a
    // new place is about to be published PUBLIC/FRIENDS — the caller
    // publishes the popped result, so confirming here gates publishing.
    // A failed check never blocks saving/publishing.
    final publishing =
        widget.existing == null &&
        AppSettings.instance.isLoggedIn &&
        (_visibility.apiValue == 'PUBLIC' ||
            _visibility.apiValue == 'FRIENDS');
    if (publishing) {
      setState(() => _checkingDuplicates = true);
      var duplicates = const <PlaceDuplicate>[];
      try {
        duplicates = await ApiClient.instance.checkPlaceDuplicates(
          cityId: TripSession.city.id,
          lat: latitude,
          lng: longitude,
          name: name,
        );
      } catch (_) {
        duplicates = const [];
      }
      if (!mounted) return;
      setState(() => _checkingDuplicates = false);
      if (duplicates.isNotEmpty && !await _confirmDespiteDuplicates(duplicates)) {
        return;
      }
      if (!mounted) return;
    }
    Navigator.of(context).pop(<String, dynamic>{
      'id': widget.existing?.id ??
          'local-${DateTime.now().microsecondsSinceEpoch}',
      'kind': _kind.id,
      'mmName': name,
      'engName': _en.text.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'description': _history.text.trim(),
      'cityId': widget.existing?.cityId ?? TripSession.city.id,
      'visibility': widget.existing?.visibility ?? _visibility.apiValue,
      if (widget.existing != null) 'clientId': widget.existing!.clientId,
    });
  }


  /// Warning dialog listing possible duplicates. Returns true only when
  /// the user chooses "publish anyway"; viewing an existing place opens
  /// its detail and then shows the warning again.
  Future<bool> _confirmDespiteDuplicates(
    List<PlaceDuplicate> duplicates,
  ) async {
    while (true) {
      final choice = await showDialog<Object>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(_t('နေရာ ထပ်နေနိုင်သည်', 'Possible duplicate place')),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    'ဤနေရာနှင့် ဆင်တူသော နေရာ ရှိပြီးသား ဖြစ်နိုင်သည်။',
                    'A similar place may already exist.',
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final duplicate in duplicates)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.place_outlined),
                          title: Text(duplicate.displayName),
                          subtitle: Text(
                            [
                              if (duplicate.engName.isNotEmpty &&
                                  duplicate.engName != duplicate.displayName)
                                duplicate.engName,
                              if (duplicate
                                  .distanceLabel(isMy: _isMy)
                                  .isNotEmpty)
                                _t(
                                  '${duplicate.distanceLabel(isMy: _isMy)} အကွာ',
                                  '${duplicate.distanceLabel(isMy: _isMy)} away',
                                ),
                            ].join(' • '),
                          ),
                          trailing: Text(_t('ကြည့်မည်', 'View')),
                          onTap: () =>
                              Navigator.of(dialogContext).pop(duplicate),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('cancel'),
              child: Text(_t('မလုပ်တော့ပါ', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('publish'),
              child: Text(_t('ဒီအတိုင်း တင်မည်', 'Publish anyway')),
            ),
          ],
        ),
      );
      if (!mounted) return false;
      if (choice == 'publish') return true;
      if (choice is PlaceDuplicate) {
        await _viewExisting(choice);
        if (!mounted) return false;
        continue;
      }
      return false;
    }
  }

  Future<void> _viewExisting(PlaceDuplicate duplicate) async {
    Pagoda place;
    try {
      place = await ApiClient.instance.sharedPlaceById(duplicate.id);
    } catch (_) {
      place = Pagoda.fromSharedJson(duplicate.toSharedJson());
    }
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => PlaceDetailPage(place: place)));
  }

  Widget _placeMap() {
    return KeyedSubtree(
      key: _mapTreeKey,
      child: Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _point,
            initialZoom: 16,
            maxZoom: MapBasemap.maxZoomFor(_satellite),
            onMapReady: () {
              _mapReady = true;
              _moveMap(_point);
            },
            onMapEvent: (event) {
              final next = event.camera.rotation;
              if ((next - _rotation).abs() > 0.2) {
                setState(() => _rotation = next);
              }
            },
            onTap: (_, point) => _applyPoint(
              point,
              fillFields: true,
              moveMap: false,
            ),
          ),
          children: [
            MapBasemap.layer(satellite: _satellite),
            MarkerLayer(
              markers: [
                Marker(
                  point: _point,
                  width: 36,
                  height: 36,
                  child: Icon(
                    _kind.icon,
                    color: _kind.color,
                    size: 32,
                  ),
                ),
              ],
            ),
          ],
        ),
        Positioned(
          right: 8,
          top: 8,
          child: Column(
            children: [
              FullscreenMapButton(
                fullscreen: _mapFullscreen,
                heroTag: 'add-place-fullscreen',
                onPressed: _toggleMapFullscreen,
              ),
              const SizedBox(height: 8),
              SatelliteToggleButton(
                satellite: _satellite,
                heroTag: 'add-place-satellite',
                onPressed: _toggleSatellite,
              ),
            ],
          ),
        ),
        Positioned(
          right: 8,
          bottom: 32,
          child: Column(
            children: [
              CompassButton(rotation: _rotation, onPressed: _resetNorth),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'add-place-gps',
                tooltip: context.l10n.currentLocation,
                onPressed: _locating ? null : _fillFromGps,
                child: _locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
            ],
          ),
        ),
        Positioned(
          left: 8,
          bottom: 8,
          child: MapAttribution(satellite: _satellite),
        ),
      ],
    ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final form = _mapFullscreen
        ? const SizedBox.shrink()
        : ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        PlaceKindPicker(
          selected: _kind,
          query: _kindQuery,
          onSelected: (kind) => setState(() => _kind = kind),
          onQueryChanged: () => setState(() {}),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _mm,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: context.l10n.myanmarNameLabel,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _en,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: context.l10n.englishNameLabel,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _lat,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onChanged: (_) => _onCoordTyped(),
          decoration: InputDecoration(
            labelText: context.l10n.latitudeLabel,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _lng,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onChanged: (_) => _onCoordTyped(),
          decoration: InputDecoration(
            labelText: context.l10n.longitudeLabel,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 220,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _placeMap(),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _locationError == null
              ? widget.initialPoint != null
                    ? context.l10n.tappedPointHint
                    : context.l10n.currentPointHint
              : _locationError!,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _history,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: context.l10n.historyAboutLabel,
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        if (widget.existing == null) ...[
          const SizedBox(height: 16),
          Text(context.l10n.shareWithWhom, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final item in PostVisibility.values)
                ChoiceChip(
                  avatar: Icon(item.icon, size: 18),
                  label: Text(item.label),
                  selected: _visibility == item,
                  onSelected: (_) => setState(() => _visibility = item),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            AppSettings.instance.isLoggedIn
                ? _visibility.hint
                : context.l10n.shareVisibilityLoggedOut,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
    return PopScope(
      canPop: !_mapFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _mapFullscreen) {
          setState(() => _mapFullscreen = false);
        }
      },
      child: Scaffold(
        appBar: _mapFullscreen
            ? null
            : AppBar(
                title: Text(
                  widget.existing == null
                      ? context.l10n.addNewPlace
                      : context.l10n.editPlace,
                ),
                actions: [
                  TextButton(
                    onPressed: _checkingDuplicates ? null : _save,
                    child: Text(context.l10n.save),
                  ),
                ],
              ),
        body: _mapFullscreen
            ? SafeArea(child: _placeMap())
            : form,
        bottomNavigationBar: _mapFullscreen
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    onPressed: _checkingDuplicates ? null : _save,
                    child: _checkingDuplicates
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(context.l10n.save),
                  ),
                ),
              ),
      ),
    );
  }
}

class PlaceKindPicker extends StatelessWidget {
  const PlaceKindPicker({
    super.key,
    required this.selected,
    required this.query,
    required this.onSelected,
    required this.onQueryChanged,
  });
  final PlaceKind selected;
  final TextEditingController query;
  final ValueChanged<PlaceKind> onSelected;
  final VoidCallback onQueryChanged;

  @override
  Widget build(BuildContext context) {
    final matches = PlaceKind.matching(query.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.l10n.placeKind, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(selected.icon, color: selected.color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${selected.group.label}  •  ${selected.label}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: query,
          onChanged: (_) => onQueryChanged(),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: context.l10n.searchPlaceKind,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        if (matches.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(context.l10n.noMatchingKind),
          )
        else
          for (final group in PlaceGroup.values)
            if (matches.any((kind) => kind.group == group)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  group.label,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in matches)
                    if (kind.group == group)
                      ChoiceChip(
                        avatar: Icon(kind.icon, size: 16, color: kind.color),
                        label: Text(kind.label),
                        selected: selected == kind,
                        onSelected: (_) => onSelected(kind),
                      ),
                ],
              ),
            ],
      ],
    );
  }
}
