import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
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
  late Future<UserJourney> _journey = _store.load();

  void _refresh() => setState(() {
    _journey = _store.load();
  });

  Future<void> _edit(UserJourney journey, Pagoda place) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => AddCustomPlacePage(existing: place),
      ),
    );
    if (result == null) return;
    await _store.updateCustomPlace(journey, result);
    _refresh();
  }

  Future<void> _delete(UserJourney journey, Pagoda place) async {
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
      await _store.removeCustomPlace(journey, place.id);
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<UserJourney>(
    future: _journey,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return Scaffold(
          appBar: AppBar(title: const Text('မှတ်ထားသော နေရာများ')),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      final journey = snapshot.data!;
      final customPlaces = journey.customPlaces
          .map(Pagoda.fromLocalJson)
          .toList();
      final visited = widget.data.uniquePlaces(
        journey.visitedPlaceIds.toList().reversed,
        extra: customPlaces,
      );
      final favorites = widget.data.uniquePlaces(
        journey.favoritePlaceIds.toList().reversed,
        extra: customPlaces,
      );
      // Auto-generated GPS route waypoints are not places the user
      // saved; they only back the saved route's map. Keep them out of
      // the custom list (visited/favorites above only contain them if
      // the user explicitly marked them).
      final userCustomPlaces = [
        for (final place in customPlaces)
          if (!place.isAutoRouteWaypoint && !place.isRecommendedSnapshot)
            place,
      ];
      return Scaffold(
        appBar: AppBar(title: const Text('မှတ်ထားသော နေရာများ')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            JourneySection(
              title: 'မှတ်ထားသော နေရာများ',
              places: visited,
              onChanged: _refresh,
              onEdit: (place) => _edit(journey, place),
              onDelete: (place) => _delete(journey, place),
            ),
            const SizedBox(height: 20),
            JourneySection(
              title: 'ကိုယ်တိုင် မှတ်ထားသော နေရာများ',
              places: userCustomPlaces,
              onChanged: _refresh,
              onEdit: (place) => _edit(journey, place),
              onDelete: (place) => _delete(journey, place),
            ),
            const SizedBox(height: 20),
            JourneySection(
              title: 'သိမ်းထားသောနေရာများ',
              places: favorites,
              onChanged: _refresh,
              onEdit: (place) => _edit(journey, place),
            ),
          ],
        ),
      );
    },
  );
}
