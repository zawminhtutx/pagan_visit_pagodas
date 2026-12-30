import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/explore/place_filter.dart';
import 'package:bagan_pilgrimage/screens/places/add_custom_place_page.dart';
import 'package:bagan_pilgrimage/widgets/journey_tiles.dart';

class SavedPlacesPage extends StatefulWidget {
  const SavedPlacesPage({super.key, required this.data});
  final BaganData data;

  @override
  State<SavedPlacesPage> createState() => _SavedPlacesPageState();
}

class _SavedPlacesPageState extends State<SavedPlacesPage> {
  final _store = JourneyStore();
  late Future<({AppUserData app, RecommendedPlacesData? recommended})>
  _loadFuture = _load();

  /// Marks live per city and Explore can mark a recommended place in
  /// any city/country, so read every journey — not just the selected
  /// city's — plus the cached recommended dataset, which is how a
  /// marked Yangon/Bangkok/Prague place (id `recommended-…`, in no
  /// catalog) resolves here like a Bagan catalog place does.
  Future<({AppUserData app, RecommendedPlacesData? recommended})>
  _load() async {
    final app = await JourneyStore.loadApp();
    RecommendedPlacesData? recommended;
    try {
      recommended = await RecommendedPlacesStore.load();
    } catch (_) {
      // Snapshots stored with the marks still resolve offline.
    }
    return (app: app, recommended: recommended);
  }

  void _refresh() => setState(() {
    _loadFuture = _load();
  });

  JourneyStore _storeFor(Pagoda place) =>
      JourneyStore(place.cityId.isEmpty ? null : place.cityId);

  Future<void> _edit(Pagoda place) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => AddCustomPlacePage(existing: place),
      ),
    );
    if (result == null) return;
    final store = _storeFor(place);
    await store.updateCustomPlace(await store.load(), result);
    _refresh();
  }

  Future<void> _delete(Pagoda place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${place.mmName} ကို ဖျက်မည်လား'),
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
    if (confirmed == true) {
      final store = _storeFor(place);
      await store.removeCustomPlace(await store.load(), place.id);
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<({AppUserData app, RecommendedPlacesData? recommended})>(
        future: _loadFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Scaffold(
              appBar: AppBar(title: Text(context.l10n.savedPlacesTitle)),
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          final isMy = Localizations.localeOf(context).languageCode == 'my';
          final marks = aggregateJourneyMarks(
            snapshot.data!.app.cities,
            preferredCityId: _store.cityId,
          );
          final extra = [
            for (final place
                in snapshot.data!.recommended?.places ??
                    const <RecommendedPlace>[])
              place.toPagoda(isMy: isMy),
            ...marks.customPlaces,
          ];
          final visited = resolveMarkedPlaces(
            widget.data,
            marks.visitedIds,
            extra: extra,
          );
          final favorites = resolveMarkedPlaces(
            widget.data,
            marks.favoriteIds,
            extra: extra,
          );
          // Auto-generated GPS route waypoints are not places the user
          // saved; they only back the saved route's map. Keep them out
          // of the custom list (visited/favorites above only contain
          // them if the user explicitly marked them). Recommended
          // snapshots likewise only back marked-place resolution.
          final userCustomPlaces = [
            for (final place in marks.customPlaces)
              if (!place.isAutoRouteWaypoint && !place.isRecommendedSnapshot)
                place,
          ];
          return Scaffold(
            appBar: AppBar(title: Text(context.l10n.savedPlacesTitle)),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                JourneySection(
                  title: 'မှတ်ထားသော နေရာများ',
                  places: visited,
                  onChanged: _refresh,
                  onEdit: _edit,
                  onDelete: _delete,
                ),
                const SizedBox(height: 20),
                JourneySection(
                  title: 'ကိုယ်တိုင် မှတ်ထားသော နေရာများ',
                  places: userCustomPlaces,
                  onChanged: _refresh,
                  onEdit: _edit,
                  onDelete: _delete,
                ),
                const SizedBox(height: 20),
                JourneySection(
                  title: 'သိမ်းထားသောနေရာများ',
                  places: favorites,
                  onChanged: _refresh,
                  onEdit: _edit,
                ),
              ],
            ),
          );
        },
      );
}
