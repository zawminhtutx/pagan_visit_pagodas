import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_log_detail_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_tracking_page.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';

class TripLogsPage extends StatefulWidget {
  const TripLogsPage({super.key, required this.data, this.routeId});

  final BaganData data;
  final String? routeId;

  @override
  State<TripLogsPage> createState() => _TripLogsPageState();
}

class _TripLogsPageState extends State<TripLogsPage> {
  final _store = JourneyStore();
  late Future<UserJourney> _journey = _store.load();

  void _refresh() => setState(() {
    _journey = _store.load();
  });

  List<Pagoda> _placesFor(TravelRoute route, UserJourney journey) {
    final extras = journey.customPlaces.map(Pagoda.fromLocalJson).toList();
    return widget.data.uniquePlaces(route.placeIds, extra: extras);
  }

  TravelRoute? _routeOf(TripLog log, UserJourney journey) {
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

  Future<void> _open(TripLog log, UserJourney journey) async {
    final route = _routeOf(log, journey);
    if (route == null) return;
    if (log.isOpen) {
      await LiveTripTracker.instance.attach(log, cityId: _store.cityId);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TripTrackingPage(
            route: route,
            places: _placesFor(route, journey),
          ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TripLogDetailPage(
            log: log,
            route: route,
            data: widget.data,
          ),
        ),
      );
    }
    _refresh();
  }

  Future<void> _delete(TripLog log) async {
    final ok = await confirmAction(
      context,
      title: 'ဤခရီးမှတ်တမ်း ဖျက်မည်လား',
      message: '${log.routeName} နှင့် ပုံ/ဗီဒီယိုများကို ဖျက်မည်။',
    );
    if (!ok) return;
    if (LiveTripTracker.instance.log?.id == log.id) {
      await LiveTripTracker.instance.discard();
    }
    await _store.removeTripLog(log.id);
    _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<UserJourney>(
    future: _journey,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }
      final journey = snapshot.data!;
      final logs = [
        for (final log in journey.tripLogs.reversed)
          if (widget.routeId == null || log.routeId == widget.routeId) log,
      ];
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.routeId == null ? 'ခရီးထွက်မှတ်တမ်း' : 'ဤခရီးစဉ်မှတ်တမ်း'),
        ),
        body: logs.isEmpty
            ? const Center(child: Text('ခရီးထွက်မှတ်တမ်း မရှိသေးပါ။'))
            : ListView.separated(
                itemCount: logs.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final log = logs[index];
                  final when = log.startedAt;
                  final date =
                      '${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}';
                  return ListTile(
                    leading: CircleAvatar(child: Icon(log.mode.icon)),
                    title: Text(log.routeName),
                    subtitle: Text(
                      [
                        log.mode.label,
                        date,
                        TripLog.formatClock(
                          log.movingDurationAt(log.endedAt ?? DateTime.now()),
                        ),
                        TripLog.formatKm(log.distanceMeters),
                        if (log.media.isNotEmpty) 'မီဒီယာ ${log.media.length}',
                        if (log.isOpen) 'ဆက်လုပ်ရန်',
                      ].join('  •  '),
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      tooltip: 'ဖျက်ရန်',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(log),
                    ),
                    onTap: () => _open(log, journey),
                  );
                },
              ),
      );
    },
  );
}
