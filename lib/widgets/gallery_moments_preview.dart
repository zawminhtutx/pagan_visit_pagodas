import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/services/gallery_moments.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

enum GalleryPreviewAction { add, skip, manual }

class GalleryPreviewChoice {
  const GalleryPreviewChoice({
    required this.action,
    this.included = const [],
    this.removedAssetIds = const [],
  });

  final GalleryPreviewAction action;

  /// Candidates kept for import (action == add).
  final List<GalleryCandidate> included;

  /// Candidates removed with "-": persisted as exclusions so they
  /// stay out of replay/post/Clip and are not offered again.
  final List<String> removedAssetIds;
}

/// Relive-style preview before finishing/posting: gallery
/// photos/videos taken during the trip, each with a "-" button to
/// remove it. Confirming adds only the kept ones; Skip adds none
/// (and does not exclude them — a later scan may offer them again).
/// Denied permission shows the explanation with manual-attach and
/// settings fallbacks instead of a grid.
Future<GalleryPreviewChoice?> showGalleryMomentsPreview(
  BuildContext context, {
  required GalleryScanResult scan,
}) {
  return showModalBottomSheet<GalleryPreviewChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _GalleryMomentsPreview(scan: scan),
  );
}

class _GalleryMomentsPreview extends StatefulWidget {
  const _GalleryMomentsPreview({required this.scan});

  final GalleryScanResult scan;

  @override
  State<_GalleryMomentsPreview> createState() =>
      _GalleryMomentsPreviewState();
}

class _GalleryMomentsPreviewState extends State<_GalleryMomentsPreview> {
  late final GalleryMomentSelection _selection = GalleryMomentSelection(
    widget.scan.candidates,
  );

  void _finish(GalleryPreviewAction action) {
    Navigator.of(context).pop(
      GalleryPreviewChoice(
        action: action,
        included: action == GalleryPreviewAction.add
            ? _selection.included
            : const [],
        removedAssetIds: _selection.removedAssetIds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scan = widget.scan;
    final denied = scan.status == GalleryScanStatus.denied;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Brand.gold, Brand.terracotta],
                    ),
                  ),
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: Brand.cream,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.galleryAutoTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!denied)
                  Chip(
                    label: Text('${_selection.included.length}'),
                    backgroundColor: Brand.cream,
                    side: BorderSide(
                      color: Brand.gold.withValues(alpha: 0.55),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              denied ? l10n.galleryAutoDeniedHint : l10n.galleryAutoHint,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            if (scan.status == GalleryScanStatus.limited) ...[
              const SizedBox(height: 8),
              Text(
                l10n.galleryAutoLimitedHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Brand.terracotta,
                  height: 1.35,
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () async {
                    await GalleryMoments.presentLimited();
                  },
                  child: const Text('Select more'),
                ),
              ),
            ],
            if (scan.truncated) ...[
              const SizedBox(height: 8),
              Text(
                l10n.galleryAutoTruncated,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (!denied) ...[
              const SizedBox(height: 14),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                  itemCount: _selection.included.length,
                  itemBuilder: (context, index) {
                    final candidate = _selection.included[index];
                    return _CandidateTile(
                      candidate: candidate,
                      asset: scan.assetsById[candidate.assetId],
                      onRemove: () =>
                          setState(() => _selection.remove(candidate.assetId)),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (denied) ...[
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: () => _finish(GalleryPreviewAction.manual),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Add manually'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.terracotta,
                    foregroundColor: Brand.cream,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => GalleryMoments.openSettings(),
                      child: const Text('Open settings'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _finish(GalleryPreviewAction.skip),
                      child: const Text('Skip'),
                    ),
                  ),
                ],
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed: () => _finish(GalleryPreviewAction.skip),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text('Skip'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: _selection.isEmpty
                            ? () => _finish(GalleryPreviewAction.skip)
                            : () => _finish(GalleryPreviewAction.add),
                        style: FilledButton.styleFrom(
                          backgroundColor: Brand.terracotta,
                          foregroundColor: Brand.cream,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          _selection.isEmpty
                              ? 'Continue'
                              : 'Add ${_selection.included.length}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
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
  }
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({
    required this.candidate,
    required this.asset,
    required this.onRemove,
  });

  final GalleryCandidate candidate;
  final AssetEntity? asset;
  final VoidCallback onRemove;

  String get _timeLabel {
    final at = candidate.capturedAt;
    return '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: Brand.cream,
            child: asset == null
                ? Icon(
                    candidate.isVideo
                        ? Icons.videocam_outlined
                        : Icons.image_outlined,
                    color: Brand.terracotta,
                  )
                : FutureBuilder<Uint8List?>(
                    future: asset!.thumbnailDataWithSize(
                      const ThumbnailSize(240, 240),
                    ),
                    builder: (context, snapshot) {
                      final bytes = snapshot.data;
                      if (bytes == null || bytes.isEmpty) {
                        return Icon(
                          candidate.isVideo
                              ? Icons.videocam_outlined
                              : Icons.image_outlined,
                          color: Brand.terracotta,
                        );
                      }
                      return Image.memory(bytes, fit: BoxFit.cover);
                    },
                  ),
          ),
          if (candidate.isVideo)
            const Center(
              child: Icon(
                Icons.play_circle_fill,
                color: Colors.white,
                size: 30,
              ),
            ),
          Positioned(
            left: 6,
            bottom: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  _timeLabel,
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: Material(
              color: Brand.terracotta,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const SizedBox(
                  width: 30,
                  height: 30,
                  child: Icon(Icons.remove, color: Brand.cream, size: 20),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
