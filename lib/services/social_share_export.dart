/// Export formats for sharing a trip blog/card to social apps.
/// Pure logic (no Flutter) so sizes/watermark/HD rules are testable.
enum SocialShareFormat {
  /// TikTok / Facebook Reels / Stories.
  vertical(label: 'Reels 9:16', width: 1080, height: 1920),
  square(label: 'Square 1:1', width: 1080, height: 1080),
  landscape(label: 'Landscape 16:9', width: 1920, height: 1080),
  portrait(label: 'Portrait 4:5', width: 1080, height: 1350);

  const SocialShareFormat({
    required this.label,
    required this.width,
    required this.height,
  });

  final String label;

  /// Full (Premium HD) export size in pixels.
  final int width;
  final int height;

  double get aspectRatio => width / height;
}

/// Free exports are capped at 720px on the short edge and carry the
/// app watermark (free advertising on TikTok/Facebook); Premium
/// exports full HD with no watermark.
abstract final class SocialShareExport {
  static const appName = 'TravelNote';
  static const freeShortEdge = 720;

  static bool showWatermark({required bool isPremium}) => !isPremium;

  /// Pixel size actually written for [format].
  static ({int width, int height}) exportSize(
    SocialShareFormat format, {
    required bool isPremium,
  }) {
    if (isPremium) return (width: format.width, height: format.height);
    final shortEdge = format.width < format.height
        ? format.width
        : format.height;
    final scale = freeShortEdge / shortEdge;
    return (
      width: (format.width * scale).round(),
      height: (format.height * scale).round(),
    );
  }

  /// RepaintBoundary pixelRatio that yields [exportSize] width from a
  /// card laid out [logicalWidth] logical pixels wide.
  static double pixelRatio(
    SocialShareFormat format, {
    required bool isPremium,
    required double logicalWidth,
  }) {
    if (logicalWidth <= 0) return 1;
    return exportSize(format, isPremium: isPremium).width / logicalWidth;
  }

  static String fileName(
    String tripId,
    SocialShareFormat format, {
    required bool isPremium,
  }) {
    final size = exportSize(format, isPremium: isPremium);
    return 'travelnote-trip-$tripId-${format.name}-'
        '${size.width}x${size.height}.png';
  }

  static String shareText({
    required String title,
    required String distance,
    required String date,
  }) => '$title • $distance • $date\n— $appName';
}
