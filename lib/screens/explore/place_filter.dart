import 'package:bagan_pilgrimage/models/models.dart';

/// Visit-state filter for Explore (မရောက်ဖူး / သွားချင် / ရောက်ပြီး).
///
/// The marks themselves live in the per-city [UserJourney]
/// (`favoritePlaceIds` = want-to-go, `visitedPlaceIds` = visited), which is
/// the local copy of the server-synced place states, so filtering here works
/// offline and picks up marks synced from another device once the journey
/// has been refreshed.
enum PlaceStateFilter {
  all('အားလုံး'),
  notVisited('မရောက်ဖူး'),
  wantToGo('သွားချင်'),
  visited('ရောက်ပြီး');

  const PlaceStateFilter(this.label);

  final String label;
}

/// Whether [place] carries one of the ids in [ids].
///
/// A mark can be stored under the catalog/shared id or under the client id
/// of a custom place (see `PlaceState`), depending on where it was made, so
/// both ids are checked; otherwise a shared copy of a marked custom place
/// would disappear from the သွားချင် / ရောက်ပြီး lists.
bool _isMarked(Pagoda place, Set<String>? ids) =>
    ids != null &&
    (ids.contains(place.id) ||
        (place.clientId.isNotEmpty && ids.contains(place.clientId)));

bool placeMatchesState(
  Pagoda place,
  UserJourney? journey,
  PlaceStateFilter filter,
) {
  return switch (filter) {
    PlaceStateFilter.all => true,
    // Not visited yet, whether or not it is also marked want-to-go.
    PlaceStateFilter.notVisited =>
      !_isMarked(place, journey?.visitedPlaceIds),
    PlaceStateFilter.wantToGo =>
      _isMarked(place, journey?.favoritePlaceIds),
    PlaceStateFilter.visited => _isMarked(place, journey?.visitedPlaceIds),
  };
}

/// Whether unmarking a card in [tab] must ask first (yes/no dialog).
///
/// Only the သွားချင်သည် / ရောက်ပြီး tabs confirm, and only when the tap
/// would remove an existing mark — marking a place never asks, and the
/// မရောက်ဖူး tab keeps its one-tap toggle.
bool shouldConfirmPlaceUnmark({
  required PlaceStateFilter tab,
  required bool currentlyMarked,
}) =>
    currentlyMarked &&
    (tab == PlaceStateFilter.wantToGo || tab == PlaceStateFilter.visited);

/// Whether [place] may appear as an Explore / recommended card at all.
///
/// Trip points are not places the user added, so they never belong in
/// the recommended list — in any tab: auto route waypoints
/// (`local-from-<post>-<i>`, sampled GPS/track points of a shared
/// trip) and recommended-place snapshots picked into a trip. New data
/// keeps them embedded in their trip unit (route waypoints); this
/// filter also catches legacy individual copies and their synced
/// server copies, which keep the same id as clientId. Genuine
/// user-added custom places, community places and catalog/recommended
/// places pass. The recommended card itself comes from the server
/// dataset, so excluding a snapshot copy loses nothing.
bool isExploreCardPlace(Pagoda place) => !place.isTripPoint;

/// State + kind, applied together (AND) on top of the city and search
/// filtering Explore already does per source: catalog places come from the
/// selected city's data, custom places from that city's journey, and
/// community places from `sharedPlaces(cityId:, kind:)`.
bool placeMatchesFilters(
  Pagoda place, {
  required UserJourney? journey,
  required PlaceStateFilter state,
  required PlaceKind? kind,
}) {
  if (!isExploreCardPlace(place)) return false;
  if (kind != null && place.kind != kind) return false;
  return placeMatchesState(place, journey, state);
}

/// Want-to-go / visited marks gathered across every city's journey.
///
/// Marks are stored per city, and Explore cards can mark a recommended
/// place in any city/country (Yangon, Bangkok, Prague, …), not just
/// the selected city or Bagan. Saved-places / records surfaces must
/// therefore read every journey, or a mark made in another city looks
/// like the button did nothing. [preferredCityId] (the selected city)
/// comes first; ids are newest-first per journey and de-duplicated.
class JourneyMarks {
  const JourneyMarks({
    required this.visitedIds,
    required this.favoriteIds,
    required this.customPlaces,
  });

  final List<String> visitedIds;
  final List<String> favoriteIds;

  /// Custom places + recommended snapshots from every journey, so a
  /// marked `recommended-…` id can resolve to a card offline.
  final List<Pagoda> customPlaces;
}

JourneyMarks aggregateJourneyMarks(
  Map<String, UserJourney> journeys, {
  String preferredCityId = '',
}) {
  final ordered = [
    if (journeys.containsKey(preferredCityId)) preferredCityId,
    for (final cityId in journeys.keys)
      if (cityId != preferredCityId) cityId,
  ];
  List<String> ids(Set<String> Function(UserJourney journey) pick) {
    final seen = <String>{};
    return [
      for (final cityId in ordered)
        for (final id in pick(journeys[cityId]!).toList().reversed)
          if (seen.add(id)) id,
    ];
  }

  final seenPlaces = <String>{};
  return JourneyMarks(
    visitedIds: ids((journey) => journey.visitedPlaceIds),
    favoriteIds: ids((journey) => journey.favoritePlaceIds),
    customPlaces: [
      for (final cityId in ordered)
        for (final raw in journeys[cityId]!.customPlaces)
          if (raw['id'] is String && seenPlaces.add(raw['id'] as String))
            Pagoda.fromLocalJson(raw),
    ],
  );
}

/// Resolve marked ids to places: catalog first (Bagan pagodas), then
/// [extra] — custom places, recommended snapshots and the cached
/// recommended dataset bridged with `RecommendedPlace.toPagoda`, which
/// is how a marked place from any other city/country shows up.
List<Pagoda> resolveMarkedPlaces(
  BaganData data,
  Iterable<String> ids, {
  Iterable<Pagoda> extra = const [],
}) => data.uniquePlaces(ids, extra: extra);
