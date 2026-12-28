import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/recommended_place.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/screens/explore/recommended_place_detail_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/recommended_places.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// "Recommended places" section at the top of Explore: city filter
/// chips from the server cities plus horizontal place cards with a
/// Recommended badge. The Explore search text ([query]) filters the
/// cards too, so there is one search box for the whole screen.
///
/// The filter defaults to the app's selected city ([selectedCityId]):
/// when a city is selected only that city's recommended places show,
/// and only with no city selected (or after tapping the All chip to
/// clear the filter) are all recommended places shown.
///
/// Login required: guests (and an expired session answering 401) see a
/// login prompt card and no request is made for them. After login the
/// last successful dataset is cached locally, so the section keeps
/// working offline with a stale/offline note.
///
/// [onVisiblePlacesChanged] reports the cards currently visible (after
/// city + search filtering) so Explore can hide the duplicate plain
/// rows for the same places from its catalog/community list below.
class RecommendedPlacesSection extends StatefulWidget {
  const RecommendedPlacesSection({
    super.key,
    required this.query,
    this.selectedCityId = '',
    this.onVisiblePlacesChanged,
  });

  final String query;

  /// The app's currently selected catalog city id ('' = no city
  /// selected, show all). The city filter follows this until the user
  /// picks another chip or clears it with the All chip.
  final String selectedCityId;
  final ValueChanged<List<RecommendedPlace>>? onVisiblePlacesChanged;

  @override
  State<RecommendedPlacesSection> createState() =>
      _RecommendedPlacesSectionState();
}

class _RecommendedPlacesSectionState extends State<RecommendedPlacesSection> {
  final _loader = RecommendedPlacesLoader();
  RecommendedPlacesData? _data;
  String _cityId = '';
  bool _loading = false;
  bool _needsLogin = false;
  Object? _error;
  String _reportedVisibleKey = '';

  @override
  void initState() {
    super.initState();
    _cityId = widget.selectedCityId;
    if (ApiClient.instance.isLoggedIn) {
      _load();
    } else {
      _needsLogin = true;
    }
  }

  @override
  void didUpdateWidget(RecommendedPlacesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Search text changed: the visible set may have changed even though
    // no reload happens, so re-report it for the dedupe below.
    if (oldWidget.query != widget.query) _reportVisible();
    // Selected city changed: the recommended filter follows it, so a
    // selected city shows only its places and clearing the selection
    // shows all again.
    if (oldWidget.selectedCityId != widget.selectedCityId) {
      _cityId = _data == null
          ? widget.selectedCityId
          : resolveRecommendedCityId(_data!.cities, widget.selectedCityId);
      _reportVisible();
    }
    _reconcileAuth();
  }

  /// Logout / account switch can happen on another route while Explore
  /// stays mounted (Codex P2 on #28): never keep showing the previous
  /// session's recommended places to a logged-out user.
  void _reconcileAuth() {
    if (!ApiClient.instance.isLoggedIn && !_needsLogin) {
      setState(() {
        _needsLogin = true;
        _data = null;
      });
      _reportVisible();
    } else if (ApiClient.instance.isLoggedIn && _needsLogin) {
      setState(() => _needsLogin = false);
      _load();
    }
  }

  bool get _showLogin =>
      _needsLogin || !ApiClient.instance.isLoggedIn;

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
        // dataset's city id (e.g. `city-yangon`) so its chip lights up.
        // A selected city with no recommended places keeps filtering
        // (empty state + All chip to clear) instead of silently
        // showing every city.
        _cityId = resolveRecommendedCityId(data.cities, _cityId);
      });
      _reportVisible();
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
      _reportVisible();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
      _reportVisible();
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

  List<RecommendedPlace> get _visible {
    final data = _data;
    if (data == null || _needsLogin) return const [];
    return filterRecommendedPlaces(
      data.places,
      cityId: _cityId,
      query: widget.query,
      citiesById: data.citiesById,
    );
  }

  /// Report the visible cards after the frame, only when they changed,
  /// so Explore can dedupe its list without a rebuild loop.
  void _reportVisible() {
    final callback = widget.onVisiblePlacesChanged;
    if (callback == null) return;
    final visible = _visible;
    final key = visible.map((place) => place.id).join(',');
    if (key == _reportedVisibleKey) return;
    _reportedVisibleKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback(visible);
    });
  }

  bool get _isMy => Localizations.localeOf(context).languageCode == 'my';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
          if (_showLogin)
            _LoginPrompt(onLogIn: _logIn)
          else if (_data == null && _loading)
            const SizedBox(
              height: 72,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_data == null)
            _ErrorCard(
              message: context.l10n.recommendedLoadError,
              onRetry: () => _load(forceRefresh: true),
            )
          else
            _buildCards(context),
        ],
      ),
    );
  }

  Widget _buildCards(BuildContext context) {
    final data = _data!;
    final visible = _visible;
    // Cities that actually have recommended places, server order kept.
    final cities = [
      for (final city in data.cities)
        if (city.placeCount > 0 ||
            data.places.any((place) => place.cityId == city.id))
          city,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(context.l10n.all),
                  selected: _cityId.isEmpty,
                  onSelected: (_) {
                    setState(() => _cityId = '');
                    _reportVisible();
                  },
                ),
              ),
              for (final city in cities)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: const Icon(
                      Icons.location_city_outlined,
                      size: 18,
                    ),
                    label: Text(
                      city.placeCount > 0
                          ? '${city.displayName(isMy: _isMy)} (${city.placeCount})'
                          : city.displayName(isMy: _isMy),
                    ),
                    selected: _cityId == city.id,
                    onSelected: (_) {
                      setState(
                        () => _cityId = _cityId == city.id ? '' : city.id,
                      );
                      _reportVisible();
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              context.l10n.recommendedEmpty,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          )
        else
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: visible.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final place = visible[index];
                return _RecommendedCard(
                  place: place,
                  city: data.citiesById[place.cityId],
                  isMy: _isMy,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RecommendedPlaceDetailPage(
                        place: place,
                        city: data.citiesById[place.cityId],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _RecommendedCard extends StatelessWidget {
  const _RecommendedCard({
    required this.place,
    required this.city,
    required this.isMy,
    required this.onTap,
  });

  final RecommendedPlace place;
  final RecommendedCity? city;
  final bool isMy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cityLine = [
      if (city != null) city!.displayName(isMy: isMy),
      place.secondaryName(isMy: isMy),
    ].where((text) => text.isNotEmpty).join('  •  ');
    return SizedBox(
      width: 248,
      child: Card(
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: Brand.terracotta.withValues(alpha: 0.25),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Brand.terracotta, Color(0xFFC25E33)],
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 20,
                      color: Brand.cream,
                    ),
                    Spacer(),
                    RecommendedBadge(),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.displayName(isMy: isMy),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (cityLine.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          cityLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: Brand.terracotta),
                        ),
                      ],
                      if (place.snippet.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Expanded(
                          child: Text(
                            place.snippet,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(height: 1.4),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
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
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(
              Icons.lock_outline,
              size: 28,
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
        padding: const EdgeInsets.all(16),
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
