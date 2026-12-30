import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/place_photo.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// What the user picked in the place drawer. The sheet itself only
/// pops with the choice; the calling screen (Map, Explore, custom
/// trip picker…) performs it, so navigation stays with the owner.
enum PlaceGalleryAction { primary, secondary }

/// Google-Maps-style bottom drawer for a place: horizontal photo
/// gallery (tap a photo for the full-screen viewer), name, city /
/// meta line, snippet and the caller's actions (Directions /
/// Details on Map + Explore, Add-to-trip in the picker).
///
/// Returns the chosen action, or null when dismissed.
Future<PlaceGalleryAction?> showPlaceGallerySheet(
  BuildContext context, {
  required String title,
  String subtitle = '',
  String snippet = '',
  List<PlacePhoto> photos = const [],
  String? primaryLabel,
  IconData primaryIcon = Icons.directions,
  String? secondaryLabel,
  IconData secondaryIcon = Icons.info_outline,
}) {
  return showModalBottomSheet<PlaceGalleryAction>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Brand.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Brand.terracotta.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF3E2A20),
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 16,
                                color: Brand.terracotta,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: Brand.terracotta,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(
                      sheetContext,
                    ).closeButtonTooltip,
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close, color: Brand.terracotta),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PlacePhotoGallery(photos: photos, title: title),
              if (snippet.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  snippet,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                ),
              ],
              if (primaryLabel != null || secondaryLabel != null) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (primaryLabel != null)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => Navigator.of(
                            sheetContext,
                          ).pop(PlaceGalleryAction.primary),
                          icon: Icon(primaryIcon, size: 19),
                          label: Text(primaryLabel),
                          style: FilledButton.styleFrom(
                            backgroundColor: Brand.terracotta,
                            foregroundColor: Brand.cream,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    if (primaryLabel != null && secondaryLabel != null)
                      const SizedBox(width: 10),
                    if (secondaryLabel != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(
                            sheetContext,
                          ).pop(PlaceGalleryAction.secondary),
                          icon: Icon(secondaryIcon, size: 19),
                          label: Text(secondaryLabel),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Brand.terracotta,
                            side: BorderSide(
                              color: Brand.terracotta.withValues(alpha: 0.55),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

/// Horizontal photo strip with per-photo credit captions. Tapping a
/// photo opens [PlacePhotoViewerPage] on that photo. With no photos
/// it shows one terracotta placeholder tile instead of collapsing,
/// so the drawer shape stays the same for photo-less places.
class PlacePhotoGallery extends StatelessWidget {
  const PlacePhotoGallery({
    super.key,
    required this.photos,
    required this.title,
    this.height = 168,
  });

  final List<PlacePhoto> photos;
  final String title;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Brand.terracotta, Color(0xFFC25E33)],
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.photo_library_outlined,
              size: 36,
              color: Brand.gold,
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.noPlacePhotos,
              style: const TextStyle(
                color: Brand.cream,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final photo = photos[index];
          final width = photos.length == 1
              ? MediaQuery.sizeOf(context).width - 32
              : height * 1.35;
          return GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PlacePhotoViewerPage(
                  photos: photos,
                  initialIndex: index,
                  title: title,
                ),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Image.network(
                    photo.url,
                    width: width,
                    height: height,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: width,
                      height: height,
                      color: Brand.terracotta.withValues(alpha: 0.16),
                      child: const Icon(
                        Icons.image_not_supported_outlined,
                        size: 32,
                        color: Brand.terracotta,
                      ),
                    ),
                  ),
                  if (photo.credit.isNotEmpty)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 14, 10, 7),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xB3000000)],
                          ),
                        ),
                        child: Text(
                          photo.credit,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  if (photos.length > 1)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x99000000),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${index + 1}/${photos.length}',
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
            ),
          );
        },
      ),
    );
  }
}

/// Single full-screen photo viewer: swipe between photos, pinch to
/// zoom one photo, credit caption and a close button.
class PlacePhotoViewerPage extends StatefulWidget {
  const PlacePhotoViewerPage({
    super.key,
    required this.photos,
    required this.title,
    this.initialIndex = 0,
  });

  final List<PlacePhoto> photos;
  final String title;
  final int initialIndex;

  @override
  State<PlacePhotoViewerPage> createState() => _PlacePhotoViewerPageState();
}

class _PlacePhotoViewerPageState extends State<PlacePhotoViewerPage> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photos[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (widget.photos.length > 1)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  '${_index + 1} / ${widget.photos.length}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.photos.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) => InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: Image.network(
                    widget.photos[index].url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.image_not_supported_outlined,
                      size: 48,
                      color: Colors.white54,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (photo.credit.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.photo_camera_outlined,
                      size: 16,
                      color: Brand.gold,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        photo.credit,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
