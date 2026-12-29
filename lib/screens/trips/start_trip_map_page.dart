import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';
import 'package:bagan_pilgrimage/widgets/map/map_controls.dart';

/// "Ready" state before a free trip starts: the live map centred on the
/// user's current location, trip settings (title, visibility, transport
/// type, live share) and a Start button. Nothing is recorded and no
/// trip exists until Start is tapped; leaving this screen creates
/// nothing. The chosen settings are applied when Start is tapped,
/// which begins the trip from here (GPS track, ongoing card, manual
/// finish) and replaces this screen with the tracking map. Defaults
/// preserve the old behaviour: private, default title, last-used
/// transport type, live share off.
class StartTripMapPage extends StatefulWidget {
  const StartTripMapPage({super.key, required this.data});

  final BaganData data;

  @override
  State<StartTripMapPage> createState() => _StartTripMapPageState();
}

class _StartTripMapPageState extends State<StartTripMapPage> {
  final _mapController = MapController();
  final _titleController = TextEditingController();
  PostVisibility _visibility = PostVisibility.private;
  TransportMode _mode = AppSettings.instance.lastMode;
  bool _liveShare = false;
  LatLng? _current;
  String _placeName = '';
  bool _locating = true;
  bool _mapReady = false;
  bool _starting = false;
  bool _satellite = false;
  double _rotation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_locate());
  }

  @override
  void dispose() {
    _titleController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _setVisibility(PostVisibility visibility) {
    setState(() {
      _visibility = visibility;
      // A private trip cannot be live-shared; choosing Private
      // turns live share back off instead of silently broadcasting.
      if (visibility == PostVisibility.private) _liveShare = false;
    });
  }

  void _setLiveShare(bool value) {
    if (value && !AppSettings.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.liveShareSignIn)),
      );
      return;
    }
    setState(() {
      _liveShare = value;
      // Live share needs an audience: turning it on from Private
      // moves visibility to Friends (never straight to Public).
      if (value && _visibility == PostVisibility.private) {
        _visibility = PostVisibility.friends;
      }
    });
  }

  /// Best-effort fix: permission denied / GPS off still opens the map
  /// and Start still works, exactly as starting did before this
  /// screen existed. The current GPS location is authoritative here:
  /// the city selected for browsing catalog/recommended places never
  /// centres this map or names the trip's start.
  Future<void> _locate() async {
    final point = await FreeTripService.currentPointOrNull();
    if (point != null) TripSession.here = point;
    if (!mounted) return;
    setState(() {
      _current = point;
      _locating = false;
    });
    _moveToCurrent();
    final placeName = await FreeTripService.placeNameFor(point);
    if (!mounted || placeName.isEmpty) return;
    setState(() => _placeName = placeName);
  }

  void _moveToCurrent() {
    final point = _current;
    if (!_mapReady || point == null) return;
    _mapController.move(point, 15);
  }

  void _resetNorth() {
    _mapController.rotate(0);
    setState(() => _rotation = 0);
  }

  void _toggleSatellite() {
    final next = !_satellite;
    setState(() => _satellite = next);
    MapBasemap.clampZoom(_mapController, satellite: next);
  }

  List<Pagoda> _placesFor(TravelRoute route, UserJourney journey) {
    final extras = journey.placeExtras;
    return widget.data.uniquePlaces(route.placeIds, extra: extras);
  }

  TravelRoute _routeOf(TripLog log, UserJourney journey) {
    for (final route in widget.data.routes) {
      if (route.id == log.routeId) return route;
    }
    for (final raw in journey.customRoutes) {
      final route = TravelRoute.fromLocalJson(raw);
      if (route.id == log.routeId) return route;
    }
    return TravelRoute(
      id: log.routeId,
      name: log.routeName,
      description: '',
      placeIds: const [],
    );
  }

  /// The trip begins here, and only here: create it from the current
  /// location with the chosen settings, then hand over to the
  /// tracking map with its pause/finish controls.
  Future<void> _start() async {
    if (_starting) return;
    final l10n = context.l10n;
    setState(() => _starting = true);
    final point = _current ?? await FreeTripService.currentPointOrNull();
    var placeName = _placeName;
    if (placeName.isEmpty) {
      placeName = await FreeTripService.placeNameFor(point);
    }
    if (placeName.isEmpty && point != null) {
      // GPS-derived name only (nearest known city to the fix). The
      // selected browsing city must not name a trip starting here.
      final city = TripSession.nearestKnownCity(point);
      if (city != null) {
        placeName = AppSettings.instance.localeCode == 'en'
            ? city.engName
            : city.mmName;
      }
    }
    final date = FreeTripService.dateLabel(DateTime.now());
    final customTitle = _titleController.text.trim();
    final title = customTitle.isNotEmpty
        ? customTitle
        : placeName.isEmpty
        ? l10n.defaultFreeTripTitleNoPlace(date)
        : l10n.defaultFreeTripTitle(placeName, date);
    // File the trip under the city the GPS fix is actually in (or
    // "here"), never under the selected browsing city.
    final store = JourneyStore(TripSession.authoritativeCityId(point));
    try {
      final log = await FreeTripService.startHere(
        store: store,
        title: title,
        startPoint: point,
        startPlaceName: placeName,
        visibility: _visibility.apiValue,
        mode: _mode,
      );
      final app = await JourneyStore.loadApp();
      if (!mounted) return;
      final journey = app.journeyFor(store.cityId);
      final route = _routeOf(log, journey);
      await LiveTripTracker.instance.attach(log, cityId: store.cityId);
      if (!mounted) return;
      if (_liveShare) {
        // Same live broadcast the tracking screen's settings toggle
        // starts. A failure here never blocks the trip itself.
        try {
          await LiveShare.instance.start(
            title: log.routeName,
            mode: log.mode.apiValue,
            visibility: _visibility,
            here: point ?? log.lastPoint,
          );
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.liveShareFailed)),
            );
          }
        }
        if (!mounted) return;
      }
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => TripTrackingPage(
            route: route,
            places: _placesFor(route, journey),
          ),
        ),
      );
    } on StateError {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.tripAlreadyOngoing)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  String get _locationLabel {
    final l10n = context.l10n;
    if (_locating) return l10n.locating;
    if (_current == null) return l10n.tripNoGpsHint;
    if (_placeName.isNotEmpty) return _placeName;
    return '${_current!.latitude.toStringAsFixed(4)}, '
        '${_current!.longitude.toStringAsFixed(4)}';
  }

  Widget _readyCard() {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.74,
        ),
        child: SingleChildScrollView(
          child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Brand.gold, Brand.terracotta],
                  ),
                ),
                child: const Icon(
                  Icons.route_rounded,
                  color: Brand.cream,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tripReadyTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.tripReadyHint,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Brand.cream,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  _current == null && !_locating
                      ? Icons.location_off_outlined
                      : Icons.my_location_rounded,
                  color: Brand.terracotta,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _locationLabel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF3E2A20),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_locating)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _tripSettings(),
          const SizedBox(height: 18),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              onPressed: _starting ? null : _start,
              icon: _starting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Brand.cream,
                      ),
                    )
                  : const Icon(Icons.play_arrow_rounded, size: 26),
              label: Text(
                l10n.startTripNow,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                foregroundColor: Brand.cream,
                disabledBackgroundColor: Brand.terracotta.withValues(
                  alpha: 0.6,
                ),
                disabledForegroundColor: Brand.cream,
                elevation: 3,
                shadowColor: Brand.terracotta.withValues(alpha: 0.45),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: Brand.terracotta,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  /// Title / visibility / transport type / live share, chosen before
  /// Start and applied by [_start]. Descriptive labels are localized;
  /// the visibility choices are English command labels.
  Widget _tripSettings() {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    const modeOrder = [
      TransportMode.walk,
      TransportMode.bicycle,
      TransportMode.motorcycle,
      TransportMode.eBike,
      TransportMode.car,
      TransportMode.bus,
      TransportMode.train,
      TransportMode.boat,
      TransportMode.plane,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.tune_rounded, color: Brand.terracotta, size: 20),
            const SizedBox(width: 8),
            Text(
              l10n.tripSettingsTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _titleController,
          enabled: !_starting,
          maxLength: 80,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.tripTitleLabel,
            hintText: l10n.tripTitleHint,
            counterText: '',
            prefixIcon: const Icon(
              Icons.edit_rounded,
              color: Brand.terracotta,
              size: 20,
            ),
            filled: true,
            fillColor: Brand.cream,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Brand.terracotta, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _sectionLabel(l10n.visibilityLabel),
        Row(
          children: [
            for (final visibility in const [
              PostVisibility.public,
              PostVisibility.friends,
              PostVisibility.private,
            ]) ...[
              if (visibility != PostVisibility.public)
                const SizedBox(width: 8),
              Expanded(child: _visibilityChoice(visibility)),
            ],
          ],
        ),
        const SizedBox(height: 14),
        _sectionLabel(l10n.tripActivityLabel),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mode in modeOrder)
              ChoiceChip(
                avatar: Icon(
                  mode.icon,
                  size: 18,
                  color: _mode == mode ? Brand.cream : Brand.terracotta,
                ),
                label: Text(mode.label),
                selected: _mode == mode,
                onSelected: _starting
                    ? null
                    : (_) => setState(() => _mode = mode),
                backgroundColor: Brand.cream,
                selectedColor: Brand.terracotta,
                checkmarkColor: Brand.cream,
                side: BorderSide(
                  color: _mode == mode
                      ? Brand.terracotta
                      : Brand.gold.withValues(alpha: 0.55),
                ),
                labelStyle: TextStyle(
                  color: _mode == mode
                      ? Brand.cream
                      : const Color(0xFF3E2A20),
                  fontWeight: FontWeight.w600,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Brand.cream,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.sensors_rounded,
                color: Brand.terracotta,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.liveShareLabel,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF3E2A20),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      l10n.liveShareHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6B4A3A),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _liveShare,
                onChanged: _starting ? null : _setLiveShare,
                thumbColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? Brand.cream
                      : null,
                ),
                trackColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? Brand.terracotta
                      : null,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Brand.cream,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                AppSettings.instance.voiceGuidanceEnabled
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                color: Brand.terracotta,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.voiceGuidanceTitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF3E2A20),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      l10n.voiceGuidanceSubtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF6B4A3A),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: AppSettings.instance.voiceGuidanceEnabled,
                onChanged: _starting
                    ? null
                    : (value) async {
                        await AppSettings.instance
                            .setVoiceGuidanceEnabled(value);
                        if (mounted) setState(() {});
                      },
                thumbColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? Brand.cream
                      : null,
                ),
                trackColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? Brand.terracotta
                      : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _visibilityChoice(PostVisibility visibility) {
    final selected = _visibility == visibility;
    final label = switch (visibility) {
      PostVisibility.public => 'Public',
      PostVisibility.friends => 'Friends',
      PostVisibility.private => 'Private',
    };
    return Material(
      color: selected ? Brand.terracotta : Brand.cream,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _starting ? null : () => _setVisibility(visibility),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? Brand.terracotta
                  : Brand.gold.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                visibility.icon,
                size: 17,
                color: selected ? Brand.cream : Brand.terracotta,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected
                        ? Brand.cream
                        : const Color(0xFF3E2A20),
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Centre on the current GPS location (or the last known fix).
    // Before any fix, show a neutral country view while locating —
    // never the selected browsing city, which is not where the user
    // necessarily is.
    final center = _current ?? TripSession.here ?? const LatLng(19.75, 96.10);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.startTripFromHere)),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: (_current ?? TripSession.here) == null ? 6 : 15,
              maxZoom: MapBasemap.maxZoomFor(_satellite),
              onMapReady: () {
                _mapReady = true;
                _moveToCurrent();
              },
              onMapEvent: (event) {
                final next = event.camera.rotation;
                if ((next - _rotation).abs() > 0.2) {
                  setState(() => _rotation = next);
                }
              },
            ),
            children: [
              MapBasemap.layer(satellite: _satellite),
              if (_current != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _current!,
                      width: 56,
                      height: 56,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Brand.terracotta.withValues(alpha: 0.18),
                            ),
                          ),
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Brand.terracotta,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Positioned(
            right: 12,
            top: 16,
            child: Column(
              children: [
                SatelliteToggleButton(
                  satellite: _satellite,
                  heroTag: 'start-trip-satellite',
                  onPressed: _toggleSatellite,
                ),
                const SizedBox(height: 12),
                CompassButton(rotation: _rotation, onPressed: _resetNorth),
                const SizedBox(height: 12),
                FloatingActionButton.small(
                  heroTag: 'start-trip-gps',
                  tooltip: context.l10n.currentLocationLabel,
                  onPressed: _locating
                      ? null
                      : () {
                          if (_current != null) {
                            _moveToCurrent();
                          } else {
                            setState(() => _locating = true);
                            unawaited(_locate());
                          }
                        },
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
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(top: false, child: _readyCard()),
          ),
        ],
      ),
    );
  }
}
