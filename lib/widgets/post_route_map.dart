import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';

class PostRouteMap extends StatelessWidget {
  const PostRouteMap({
    super.key,
    required this.path,
    this.stops = const [],
    this.height = 220,
    this.onTap,
  });

  final List<PostPathPoint> path;
  final List<ItineraryStop> stops;
  final double height;

  /// When set (post cards), the whole map is one tap target with a
  /// ripple that opens the post detail. The map itself is
  /// IgnorePointer, so without this overlay a tap on the route —
  /// the largest area of a trip post card — gives no feedback at
  /// all and looks like the post cannot be opened.
  final VoidCallback? onTap;

  List<LatLng> get _line {
    if (path.isNotEmpty) {
      return [
        for (final point in path)
          if (point.isValid) LatLng(point.latitude, point.longitude),
      ];
    }
    return [
      for (final stop in stops)
        if (stop.hasLocation) LatLng(stop.latitude!, stop.longitude!),
    ];
  }

  List<(LatLng, String)> get _markers {
    final labeled = <(LatLng, String)>[];
    for (var i = 0; i < stops.length; i++) {
      final stop = stops[i];
      if (!stop.hasLocation) continue;
      labeled.add((LatLng(stop.latitude!, stop.longitude!), '${i + 1}'));
    }
    if (labeled.isNotEmpty) return labeled;
    final line = _line;
    if (line.isEmpty) return const [];
    if (line.length == 1) return [(line.first, '•')];
    return [(line.first, 'S'), (line.last, 'E')];
  }

  @override
  Widget build(BuildContext context) {
    final line = _line;
    if (line.isEmpty) return const SizedBox.shrink();
    final markers = _markers;
    final theme = Theme.of(context);
    final pinOnly = line.length == 1;
    final map = SizedBox(
      height: height,
      child: IgnorePointer(
        child: FlutterMap(
          options: pinOnly
              ? MapOptions(
                  initialCenter: line.first,
                  initialZoom: 15,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                )
              : MapOptions(
                  initialCameraFit: CameraFit.coordinates(
                    coordinates: line,
                    padding: const EdgeInsets.all(36),
                    maxZoom: 16,
                  ),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
          children: [
            MapBasemap.layer(satellite: false),
            if (!pinOnly)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: line,
                    strokeWidth: 4.5,
                    color: theme.colorScheme.primary,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                for (final item in markers)
                  Marker(
                    point: item.$1,
                    width: pinOnly ? 36 : 26,
                    height: pinOnly ? 36 : 26,
                    child: pinOnly
                        ? Icon(
                            Icons.location_on,
                            color: theme.colorScheme.primary,
                            size: 34,
                          )
                        : CircleAvatar(
                            radius: 13,
                            backgroundColor: theme.colorScheme.primary,
                            child: Text(
                              item.$2,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (onTap == null) return map;
    return Stack(
      children: [
        map,
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(onTap: onTap),
          ),
        ),
      ],
    );
  }
}
