import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/explore/place_filter.dart';
import 'package:bagan_pilgrimage/screens/explore/recommended_place_detail_page.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/journey_store.dart';
import 'package:bagan_pilgrimage/services/location_service.dart';
import 'package:bagan_pilgrimage/services/recommended_places.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Explore's place cards: server recommended places merged with the
/// local catalog / custom / community places ([localPlaces]) into one
/// card list — there is no separate plain list any more. Every
/// BaganMap.json pagoda is part of Recommended Bagan, so Bagan catalog
/// places carry the Recommended badge and duplicates of a recommended
/// place collapse into a single card (keeping the catalog identity so
/// want-to-go / visited marks keep working).
///
/// The recommended-city select box only shows before a city is
/// chosen: once a city is selected (the app's [selectedCityId], or one
/// picked in the box) it hides and only that city's places show. The
/// whole section is scoped to the selected country
/// ([selectedCountryId]): changing country shows only that country's
/// cities in the select box and only its places, and All means all
/// cities of that country — unrelated countries never appear. Search
/// text, the visit-state tab and the kind filter from Explore apply
/// on top.
///
/// Server recommended places need login: guests see a login prompt and
/// no request is made for them, but local catalog cards still show.
/// After login the dataset is cached, so cards keep working offline.
class RecommendedPlacesSection extends StatefulWidget {
  const RecommendedPlacesSection({
    super.key,
    required this.query,
    this.selectedCityId = '',
    this.selectedCityLabel = '',
    this.selectedCountryId = '',
    this.localPlaces = const [],
    this.journey,
    this.stateFilter = PlaceStateFilter.notVisited,
    this.kindFilter,
    this.nearbyOrigin,
    this.onPlaceReturned,
    this.onClearKind,
  });

  final String query;

  /// The app's currently selected catalog city id ('' = no city
  /// selected yet). The recommended-city select box shows only while
  /// no city is selected; once one is, the box hides.
  final String selectedCityId;
  final String selectedCityLabel;

  /// Selected country (`myanmar` / `thailand` / `czechia`, '' when
  /// none). Scopes the select box and the cards to this country only.
  final String selectedCountryId;

  /// Catalog + custom + community places for the selected city,
  /// merged into the cards (Bagan catalog pagodas become part of
  /// Recommended Bagan).
  final List<Pagoda> localPlaces;
  final UserJourney? journey;
  final PlaceStateFilter stateFilter;
  final PlaceKind? kindFilter;
  final LatLng? nearbyOrigin;

  /// Called after returning from a place detail, so Explore can
  /// refresh journey marks / community places.
  final VoidCallback? onPlaceReturned;
  final VoidCallback? onClearKind;

  @override
  State<RecommendedPlacesSection> createState() =>
      _RecommendedPlacesSectionState();
}

/// One card: a place, plus its recommended record when it has one.
class _CardItem {
  _CardItem({required this.place, this.recommended});

  Pagoda place;
  final RecommendedPlace? recommended;

  bool get isRecommended =>
      recommended != null ||
      (place.cityId == 'bagan' && !place.isCustom && !place.isShared);
}

class _RecommendedPlacesSectionState extends State<RecommendedPlacesSection> {
  final _loader = RecommendedPlacesLoader();
  RecommendedPlacesData? _data;
  String _cityId = '';
  bool _loading = false;
  bool _needsLogin = false;
  Object? _error;

  /// Want-to-go / visited marks per city. Explore only hands us the
  /// selected city's journey, but recommended cards can belong to any
  /// city (All cities, another country), so marks are read for every
  /// city here — otherwise a mark made on a card would never show in
  /// the သွားချင်သည် / ရောက်ပြီး tabs.
  Map<String, UserJourney> _journeys = const {};
  final Set<String> _toggling = {};

  @override
  void initState() {
    super.initState();
    _cityId = widget.selectedCityId;
    _loadJourneys();
    if (ApiClient.instance.isLoggedIn) {
      _load();
    } else {
      _needsLogin = true;
    }
  }

