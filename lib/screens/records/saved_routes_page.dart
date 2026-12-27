import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/routes/create_custom_route_page.dart';
import 'package:bagan_pilgrimage/screens/routes/route_detail_page.dart';

class SavedRoutesPage extends StatefulWidget {
  const SavedRoutesPage({super.key, required this.data});
  final BaganData data;

  @override
  State<SavedRoutesPage> createState() => _SavedRoutesPageState();
}

class _SavedRoutesPageState extends State<SavedRoutesPage> {
  final _store = JourneyStore();
  late Future<UserJourney> _journey = _store.load();

  void _refresh() => setState(() {
    _journey = _store.load();
  });

  Future<void> _edit(UserJourney journey, TravelRoute route) async {
    final extras = journey.customPlaces.map(Pagoda.fromLocalJson).toList();
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => CreateCustomRoutePage(
          data: widget.data,
          extraPlaces: extras,
          existing: route,
        ),
      ),
    );
    if (result == null) return;
    await _store.updateCustomRoute(journey, result);
    _refresh();
  }

  Future<void> _delete(UserJourney journey, TravelRoute route) async {
    final catalog = widget.data.routes.any((item) => item.id == route.id);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ခရီးစဉ်ဖျက်မည်လား'),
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
    if (confirmed != true) return;
    if (catalog) {
      await _store.unsaveRoute(journey, route.id);
    } else {
      await _store.removeCustomRoute(journey, route.id);
    }
    _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<UserJourney>(
    future: _journey,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return Scaffold(
          appBar: AppBar(title: const Text('ရွေးထားသော ခရီးစဉ်များ')),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      final journey = snapshot.data!;
      final customPlaces = journey.customPlaces
          .map(Pagoda.fromLocalJson)
          .toList();
      final routes = [
        for (final route in widget.data.routes)
          if (journey.isRouteSaved(route.id)) route,
        ...journey.customRoutes.map(TravelRoute.fromLocalJson),
      ];
      return Scaffold(
        appBar: AppBar(title: const Text('ရွေးထားသော ခရီးစဉ်များ')),
        body: routes.isEmpty
            ? const Center(child: Text('ရွေးထားသော ခရီးစဉ် မရှိသေးပါ။'))
            : ListView.separated(
                itemCount: routes.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final route = routes[index];
                  final catalog = widget.data.routes.any(
                    (item) => item.id == route.id,
                  );
                  final places = widget.data.uniquePlaces(
                    journey.placeOrderFor(route.id, route.placeIds),
                    extra: customPlaces,
                  );
                  final progress = journey.progressFor(
                    places.map((place) => place.id),
                  );
                  return ListTile(
                    leading: Icon(
                      journey.isActiveRoute(route.id)
                          ? Icons.flag
                          : Icons.route,
                    ),
                    title: Text(route.name),
                    subtitle: Text(
                      '${places.length} နေရာ  •  တိုးတက်မှု ${progress.label}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (route.isCustom)
                          IconButton(
                            tooltip: 'ပြင်ဆင်ရန်',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _edit(journey, route),
                          ),
                        IconButton(
                          tooltip: catalog ? 'ရွေးထားမှုဖျက်ရန်' : 'ဖျက်ရန်',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(journey, route),
                        ),
                      ],
                    ),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RouteDetailPage(
                            route: route,
                            places: places,
                            catalog: catalog,
                          ),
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
