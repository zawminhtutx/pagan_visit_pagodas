import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:video_player/video_player.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';
import 'package:bagan_pilgrimage/screens/places/my_place_submissions_page.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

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
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _openingHours = TextEditingController();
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
  bool _submitting = false;

  /// City chosen in the form (defaults to the browsing city).
  late TripCity _city;

  /// Public checklist state: the pin counts as verified once the
  /// user taps the map, uses GPS, types coordinates, geocodes an
  /// address, or confirms the checklist row; the category counts
  /// once explicitly picked (the default is not a choice).
  bool _pinVerified = false;
  bool _kindTouched = false;

  /// Picked media: local files not yet uploaded plus URLs already on
  /// the server (existing place). Limits: 6 photos, 2 videos.
  final List<XFile> _pickedPhotos = [];
  final List<XFile> _pickedVideos = [];
  final List<String> _existingPhotoUrls = [];
  final List<String> _existingVideoUrls = [];

  // Address <-> pin sync (debounced geocoding; see _onAddressTyped
  // and _reverseGeocode). [_settingAddress] marks programmatic
  // fills so they never re-trigger forward geocoding.
  Timer? _addressTimer;
  Timer? _reverseTimer;
  bool _settingAddress = false;
  bool _geocoding = false;
  String? _addressStatus;
  int _geocodeSeq = 0;

  bool get _isPublic => _visibility == PostVisibility.public;
  int get _photoCount => _existingPhotoUrls.length + _pickedPhotos.length;
  int get _videoCount => _existingVideoUrls.length + _pickedVideos.length;
  bool get _checklistDone =>
      _pinVerified &&
      _kindTouched &&
      _photoCount >= 1 &&
      _openingHours.text.trim().isNotEmpty;

  /// New places submit to the server (login required); editing an
  /// existing place keeps the old pop-result flow for its caller.
  bool get _canSubmit =>
      !_submitting &&
      !_checkingDuplicates &&
      (widget.existing != null || !_isPublic || _checklistDone);

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';
  String _t(String my, String en) => _isMy ? my : en;

  @override
  void initState() {
    super.initState();
    _satellite = widget.satellite;
    _city = TripSession.city;
    if (_city.id == TripSession.hereId && CityRegistry.all.isNotEmpty) {
      _city = CityRegistry.all.first;
    }
    final existing = widget.existing;
    if (existing != null) {
      _kind = existing.kind;
      _kindTouched = true;
      _pinVerified = true;
      _mm.text = existing.mmName;
      _en.text = existing.engName;
      _history.text = existing.description ?? '';
      _address.text = existing.address;
      _phone.text = existing.phone;
      _openingHours.text = existing.openingHours;
      _existingPhotoUrls.addAll(existing.images);
      _existingVideoUrls.addAll(existing.videos);
      for (final city in CityRegistry.all) {
        if (city.id == existing.cityId) _city = city;
      }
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
    _address.dispose();
    _phone.dispose();
    _openingHours.dispose();
    _addressTimer?.cancel();
    _reverseTimer?.cancel();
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
      _applyPoint(
        current,
        fillFields: true,
        moveMap: true,
        verified: true,
        reverseGeocode: true,
      );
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
    bool verified = false,
    bool reverseGeocode = false,
  }) {
    setState(() {
      _point = point;
      _locating = false;
      _locationError = null;
      if (verified) _pinVerified = true;
      if (fillFields) {
        _lat.text = point.latitude.toStringAsFixed(6);
        _lng.text = point.longitude.toStringAsFixed(6);
      }
    });
    if (moveMap) _moveMap(point);
    if (reverseGeocode) _scheduleReverseGeocode(point);
  }

  // ---- Address <-> pin sync -------------------------------------
  // Typing an address geocodes it (debounced) and moves the pin;
  // picking/dragging the pin reverse-geocodes into the address
  // field. Offline or not-found keeps the manual pin and never
  // overwrites the typed address.

  void _onAddressTyped(String value) {
    if (_settingAddress) return;
    _addressTimer?.cancel();
    final query = value.trim();
    if (query.length < 4) return;
    _addressTimer = Timer(
      const Duration(milliseconds: 900),
      () => _geocodeAddress(query),
    );
  }

  Future<void> _geocodeAddress(String query) async {
    final seq = ++_geocodeSeq;
    setState(() => _geocoding = true);
    try {
      // Bias towards the chosen city when the user did not name it.
      final cityName = _city.engName.trim();
      final search =
          cityName.isEmpty ||
              query.toLowerCase().contains(cityName.toLowerCase())
          ? query
          : '$query, $cityName';
      final results = await geocoding.locationFromAddress(search);
      if (!mounted || seq != _geocodeSeq) return;
      if (results.isEmpty) throw Exception('not found');
      final found = results.first;
      _applyPoint(
        LatLng(found.latitude, found.longitude),
        fillFields: true,
        moveMap: true,
        verified: true,
      );
      setState(() {
        _geocoding = false;
        _addressStatus = context.l10n.addLocationAddressMoved;
      });
    } catch (_) {
      if (!mounted || seq != _geocodeSeq) return;
      // Offline / not found: keep the manual pin exactly as it is.
      setState(() {
        _geocoding = false;
        _addressStatus = context.l10n.addLocationAddressNotFound;
      });
    }
  }

  void _scheduleReverseGeocode(LatLng point) {
    _reverseTimer?.cancel();
    _reverseTimer = Timer(
      const Duration(milliseconds: 600),
      () => _reverseGeocode(point),
    );
  }

  Future<void> _reverseGeocode(LatLng point) async {
    try {
      final marks = await geocoding.placemarkFromCoordinates(
        point.latitude,
        point.longitude,
      );
      if (!mounted || marks.isEmpty) return;
      final mark = marks.first;
      final parts = <String>[];
      for (final part in [
        mark.street,
        mark.subLocality,
        mark.locality,
        mark.administrativeArea,
        mark.country,
      ]) {
        final value = (part ?? '').trim();
        if (value.isNotEmpty && !parts.contains(value)) parts.add(value);
      }
      if (parts.isEmpty) return;
      _settingAddress = true;
      _address.text = parts.join(', ');
      _settingAddress = false;
      setState(() => _addressStatus = null);
    } catch (_) {
      // Reverse failed (offline etc.): keep the typed address.
    }
  }

  // ---- Media picking ---------------------------------------------

  Future<void> _pickPhotos() async {
    final remaining = 6 - _photoCount;
    if (remaining <= 0) return;
    final picked = await ImagePicker().pickMultiImage(limit: remaining);
    if (!mounted || picked.isEmpty) return;
    setState(() => _pickedPhotos.addAll(picked.take(remaining)));
  }

  Future<void> _pickVideo() async {
    if (_videoCount >= 2) return;
    final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (!mounted || picked == null) return;
    setState(() => _pickedVideos.add(picked));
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
      verified: true,
      reverseGeocode: true,
    );
  }

  Future<void> _save() async {
    if (_checkingDuplicates || _submitting) return;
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
    // Editing an existing place: keep the pop-result flow; the
    // caller (place detail) saves locally / patches the server.
    // Address/phone/hours/media ride along in the result.
    if (widget.existing != null) {
      Navigator.of(context).pop(<String, dynamic>{
        'id': widget.existing!.id,
        'kind': _kind.id,
        'mmName': name,
        'engName': _en.text.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'description': _history.text.trim(),
        'address': _address.text.trim(),
        'phone': _phone.text.trim(),
        'openingHours': _openingHours.text.trim(),
        'images': _existingPhotoUrls,
        'videos': _existingVideoUrls,
        'cityId': widget.existing!.cityId,
        'visibility': widget.existing!.visibility,
        'clientId': widget.existing!.clientId,
      });
      return;
    }
    // New place = Add Location submission. Login + internet are
    // required for every visibility (the server is the audience
    // filter); guest/offline gets a clear message, never a crash
    // or a silent local-only save that looks published.
    if (!AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.addLocationLoginRequired)),
      );
      return;
    }
    if (_isPublic && !_checklistDone) return;
    // Duplicate warning (နေရာထပ်နေနိုင်သည်, roadmap item 7) before
    // publishing PUBLIC/FRIENDS. A failed check never blocks.
    if (_visibility.apiValue == 'PUBLIC' ||
        _visibility.apiValue == 'FRIENDS') {
      setState(() => _checkingDuplicates = true);
      var duplicates = const <PlaceDuplicate>[];
      try {
        duplicates = await ApiClient.instance.checkPlaceDuplicates(
          cityId: _city.id == TripSession.hereId ? '' : _city.id,
          lat: latitude,
          lng: longitude,
          name: name,
        );
      } catch (_) {
        duplicates = const [];
      }
      if (!mounted) return;
      setState(() => _checkingDuplicates = false);
      if (duplicates.isNotEmpty &&
          !await _confirmDespiteDuplicates(duplicates)) {
        return;
      }
      if (!mounted) return;
    }
    setState(() => _submitting = true);
    try {
      // Upload picked media first, collect URLs, then submit.
      final photoUrls = [..._existingPhotoUrls];
      for (final photo in _pickedPhotos) {
        photoUrls.add(
          await ApiClient.instance.uploadPlaceMedia(
            filePath: photo.path,
            isVideo: false,
          ),
        );
      }
      final videoUrls = [..._existingVideoUrls];
      for (final video in _pickedVideos) {
        videoUrls.add(
          await ApiClient.instance.uploadPlaceMedia(
            filePath: video.path,
            isVideo: true,
          ),
        );
      }
      final submission = await ApiClient.instance.submitPlaceSubmission({
        'name': name,
        if (_en.text.trim().isNotEmpty) 'engName': _en.text.trim(),
        'kind': _kind.id,
        if (_city.id != TripSession.hereId) 'cityId': _city.id,
        'cityName': _city.engName.isNotEmpty ? _city.engName : _city.mmName,
        'countryId': _city.countryId,
        'lat': latitude,
        'lng': longitude,
        if (_history.text.trim().isNotEmpty)
          'description': _history.text.trim(),
        if (_address.text.trim().isNotEmpty) 'address': _address.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
        if (_openingHours.text.trim().isNotEmpty)
          'openingHours': _openingHours.text.trim(),
        'photoUrls': photoUrls,
        'videoUrls': videoUrls,
        'visibility': _visibility.apiValue,
        // Backend requires locationVerified:true for PUBLIC (400
        // otherwise); the public checklist gates submit on
        // _pinVerified, so PUBLIC always sends true here.
        'locationVerified': _pinVerified,
      });
      if (!mounted) return;
      // PRIVATE/FRIENDS publish immediately to that audience;
      // PUBLIC waits for admin approval (pending).
      final message = switch (_visibility) {
        PostVisibility.private => context.l10n.addLocationPublishedPrivate,
        PostVisibility.friends => context.l10n.addLocationPublishedFriends,
        PostVisibility.public => context.l10n.addLocationPending,
      };
      Navigator.of(context).pop(<String, dynamic>{
        'placeSubmission': true,
        'submissionId': submission.id,
        'submissionStatus': submission.status,
        'submissionMessage': message,
        'mmName': name,
        'visibility': _visibility.apiValue,
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      final text = error is ApiException
          ? error.message
          : context.l10n.addLocationFailed;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(text)));
    }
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
              verified: true,
              reverseGeocode: true,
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

  List<TripCity> _cityChoices() {
    final seen = <String>{};
    return [
      for (final city in [_city, ...CityRegistry.all])
        if (seen.add(city.id)) city,
    ];
  }

  Widget _mediaSection({
    required String title,
    required String addLabel,
    required IconData icon,
    required bool canAdd,
    required VoidCallback onAdd,
    required List<Widget> tiles,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Brand.terracotta, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton.icon(
              onPressed: canAdd ? onAdd : null,
              icon: const Icon(Icons.add),
              label: Text(addLabel),
            ),
          ],
        ),
        if (tiles.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: tiles),
        ],
      ],
    );
  }

  Widget _mediaTile({
    required Widget child,
    required VoidCallback onRemove,
    VoidCallback? onTap,
  }) {
    return SizedBox(
      width: 84,
      height: 84,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Material(
              color: Brand.cream,
              child: InkWell(onTap: onTap, child: child),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: Material(
              color: Brand.terracotta,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Icon(Icons.close, size: 15, color: Brand.cream),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _playVideo(String source, {bool isFile = false}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _PlaceVideoDialog(source: source, isFile: isFile),
    );
  }

  /// Google-style public checklist: submit stays disabled until
  /// every row ticks. The pin row is tappable to confirm the pin.
  Widget _publicChecklist() {
    final rows = <(bool, String, VoidCallback?)>[
      (
        _pinVerified,
        context.l10n.addLocationCheckPin,
        () => setState(() => _pinVerified = true),
      ),
      (_kindTouched, context.l10n.addLocationCheckCategory, null),
      (_photoCount >= 1, context.l10n.addLocationCheckPhoto, null),
      (
        _openingHours.text.trim().isNotEmpty,
        context.l10n.addLocationCheckHours,
        null,
      ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: Brand.cream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Brand.terracotta.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fact_check_outlined,
                color: Brand.terracotta,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.addLocationChecklistTitle,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Brand.terracotta,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final (done, label, onTap) in rows)
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(
                      done
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: done
                          ? const Color(0xFF4C7A45)
                          : Brand.terracotta.withValues(alpha: 0.55),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(label)),
                  ],
                ),
              ),
            ),
          if (!_pinVerified)
            Padding(
              padding: const EdgeInsets.only(left: 30, bottom: 6),
              child: Text(
                context.l10n.addLocationVerifyPinHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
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
          onSelected: (kind) => setState(() {
            _kind = kind;
            _kindTouched = true;
          }),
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
        DropdownButtonFormField<TripCity>(
          initialValue: _city,
          decoration: InputDecoration(
            labelText: context.l10n.addLocationCity,
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final city in _cityChoices())
              DropdownMenuItem(
                value: city,
                child: Text(city.displayName(_isMy ? 'my' : 'en')),
              ),
          ],
          onChanged: (city) {
            if (city != null) setState(() => _city = city);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _address,
          textInputAction: TextInputAction.next,
          onChanged: _onAddressTyped,
          decoration: InputDecoration(
            labelText: context.l10n.addLocationAddress,
            hintText: context.l10n.addLocationAddressHint,
            border: const OutlineInputBorder(),
            suffixIcon: _geocoding
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : const Icon(Icons.place_outlined, color: Brand.terracotta),
          ),
        ),
        if (_addressStatus != null) ...[
          const SizedBox(height: 6),
          Text(
            _addressStatus!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Brand.terracotta,
            ),
          ),
        ],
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
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: context.l10n.addLocationPhone,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.phone_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _openingHours,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: context.l10n.addLocationOpeningHours,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.schedule_outlined),
          ),
        ),
        const SizedBox(height: 20),
        _mediaSection(
          title: context.l10n.addLocationPhotos,
          addLabel: context.l10n.addLocationAddPhotos,
          icon: Icons.photo_library_outlined,
          canAdd: _photoCount < 6,
          onAdd: _pickPhotos,
          tiles: [
            for (final url in _existingPhotoUrls)
              _mediaTile(
                child: Image.network(url, fit: BoxFit.cover),
                onRemove: () =>
                    setState(() => _existingPhotoUrls.remove(url)),
              ),
            for (final photo in _pickedPhotos)
              _mediaTile(
                child: Image.file(File(photo.path), fit: BoxFit.cover),
                onRemove: () => setState(() => _pickedPhotos.remove(photo)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _mediaSection(
          title: context.l10n.addLocationVideos,
          addLabel: context.l10n.addLocationAddVideo,
          icon: Icons.video_library_outlined,
          canAdd: _videoCount < 2,
          onAdd: _pickVideo,
          tiles: [
            for (final url in _existingVideoUrls)
              _mediaTile(
                child: const _VideoThumb(),
                onTap: () => _playVideo(url),
                onRemove: () =>
                    setState(() => _existingVideoUrls.remove(url)),
              ),
            for (final video in _pickedVideos)
              _mediaTile(
                child: const _VideoThumb(),
                onTap: () => _playVideo(video.path, isFile: true),
                onRemove: () => setState(() => _pickedVideos.remove(video)),
              ),
          ],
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
          if (_isPublic) ...[
            const SizedBox(height: 16),
            _publicChecklist(),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const MyPlaceSubmissionsPage(),
                ),
              ),
              icon: const Icon(Icons.list_alt_outlined),
              label: Text(context.l10n.myPlaceSubmissions),
            ),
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
                  if (widget.existing == null)
                    IconButton(
                      tooltip: context.l10n.myPlaceSubmissions,
                      icon: const Icon(Icons.list_alt_outlined),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const MyPlaceSubmissionsPage(),
                        ),
                      ),
                    ),
                  TextButton(
                    onPressed: _canSubmit ? _save : null,
                    child: Text(
                      widget.existing == null
                          ? context.l10n.addLocationSubmit
                          : context.l10n.save,
                    ),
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
                    onPressed: _canSubmit ? _save : null,
                    child: _checkingDuplicates || _submitting
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(context.l10n.addLocationSubmitting),
                            ],
                          )
                        : Text(
                            widget.existing == null
                                ? context.l10n.addLocationSubmit
                                : context.l10n.save,
                          ),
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


