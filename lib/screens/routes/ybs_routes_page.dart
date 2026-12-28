import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/community.dart';
import 'package:bagan_pilgrimage/models/ybs.dart';
import 'package:bagan_pilgrimage/screens/community/community_section.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';

/// Yangon YBS bus routes: browse lines, see route polyline + stops on map.
/// Any logged-in user can use this; guests are prompted to log in.
class YbsRoutesPage extends StatefulWidget {
  const YbsRoutesPage({super.key});

  @override
  State<YbsRoutesPage> createState() => _YbsRoutesPageState();
}

class _YbsRoutesPageState extends State<YbsRoutesPage> {
  late Future<List<YbsRouteSummary>> _routes = ApiClient.instance.ybsRoutes();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    if (!ApiClient.instance.isLoggedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('YBS ယာဉ်လိုင်းများ')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'YBS ယာဉ်လိုင်းများ သုံးရန် အရင် Login ဝင်ပါ။',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('YBS ယာဉ်လိုင်းများ')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SearchBar(
              hintText: 'လိုင်းနံပါတ် / မှတ်တိုင် ရှာရန်',
              leading: const Icon(Icons.search),
              onChanged: (value) => setState(() {
                _query = value;
                _routes = ApiClient.instance.ybsRoutes(query: value);
              }),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<YbsRouteSummary>>(
              future: _routes,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'YBS အချက်အလက် မရသေးပါ။\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final routes = snapshot.data ?? const [];
                if (routes.isEmpty) {
                  return const Center(child: Text('လိုင်း မတွေ့ပါ။'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: routes.length + 1,
                  itemBuilder: (context, index) {
                    if (index == routes.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'Data: Yangon-Bus-Data (Apache-2.0), 2017 community '
                          'data — လမ်းကြောင်းများ ပြောင်းလဲနိုင်ပါသည်။',
                          textAlign: TextAlign.center,
                        ),
                      );
                    }
                    final route = routes[index];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${route.id}')),
                        title: Text('YBS ${route.id}'),
                        subtitle: Text(
                          '${route.from} → ${route.to}\n'
                          'မှတ်တိုင် ${route.stopCount} ခု',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => YbsRouteDetailPage(routeId: route.id),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class YbsRouteDetailPage extends StatefulWidget {
  const YbsRouteDetailPage({super.key, required this.routeId});

  final int routeId;

  @override
  State<YbsRouteDetailPage> createState() => _YbsRouteDetailPageState();
}

class _YbsRouteDetailPageState extends State<YbsRouteDetailPage> {
  late final Future<YbsRouteDetail> _detail = ApiClient.instance.ybsRoute(
    widget.routeId,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('YBS ${widget.routeId}')),
      body: FutureBuilder<YbsRouteDetail>(
        future: _detail,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(child: Text('မရသေးပါ။\n${snapshot.error ?? ''}'));
          }
          final route = snapshot.data!;
          final points = [for (final line in route.lines) ...line];
          return Column(
            children: [
              SizedBox(
                height: 320,
                child: FlutterMap(
                  options: MapOptions(
                    initialCameraFit: points.isEmpty
                        ? null
                        : CameraFit.coordinates(
                            coordinates: points,
                            padding: const EdgeInsets.all(32),
                          ),
                    initialCenter: const LatLng(16.8409, 96.1735),
                    initialZoom: 11,
                  ),
                  children: [
                    MapBasemap.layer(satellite: false),
                    PolylineLayer(
                      polylines: [
                        for (final line in route.lines)
                          if (line.length > 1)
                            Polyline(
                              points: line,
                              strokeWidth: 4,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        for (final stop in route.stops)
                          Marker(
                            point: stop.point,
                            width: 18,
                            height: 18,
                            child: const Icon(
                              Icons.directions_bus,
                              size: 16,
                              color: Colors.deepOrange,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${route.from} → ${route.to} · မှတ်တိုင် ${route.stops.length} ခု',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (var index = 0; index < route.stops.length; index++)
                      ListTile(
                        leading: CircleAvatar(child: Text('${index + 1}')),
                        title: Text(route.stops[index].name),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      child: CommunitySection(
                        key: ValueKey('community-ybs-${route.id}'),
                        targetType: CommunityTarget.ybsRoute,
                        targetId: '${route.id}',
                        targetTitle: 'YBS ${route.id}',
                        initialName: '${route.from} → ${route.to}',
                        initialFrom: route.from,
                        initialTo: route.to,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
