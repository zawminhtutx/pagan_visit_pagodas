import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

class MapBasemap {
  static const packageName = 'com.baganpilgrimage.bagan_pilgrimage';
  static const osmUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const satelliteUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  static const streetMaxZoom = 19.0;
  static const satelliteMaxZoom = 17.0;

  static double maxZoomFor(bool satellite) =>
      satellite ? satelliteMaxZoom : streetMaxZoom;

  static void clampZoom(MapController controller, {required bool satellite}) {
    final max = maxZoomFor(satellite);
    final camera = controller.camera;
    if (camera.zoom > max) {
      controller.move(camera.center, max);
    }
  }

  static TileLayer layer({required bool satellite}) => TileLayer(
    key: ValueKey(satellite),
    urlTemplate: satellite ? satelliteUrl : osmUrl,
    userAgentPackageName: packageName,
    maxNativeZoom: maxZoomFor(satellite).round(),
    maxZoom: maxZoomFor(satellite),
  );

  static String attribution(bool satellite) => satellite
      ? '© Esri, Maxar, Earthstar Geographics'
      : '© OpenStreetMap contributors';
}

class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key, required this.satellite});
  final bool satellite;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Text(
        MapBasemap.attribution(satellite),
        style: const TextStyle(fontSize: 10),
      ),
    ),
  );
}