  @override
  void didUpdateWidget(RecommendedPlacesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Selected city changed: the filter follows it, so a selected city
    // shows only its places and clearing the selection shows all.
    if (oldWidget.selectedCityId != widget.selectedCityId ||
        oldWidget.selectedCountryId != widget.selectedCountryId) {
      _cityId = _data == null
          ? widget.selectedCityId
          : resolveRecommendedCityId(
              _data!.cities,
              widget.selectedCityId,
              countryId: widget.selectedCountryId,
            );
      // Country changed: a city from the previous country must not
      // keep filtering (or showing) here — fall back to All cities of
      // the new country.
      if (!_cityInSelectedCountry(_cityId)) _cityId = '';
    }
    if (oldWidget.journey != widget.journey) _loadJourneys();
    _reconcileAuth();
  }

  Future<void> _loadJourneys() async {
    try {
      final app = await JourneyStore.loadApp();
      if (mounted) setState(() => _journeys = app.cities);
    } catch (_) {
      // Marks just stay as the parent journey shows them.
    }
  }

  /// Journey holding [place]'s marks: its own city's, falling back to
  /// the parent (selected-city) journey and to a legacy `city-…` key.
  UserJourney? _journeyFor(Pagoda place) {
    final own =
        _journeys[place.cityId] ?? _journeys['city-${place.cityId}'];
    if (own != null) return own;
    // Parent journey is the selected city's only; never let its marks
    // leak onto another city's card with a colliding id.
    final selected = widget.selectedCityId.startsWith('city-')
        ? widget.selectedCityId.substring(5)
        : widget.selectedCityId;
    return place.cityId == selected ? widget.journey : null;
  }

  bool _wantToGo(Pagoda place) =>
      placeMatchesState(place, _journeyFor(place), PlaceStateFilter.wantToGo);

  bool _visited(Pagoda place) =>
      placeMatchesState(place, _journeyFor(place), PlaceStateFilter.visited);

