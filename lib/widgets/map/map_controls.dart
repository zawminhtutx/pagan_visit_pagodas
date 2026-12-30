import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';

class MapZoomButtons extends StatelessWidget {
  const MapZoomButtons({
    super.key,
    required this.onZoomIn,
    required this.onZoomOut,
  });
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FloatingActionButton.small(
        heroTag: 'route-zoom-in',
        tooltip: 'ချဲ့ကြည့်ရန်',
        onPressed: onZoomIn,
        child: const Icon(Icons.add),
      ),
      const SizedBox(height: 8),
      FloatingActionButton.small(
        heroTag: 'route-zoom-out',
        tooltip: 'ချုံ့ကြည့်ရန်',
        onPressed: onZoomOut,
        child: const Icon(Icons.remove),
      ),
    ],
  );
}

class FullscreenMapButton extends StatelessWidget {
  const FullscreenMapButton({
    super.key,
    required this.fullscreen,
    required this.onPressed,
    this.heroTag = 'route-fullscreen',
  });
  final bool fullscreen;
  final VoidCallback onPressed;
  final Object heroTag;

  @override
  Widget build(BuildContext context) => FloatingActionButton.small(
    heroTag: heroTag,
    tooltip: fullscreen ? 'မူလအရွယ် ပြန်ကြည့်ရန်' : 'မြေပုံ အပြည့်ကြည့်ရန်',
    onPressed: onPressed,
    child: Icon(fullscreen ? Icons.fullscreen_exit : Icons.fullscreen),
  );
}

class SatelliteToggleButton extends StatelessWidget {
  const SatelliteToggleButton({
    super.key,
    required this.satellite,
    required this.onPressed,
    required this.heroTag,
  });
  final bool satellite;
  final VoidCallback onPressed;
  final Object heroTag;

  @override
  Widget build(BuildContext context) => FloatingActionButton.small(
    heroTag: heroTag,
    tooltip: satellite ? context.l10n.streetMap : context.l10n.satelliteMap,
    onPressed: onPressed,
    child: Icon(satellite ? Icons.map : Icons.satellite_alt),
  );
}

class CompassButton extends StatelessWidget {
  const CompassButton({
    super.key,
    required this.rotation,
    required this.onPressed,
  });
  final double rotation;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    elevation: 3,
    color: Theme.of(context).colorScheme.surface,
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onPressed,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Tooltip(
          message: context.l10n.compassNorth,
          child: AnimatedRotation(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            turns: rotation / 360,
            child: const CustomPaint(
              painter: CompassPainter(),
              size: Size(40, 40),
            ),
          ),
        ),
      ),
    ),
  );
}

class CompassPainter extends CustomPainter {
  const CompassPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 4;
    final ring = Paint()
      ..color = const Color(0xff5c4033)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(center, radius, ring);

    final north = ui.Path()
      ..moveTo(center.dx, center.dy - radius + 2)
      ..lineTo(center.dx - 5, center.dy)
      ..lineTo(center.dx + 5, center.dy)
      ..close();
    final south = ui.Path()
      ..moveTo(center.dx, center.dy + radius - 2)
      ..lineTo(center.dx - 5, center.dy)
      ..lineTo(center.dx + 5, center.dy)
      ..close();
    canvas.drawPath(north, Paint()..color = const Color(0xffc62828));
    canvas.drawPath(south, Paint()..color = const Color(0xff90a4ae));

    final text = TextPainter(
      text: const TextSpan(
        text: 'N',
        style: TextStyle(
          color: Color(0xffc62828),
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(center.dx - text.width / 2, 1));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The standard map-control trio — satellite toggle, compass
/// (သံလိုက်အိမ်မြှောင်, tap resets north) and my-location — as one
/// 40px column with the #137 spacing, so every map screen shows
/// the same controls in the same order. Screens position it
/// clear of their own search / cards / Start button.
class MapControlsColumn extends StatelessWidget {
  const MapControlsColumn({
    super.key,
    required this.satellite,
    required this.onSatelliteToggle,
    required this.rotation,
    required this.onCompass,
    required this.onMyLocation,
    required this.heroPrefix,
    this.locating = false,
  });

  final bool satellite;
  final VoidCallback onSatelliteToggle;

  /// Current map rotation in degrees; the compass needle follows it.
  final double rotation;
  final VoidCallback onCompass;
  final VoidCallback? onMyLocation;

  /// Unique per screen so hero tags never collide between maps.
  final String heroPrefix;
  final bool locating;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SatelliteToggleButton(
        satellite: satellite,
        heroTag: '$heroPrefix-satellite',
        onPressed: onSatelliteToggle,
      ),
      const SizedBox(height: 12),
      CompassButton(rotation: rotation, onPressed: onCompass),
      const SizedBox(height: 12),
      FloatingActionButton.small(
        heroTag: '$heroPrefix-my-location',
        tooltip: context.l10n.currentLocation,
        onPressed: locating ? null : onMyLocation,
        child: locating
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.my_location),
      ),
    ],
  );
}