class _VideoThumb extends StatelessWidget {
  const _VideoThumb();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Brand.terracotta.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: const Icon(
        Icons.play_circle_fill,
        size: 36,
        color: Brand.terracotta,
      ),
    );
  }
}

class _PlaceVideoDialog extends StatefulWidget {
  const _PlaceVideoDialog({required this.source, this.isFile = false});
  final String source;
  final bool isFile;

  @override
  State<_PlaceVideoDialog> createState() => _PlaceVideoDialogState();
}

class _PlaceVideoDialogState extends State<_PlaceVideoDialog> {
  late final VideoPlayerController _controller = widget.isFile
      ? VideoPlayerController.file(File(widget.source))
      : VideoPlayerController.networkUrl(Uri.parse(widget.source));
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _controller.play();
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      contentPadding: const EdgeInsets.all(12),
      content: _ready
          ? AspectRatio(
              aspectRatio: _controller.value.aspectRatio == 0
                  ? 16 / 9
                  : _controller.value.aspectRatio,
              child: VideoPlayer(_controller),
            )
          : const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            ),
      actions: [
        if (_ready)
          IconButton(
            icon: Icon(
              _controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
            ),
            onPressed: () => setState(() {
              _controller.value.isPlaying
                  ? _controller.pause()
                  : _controller.play();
            }),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
      ],
    );
  }
}