  /// Ask before removing a mark: ဖြုတ်မှာလား — Yes / No. Only a Yes
  /// unmarks; No (or dismissing the dialog) keeps the mark.
  Future<bool> _confirmUnmark(Pagoda place, {required bool visited}) async {
    final name = _isMy
        ? (place.mmName.isNotEmpty ? place.mmName : place.engName)
        : (place.engName.isNotEmpty ? place.engName : place.mmName);
    final mark = visited
        ? (_isMy ? 'ရောက်ပြီး' : 'Visited')
        : (_isMy ? 'သွားချင်သည်' : 'Want to go');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Brand.cream,
        title: Text(_isMy ? 'ဖြုတ်မှာလား?' : 'Remove this mark?'),
        content: Text(
          _isMy
              ? '“$name” ကို $mark စာရင်းကနေ ဖြုတ်မှာလား?'
              : 'Remove “$name” from $mark?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Brand.terracotta,
              foregroundColor: Brand.cream,
            ),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  /// Toggle သွားချင်သည် / ရောက်ပြီး on a card. Local-first through
  /// [JourneyStore], which pushes the place state to the server (and
  /// bulk sync reconciles offline), exactly like place detail.
  ///
  /// In the သွားချင်သည် / ရောက်ပြီး tabs, unmarking asks first
  /// (yes/no) and only a Yes removes the mark.
  Future<void> _toggleMark(Pagoda place, {required bool visited}) async {
    final key = '${place.id}|${visited ? 'visited' : 'want'}';
    if (_toggling.contains(key)) return;
    _toggling.add(key);
    try {
      final currentlyMarked = visited ? _visited(place) : _wantToGo(place);
      if (shouldConfirmPlaceUnmark(
        tab: widget.stateFilter,
        currentlyMarked: currentlyMarked,
      )) {
        final confirmed = await _confirmUnmark(place, visited: visited);
        if (!confirmed || !mounted) return;
      }
      final store = JourneyStore(
        place.cityId.isEmpty ? null : place.cityId,
      );
      final current = await store.load();
      final sharedPlaceId = place.isShared ? place.id : '';
      final updated = visited
          ? await store.toggleVisited(
              current,
              place.id,
              sharedPlaceId: sharedPlaceId,
              placeSnapshot: place,
            )
          : await store.toggleFavorite(
              current,
              place.id,
              sharedPlaceId: sharedPlaceId,
              placeSnapshot: place,
            );
      if (!mounted) return;
      setState(() {
        _journeys = {..._journeys, store.cityId: updated};
      });
      // Keep Explore's selected-city journey in step too.
      widget.onPlaceReturned?.call();
    } catch (_) {
      // Local store failure: leave the card as it was.
    } finally {
      _toggling.remove(key);
    }
  }

  String get _countryId => widget.selectedCountryId.trim().toLowerCase();

  /// Whether [cityId] belongs to the selected country. Unknown ids
  /// (selected city with no recommended dataset entry) are kept only
  /// when they are the app's selected city, so its empty state shows
  /// instead of unrelated places; Bagan local cards are Myanmar.
  bool _cityInSelectedCountry(String cityId) {
    final country = _countryId;
    if (country.isEmpty || cityId.isEmpty) return true;
    final data = _data;
    if (data != null) {
      for (final city in data.cities) {
        if (city.id == cityId || city.catalogCityId == cityId) {
          return city.countryId == country;
        }
      }
    }
    if (cityId == 'bagan' || cityId == 'city-bagan') {
      return country == 'myanmar';
    }
    return cityId == widget.selectedCityId;
  }

  /// Logout / account switch can happen on another route while Explore
  /// stays mounted: never keep showing the previous session's
  /// recommended places to a logged-out user.
  void _reconcileAuth() {
    if (!ApiClient.instance.isLoggedIn && !_needsLogin) {
      setState(() {
        _needsLogin = true;
        _data = null;
      });
    } else if (ApiClient.instance.isLoggedIn && _needsLogin) {
      setState(() => _needsLogin = false);
      _load();
    }
  }

  bool get _showLogin => _needsLogin || !ApiClient.instance.isLoggedIn;

  Future<void> _load({bool forceRefresh = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _loader.load(forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _data = data;
        _needsLogin = false;
        _loading = false;
        // Resolve the selected catalog city id (e.g. `yangon`) to this
        // dataset's city id (e.g. `city-yangon`). A selected city with
        // no recommended places keeps filtering (empty state) instead
        // of showing every city.
        _cityId = resolveRecommendedCityId(
          data.cities,
          _cityId,
          countryId: widget.selectedCountryId,
        );
        if (!_cityInSelectedCountry(_cityId)) _cityId = '';
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (error.statusCode == 401) {
          _needsLogin = true;
          _data = null;
        } else {
          _error = error;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  Future<void> _logIn() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SignupPage()));
    if (!mounted) return;
    if (ApiClient.instance.isLoggedIn) {
      setState(() => _needsLogin = false);
      await _load();
    }
  }

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';

  /// Catalog city id behind the current select-box value, for matching
  /// local places (`city-yangon` -> `yangon`).
  String get _catalogCityId {
    final data = _data;
    if (data != null) {
      for (final city in data.cities) {
        if (city.id == _cityId && city.catalogCityId.isNotEmpty) {
          return city.catalogCityId;
        }
      }
    }
    return _cityId.startsWith('city-') ? _cityId.substring(5) : _cityId;
  }

  bool _localMatchesCity(Pagoda place) =>
      _cityId.isEmpty ||
      place.cityId == _cityId ||
      place.cityId == _catalogCityId ||
      'city-${place.cityId}' == _cityId;

  bool _localMatchesQuery(Pagoda place) {
    final normalized = widget.query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return place.mmName.toLowerCase().contains(normalized) ||
        place.engName.toLowerCase().contains(normalized) ||
        place.kind.label.toLowerCase().contains(normalized) ||
        place.authorName.toLowerCase().contains(normalized);
  }

  List<_CardItem> get _items {
    final data = _data;
    final items = <_CardItem>[];
    if (data != null && !_needsLogin) {
      for (final place in filterRecommendedPlaces(
        data.places,
        cityId: _cityId,
        countryId: _countryId,
        query: widget.query,
        citiesById: data.citiesById,
      )) {
        items.add(
          _CardItem(place: place.toPagoda(isMy: _isMy), recommended: place),
        );
      }
    }
    for (final local in widget.localPlaces) {
      // Auto route waypoints (trip GPS locations) are never cards, and
      // must not merge into / replace a recommended card either.
      if (!isExploreCardPlace(local)) continue;
      if (!_localMatchesCity(local) || !_localMatchesQuery(local)) continue;
      // Local catalog cards follow the country scope too (BaganMap
      // pagodas are Myanmar and must not appear under Thailand).
      if (!_cityInSelectedCountry(local.cityId)) continue;
      // A local copy of a recommended place merges into its card,
      // keeping the catalog identity for journey marks.
      var merged = false;
      for (final item in items) {
        final recommended = item.recommended;
        if (recommended != null &&
            recommendedMatchesPagoda(recommended, local)) {
          item.place = local;
          merged = true;
          break;
        }
      }
      if (merged) continue;
      if (items.any((item) => item.place.id == local.id)) continue;
      items.add(_CardItem(place: local));
    }
    final filtered = [
      for (final item in items)
        if (placeMatchesFilters(
          item.place,
          journey: _journeyFor(item.place),
          state: widget.stateFilter,
          kind: widget.kindFilter,
        ))
          item,
    ];
    final origin = widget.nearbyOrigin;
    if (origin != null) {
      double distance(_CardItem item) {
        final point = item.place.point;
        return point == null
            ? double.infinity
            : LocationService.metersBetween(origin, point);
      }

      filtered.sort((a, b) => distance(a).compareTo(distance(b)));
    }
    return filtered;
  }

  /// Select-box options: All, then server cities with places, plus
  /// Bagan when local BaganMap pagodas exist but the server list has
  /// no Bagan entry, plus the current value so it always resolves.
  List<({String id, String label})> get _cityOptions {
    final data = _data;
    final options = <({String id, String label})>[
      (id: '', label: _isMy ? 'မြို့အားလုံး' : 'All cities'),
    ];
    if (data != null) {
      // Only the selected country's cities. Listing every country
      // (selected first) is what made unrelated countries' cities
      // appear after changing country.
      final cities = [
        for (final city in data.cities)
          if ((_countryId.isEmpty || city.countryId == _countryId) &&
              (city.placeCount > 0 ||
                  data.places.any((place) => place.cityId == city.id)))
            city,
      ];
      for (final city in cities) {
        final count = city.placeCount > 0 ? ' (${city.placeCount})' : '';
        // Country context for non-Myanmar cities, e.g.
        // "Bangkok • Thailand (12)" / "ဘန်ကောက် • ထိုင်းနိုင်ငံ (12)".
        final country = city.isMyanmar
            ? ''
            : ' • ${city.countryName(isMy: _isMy)}';
        options.add((
          id: city.id,
          label: '${city.displayName(isMy: _isMy)}$country$count',
        ));
      }
    }
    final hasBaganLocal = widget.localPlaces.any(
      (place) => place.cityId == 'bagan',
    );
    if (hasBaganLocal &&
        (_countryId.isEmpty || _countryId == 'myanmar') &&
        !options.any(
          (option) => option.id == 'bagan' || option.id == 'city-bagan',
        )) {
      options.add((id: 'bagan', label: _isMy ? 'ပုဂံ' : 'Bagan'));
    }
    if (_cityId.isNotEmpty &&
        _cityInSelectedCountry(_cityId) &&
        !options.any((option) => option.id == _cityId)) {
      final selectedCountry = widget.selectedCountryId.trim().toLowerCase();
      final country =
          selectedCountry.isEmpty || selectedCountry == 'myanmar'
          ? ''
          : ' • ${recommendedCountryName(selectedCountry, isMy: _isMy)}';
      options.add((
        id: _cityId,
        label: widget.selectedCityLabel.isNotEmpty
            ? '${widget.selectedCityLabel}$country'
            : _cityId,
      ));
    }
    return options;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 16,
                backgroundColor: Brand.terracotta,
                child: Icon(Icons.star, size: 18, color: Brand.gold),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.recommendedPlacesTitle,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(
                            color: Brand.terracotta,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      context.l10n.recommendedPlacesSubtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (_data?.stale == true)
                Chip(
                  avatar: const Icon(Icons.cloud_off_outlined, size: 16),
                  label: Text(context.l10n.recommendedOffline),
                  visualDensity: VisualDensity.compact,
                ),
              if (!_showLogin)
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _loading ? null : () => _load(forceRefresh: true),
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, color: Brand.terracotta),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Recommended-city selector: only before a city is chosen.
          // Once a city is selected (app selection or picked here) it
          // hides — the cards below are already that city's places.
          if (_cityId.isEmpty) ...[
            _CitySelectBox(
              // Never hand the dropdown a value outside its options
              // (e.g. previous country's city before data loads).
              value: _cityOptions.any((option) => option.id == _cityId)
                  ? _cityId
                  : '',
              options: _cityOptions,
              label: _isMy ? 'အကြံပြုမြို့' : 'Recommended city',
              onChanged: (value) => setState(() => _cityId = value ?? ''),
            ),
            const SizedBox(height: 10),
          ],
          if (_showLogin) ...[
            _LoginPrompt(onLogIn: _logIn),
            const SizedBox(height: 10),
          ] else if (_data == null && _error != null && items.isNotEmpty) ...[
            _ErrorCard(
              message: context.l10n.recommendedLoadError,
              onRetry: () => _load(forceRefresh: true),
            ),
            const SizedBox(height: 10),
          ],
          Expanded(child: _buildCards(items)),
        ],
      ),
    );
  }

  Widget _buildCards(List<_CardItem> items) {
    if (items.isEmpty) {
      if (_data == null && _loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (_data == null && _error != null && !_showLogin) {
        return _ErrorCard(
          message: context.l10n.recommendedLoadError,
          onRetry: () => _load(forceRefresh: true),
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.travel_explore_outlined,
                size: 40,
                color: Brand.terracotta,
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.recommendedEmpty,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (widget.kindFilter != null) ...[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: widget.onClearKind,
                  icon: const Icon(Icons.filter_alt_off),
                  label: const Text('Clear kind'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    // Recommended places are a vertical (top-to-bottom) list of
    // full-width cards — never a horizontal scroll or grid.
    return ListView.separated(
      scrollDirection: Axis.vertical,
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = items[index];
        final origin = widget.nearbyOrigin;
        final point = item.place.point;
        final distance = origin != null && point != null
            ? LocationService.formatDistance(
                LocationService.metersBetween(origin, point),
              )
            : null;
        return _PlaceCard(
          item: item,
          city: item.recommended == null
              ? null
              : _data?.citiesById[item.recommended!.cityId],
          isMy: _isMy,
          wantToGo: _wantToGo(item.place),
          visited: _visited(item.place),
          onToggleWantToGo: () =>
              _toggleMark(item.place, visited: false),
          onToggleVisited: () => _toggleMark(item.place, visited: true),
          distance: distance,
          onTap: () async {
            final recommended = item.recommended;
            if (recommended != null && item.place.id.startsWith('recommended-')) {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RecommendedPlaceDetailPage(
                    place: recommended,
                    city: _data?.citiesById[recommended.cityId],
                  ),
                ),
              );
            } else {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PlaceDetailPage(place: item.place),
                ),
              );
            }
            await _loadJourneys();
            widget.onPlaceReturned?.call();
          },
        );
      },
    );
  }
}

