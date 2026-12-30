import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';
import 'package:bagan_pilgrimage/services/profile_photo.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';

/// Where each moment pin sits: its capture location when known,
/// otherwise spread along the route (by capture time when the path
/// is timestamped, else evenly by order) so a moment without GPS
/// still appears on the map instead of disappearing. Pure, for
/// tests. Returns one point per media item, or null when there is
/// no route to place it on.
List<LatLng?> momentPinPoints(List<PostMedia> media, List<LatLng> line) {
  return [
    for (var i = 0; i < media.length; i++)
      if (media[i].hasLocation)
        LatLng(media[i].latitude!, media[i].longitude!)
      else if (line.isEmpty)
        null
      else if (line.length == 1)
        line.first
      else
        line[((media.length == 1 ? 0.5 : i / (media.length - 1)) *
                (line.length - 1))
            .round()],
  ];
}

class PostRouteMap extends StatelessWidget {
  const PostRouteMap({
    super.key,
    required this.path,
    this.stops = const [],
    this.height = 220,
    this.onTap,
    this.moments = const [],
    this.onMomentTap,
    this.satellite = false,
  });

  final List<PostPathPoint> path;
  final List<ItineraryStop> stops;
  final double height;

  /// Photo/video moments pinned on the route. Pins render even
  /// when the thumbnail fails to load (icon underneath), so a dead
  /// server file never makes the moment vanish from the map.
  final List<PostMedia> moments;

  /// Tap on a moment pin (index into [moments]); opens the viewer.
  /// When set, pins receive taps and the whole-map [onTap] overlay
  /// is dropped (post detail). On cards [onTap] stays and a pin tap
  /// opens the detail, where pins are tappable.
  final ValueChanged<int>? onMomentTap;

  /// Satellite basemap (Create Video preview card); street otherwise.
  final bool satellite;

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
    var line = _line;
    if (line.isEmpty) {
      // No route, but located moments still deserve a map.
      line = [
        for (final item in moments)
          if (item.hasLocation) LatLng(item.latitude!, item.longitude!),
      ];
      if (line.isEmpty) return const SizedBox.shrink();
    }
    final markers = _markers;
    final theme = Theme.of(context);
    final pinOnly = line.length == 1;
    final pinPoints = momentPinPoints(moments, line);
    final fitPoints = [
      ...line,
      for (final point in pinPoints)
        if (point != null) point,
    ];
    final map = SizedBox(
      height: height,
      child: IgnorePointer(
        ignoring: onMomentTap == null,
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
                    coordinates: fitPoints,
                    padding: const EdgeInsets.all(36),
                    maxZoom: 16,
                  ),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
          children: [
            MapBasemap.layer(satellite: satellite),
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
                for (var i = 0; i < moments.length; i++)
                  if (pinPoints[i] != null)
                    Marker(
                      point: pinPoints[i]!,
                      width: 40,
                      height: 40,
                      child: GestureDetector(
                        onTap: onMomentTap == null
                            ? null
                            : () => onMomentTap!(i),
                        child: _MomentMapPin(media: moments[i]),
                      ),
                    ),
              ],
            ),
          ],
        ),
      ),
    );
    if (onTap == null || onMomentTap != null) return map;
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

/// Round moment pin: thumbnail when it loads, camera/videocam icon
/// underneath so the pin is always visible even if the server file
/// is dead.
class _MomentMapPin extends StatelessWidget {
  const _MomentMapPin({required this.media});

  final PostMedia media;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final thumb = media.isVideo ? null : ProfilePhoto.provider(media.url);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        shape: BoxShape.circle,
        border: Border.all(color: theme.colorScheme.primary, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Icon(
                media.isVideo ? Icons.videocam : Icons.photo_camera,
                size: 18,
                color: theme.colorScheme.primary,
              ),
            ),
            if (thumb != null)
              Image(
                image: thumb,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            if (media.isVideo)
              const Center(
                child: Icon(
                  Icons.play_circle_fill,
                  size: 20,
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
