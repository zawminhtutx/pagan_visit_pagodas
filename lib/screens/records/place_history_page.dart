import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/places/add_custom_place_page.dart';
import 'package:bagan_pilgrimage/screens/places/place_detail_page.dart';

class PlaceHistoryPage extends StatefulWidget {
  const PlaceHistoryPage({
    super.key,
    required this.title,
    required this.data,
    required this.favorites,
  });
  final String title;
  final BaganData data;
  final bool favorites;

  @override
  State<PlaceHistoryPage> createState() => _PlaceHistoryPageState();
}

class _PlaceHistoryPageState extends State<PlaceHistoryPage> {
  final _store = JourneyStore();
  late Future<UserJourney> _journey = _store.load();

  void _refresh() => setState(() {
    _journey = _store.load();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<UserJourney>(
    future: _journey,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return Scaffold(
          appBar: AppBar(title: Text(widget.title)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      final journey = snapshot.data!;
      final extras = journey.customPlaces.map(Pagoda.fromLocalJson);
      final ids = widget.favorites
          ? journey.favoritePlaceIds
          : journey.visitedPlaceIds;
      final places = widget.data
          .uniquePlaces(ids.toList().reversed, extra: extras)
          .where((place) => !place.isTripPoint)
          .toList();
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: places.isEmpty
            ? Center(
                child: Text(
                  widget.favorites
                      ? 'သိမ်းထားသောနေရာ မရှိသေးပါ။'
                      : 'မှတ်ထားသောနေရာ မရှိသေးပါ။',
                ),
              )
            : ListView.separated(
                itemCount: places.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final place = places[index];
                  return ListTile(
                    leading: Icon(place.kind.icon, color: place.kind.color),
                    title: Text(place.mmName),
                    subtitle: Text(
                      [
                        place.kind.label,
                        if (place.engName.isNotEmpty) place.engName,
                      ].join('  •  '),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (place.isCustom)
                          IconButton(
                            tooltip: 'ပြင်ဆင်ရန်',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () async {
                              final result = await Navigator.of(context)
                                  .push<Map<String, dynamic>>(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          AddCustomPlacePage(existing: place),
                                    ),
                                  );
                              if (result == null) return;
                              await _store.updateCustomPlace(
                                journey,
                                result,
                              );
                              _refresh();
                            },
                          ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PlaceDetailPage(place: place),
                        ),
                      );
                      _refresh();
                    },
                  );
                },
              ),
      );
    },
  );
}