/// Recommended-city select box: cream field, terracotta border, city
/// icon — matching the kind select box on Explore.
class _CitySelectBox extends StatelessWidget {
  const _CitySelectBox({
    required this.value,
    required this.options,
    required this.label,
    required this.onChanged,
  });

  final String value;
  final List<({String id, String label})> options;
  final String label;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      key: ValueKey('recommended-city-$value-${options.length}'),
      initialValue: value,
      isExpanded: true,
      icon: const Icon(Icons.expand_more, color: Brand.terracotta),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(
          Icons.location_city_outlined,
          color: Brand.terracotta,
        ),
        filled: true,
        fillColor: Brand.cream,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: Brand.terracotta.withValues(alpha: 0.45),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: Brand.terracotta.withValues(alpha: 0.45),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Brand.terracotta, width: 1.6),
        ),
      ),
      items: [
        for (final option in options)
          DropdownMenuItem(
            value: option.id,
            child: Row(
              children: [
                Icon(
                  option.id.isEmpty
                      ? Icons.public_outlined
                      : Icons.location_city_outlined,
                  size: 18,
                  color: Brand.terracotta,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(option.label, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Wide place card in the recommended-card style: terracotta/gold
/// header strip, cream body, Recommended badge when applicable.
class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.item,
    required this.city,
    required this.isMy,
    required this.wantToGo,
    required this.visited,
    required this.distance,
    required this.onTap,
    required this.onToggleWantToGo,
    required this.onToggleVisited,
  });

  final _CardItem item;
  final RecommendedCity? city;
  final bool isMy;
  final bool wantToGo;
  final bool visited;
  final String? distance;
  final VoidCallback onTap;
  final VoidCallback onToggleWantToGo;
  final VoidCallback onToggleVisited;

  @override
  Widget build(BuildContext context) {
    final place = item.place;
    final recommended = item.recommended;
    final title = isMy
        ? (place.mmName.isNotEmpty ? place.mmName : place.engName)
        : (place.engName.isNotEmpty ? place.engName : place.mmName);
    final secondary = isMy ? place.engName : place.mmName;
    final localCity = cityById(place.cityId);
    final cityName =
        city?.displayName(isMy: isMy) ??
        (localCity == null
            ? ''
            : (isMy ? localCity.mmName : localCity.engName));
    final snippet = recommended?.snippetText(isMy: isMy).isNotEmpty == true
        ? recommended!.snippetText(isMy: isMy)
        : (place.description ?? '');
    final meta = [
      if (cityName.isNotEmpty) cityName,
      if (recommended != null && !recommended.isMyanmar)
        recommended.countryName(isMy: isMy),
      place.kind.label,
      if (place.isShared && place.authorName.isNotEmpty) place.authorName,
      if (distance != null && distance!.isNotEmpty) distance!,
    ].join('  •  ');
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      color: Brand.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Brand.terracotta.withValues(alpha: 0.28)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Brand.terracotta, Color(0xFFC25E33)],
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    place.hasLocation
                        ? place.kind.icon
                        : Icons.location_off_outlined,
                    size: 19,
                    color: Brand.gold,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Brand.cream,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (item.isRecommended) const RecommendedBadge(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (secondary.isNotEmpty && secondary != title) ...[
                          const SizedBox(height: 2),
                          Text(
                            secondary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Brand.terracotta),
                          ),
                        ],
                        if (snippet.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            snippet,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(height: 1.4),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right,
                    color: Brand.terracotta,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: _MarkButton(
                      selected: wantToGo,
                      icon: wantToGo
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                      label: isMy ? 'သွားချင်သည်' : 'Want to go',
                      selectedColor: const Color(0xFFD9A441),
                      onPressed: onToggleWantToGo,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MarkButton(
                      selected: visited,
                      icon: visited
                          ? Icons.check_circle
                          : Icons.check_circle_outline,
                      label: isMy ? 'ရောက်ပြီး' : 'Visited',
                      selectedColor: const Color(0xFF4C7A45),
                      onPressed: onToggleVisited,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Want-to-go / visited toggle on a recommended card: filled in its
/// colour when marked, cream outline when not — same gold/green as
/// the tab icons, so card state and tab state read the same.
class _MarkButton extends StatelessWidget {
  const _MarkButton({
    required this.selected,
    required this.icon,
    required this.label,
    required this.selectedColor,
    required this.onPressed,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final Color selectedColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: selected
            ? selectedColor
            : Brand.cream,
        foregroundColor: selected ? Colors.white : Brand.terracotta,
        side: BorderSide(
          color: selected
              ? selectedColor
              : Brand.terracotta.withValues(alpha: 0.45),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

class _LoginPrompt extends StatelessWidget {
  const _LoginPrompt({required this.onLogIn});

  final VoidCallback onLogIn;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Brand.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Brand.terracotta.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(
              Icons.lock_outline,
              size: 26,
              color: Brand.terracotta,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                context.l10n.recommendedLoginPrompt,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(onPressed: onLogIn, child: const Text('Log in')),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.cloud_off_outlined, color: Brand.terracotta),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
            const SizedBox(width: 12),
            FilledButton.tonal(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
