import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';
import 'package:bagan_pilgrimage/services/trip_blog_style.dart';
import 'package:bagan_pilgrimage/services/trip_media_store.dart';
import 'package:bagan_pilgrimage/widgets/premium_upsell_sheet.dart';
import 'package:bagan_pilgrimage/services/trip_summary.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Shareable trip summary card: cover photo (first photo moment) or
/// a painted route mini-map, trip title/date, distance, duration and
/// places count, in the terracotta/gold/cream heritage style of the
/// start-trip and travel-stats cards. Rendered off the live widget
/// tree into a PNG for the system share sheet — no tile layer, so
/// capture works offline and never waits on map tiles.
class TripShareCard extends StatelessWidget {
  const TripShareCard({
    super.key,
    required this.log,
    required this.places,
    this.template = TripBlogTemplate.heritage,
    this.cover,
  });

  final TripLog log;
  final List<TripVisitedPlace> places;
  final TripBlogTemplate template;

  /// Hand-picked cover; defaults to the best-scored photo
  /// (see TripBlogStyle.coverCandidates), not just the first one.
  final TripMedia? cover;

  List<Color> get _gradient => switch (template) {
    TripBlogTemplate.heritage => const [
      Color(0xFFB8542F),
      Brand.terracotta,
      Color(0xFF7A2E18),
    ],
    TripBlogTemplate.photoJournal => const [
      Color(0xFF3E5C50),
      Color(0xFF2C443B),
      Color(0xFF17251F),
    ],
    TripBlogTemplate.sunset => const [
      Color(0xFF8E2A5C),
      Color(0xFFC75146),
      Color(0xFFE8A04A),
    ],
    TripBlogTemplate.midnight => const [
      Color(0xFF1B2340),
      Color(0xFF2C3A6B),
      Color(0xFF0D1120),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cover = this.cover ?? TripBlogStyle.bestCover(log);
    final route = [for (final point in log.track) point.point];
    return AspectRatio(
      aspectRatio: 4 / 5,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _gradient,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            children: [
              Positioned(
                right: -28,
                top: -28,
                child: Icon(
                  Icons.temple_buddhist,
                  size: 150,
                  color: Brand.gold.withValues(alpha: 0.16),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (cover != null)
                              _CoverPhoto(media: cover)
                            else
                              const ColoredBox(color: Brand.cream),
                            if (route.length > 1)
                              CustomPaint(
                                painter: _RoutePainter(
                                  points: TripSummary.normalizedRoute(route),
                                  onPhoto: cover != null,
                                ),
                              ),
                            if (cover == null && route.length < 2)
                              const Center(
                                child: Icon(
                                  Icons.explore_rounded,
                                  size: 72,
                                  color: Brand.terracotta,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      log.routeName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: Brand.cream,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      TripBlogStyle.hookCaption(
                        log,
                        placeNames: [
                          for (final place in places)
                            place.nameFor(
                              AppSettings.instance.localeCode,
                            ),
                        ],
                        languageCode: AppSettings.instance.localeCode,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Brand.cream.withValues(alpha: 0.92),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(log.mode.icon, size: 18, color: Brand.gold),
                        const SizedBox(width: 6),
                        Text(
                          TripSummary.dateLabel(log),
                          style: const TextStyle(
                            color: Brand.cream,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _CardStat(
                          icon: Icons.route_rounded,
                          value: TripLog.formatKm(log.distanceMeters),
                          label: l10n.tripDetailDistance,
                        ),
                        _CardStat(
                          icon: Icons.schedule_rounded,
                          value: TripLog.formatClock(
                            TripSummary.durationOf(log),
                          ),
                          label: l10n.tripDetailDuration,
                        ),
                        _CardStat(
                          icon: Icons.place_rounded,
                          value: '${places.length}',
                          label: l10n.tripDetailPlacesVisited,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardStat extends StatelessWidget {
  const _CardStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: Brand.gold),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Brand.cream,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Brand.cream.withValues(alpha: 0.8),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverPhoto extends StatelessWidget {
  const _CoverPhoto({required this.media});

  final TripMedia media;

  @override
  Widget build(BuildContext context) {
    if (media.relativePath.isNotEmpty) {
      return FutureBuilder<File>(
        future: TripMediaStore.resolve(media.relativePath),
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file != null && file.existsSync()) {
            return Image.file(file, fit: BoxFit.cover);
          }
          return const ColoredBox(color: Brand.cream);
        },
      );
    }
    return Image.network(
      media.remoteUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const ColoredBox(color: Brand.cream),
    );
  }
}

/// Paints the normalized route as a gold line with start/end dots.
/// On a cover photo a soft dark scrim keeps the line readable.
class _RoutePainter extends CustomPainter {
  const _RoutePainter({required this.points, required this.onPhoto});

  final List<(double, double)> points;
  final bool onPhoto;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    if (onPhoto) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Colors.black.withValues(alpha: 0.25),
      );
    }
    final inset = 28.0;
    final drawable = Size(size.width - inset * 2, size.height - inset * 2);
    Offset at((double, double) point) => Offset(
      inset + point.$1 * drawable.width,
      inset + point.$2 * drawable.height,
    );
    final path = Path()..moveTo(at(points.first).dx, at(points.first).dy);
    for (final point in points.skip(1)) {
      path.lineTo(at(point).dx, at(point).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = onPhoto ? Brand.gold : Brand.terracotta
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(at(points.first), 8, Paint()..color = Brand.gold);
    canvas.drawCircle(
      at(points.last),
      8,
      Paint()..color = onPhoto ? Brand.cream : Brand.terracotta,
    );
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.points != points || old.onPhoto != onPhoto;
}

/// Preview-before-sharing sheet for the summary card. Shown after a
/// trip finishes and from trip detail; nothing is shared until the
/// user taps the English **Share** command, which captures the card
/// as a PNG and opens the system share sheet.
Future<void> showTripSharePreview(
  BuildContext context, {
  required TripLog log,
  required List<TripVisitedPlace> places,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _TripSharePreview(log: log, places: places),
  );
}

class _TripSharePreview extends StatefulWidget {
  const _TripSharePreview({required this.log, required this.places});

  final TripLog log;
  final List<TripVisitedPlace> places;

  @override
  State<_TripSharePreview> createState() => _TripSharePreviewState();
}

class _TripSharePreviewState extends State<_TripSharePreview> {
  final _cardKey = GlobalKey();
  bool _sharing = false;
  late TripBlogTemplate _template = TripBlogTemplate.fromId(
    AppSettings.instance.blogTemplateId,
  );
  TripMedia? _cover;

  void _pickTemplate(TripBlogTemplate template) {
    if (template.premium) {
      showPremiumUpsell(context);
      return;
    }
    setState(() => _template = template);
    AppSettings.instance.setBlogTemplateId(template.id);
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      // Let the cover photo / layout settle before capturing.
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _cardKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('share card not laid out');
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('share card capture failed');
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/trip-share-${widget.log.id}.png',
      );
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      if (!mounted) return;
      final origin = _shareOrigin();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text:
              '${widget.log.routeName} • '
              '${TripLog.formatKm(widget.log.distanceMeters)} • '
              '${TripSummary.dateLabel(widget.log)}',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.shareCardFailed)),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  /// iPad share-sheet anchor; harmless elsewhere.
  Rect? _shareOrigin() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.shareCardTitle,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.shareCardHint,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            RepaintBoundary(
              key: _cardKey,
              child: TripShareCard(
                log: widget.log,
                places: widget.places,
                template: _template,
                cover: _cover,
              ),
            ),
            const SizedBox(height: 14),
            // Template picker: free styles apply at once, premium
            // styles open the blog-quality upsell.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final template in TripBlogTemplate.values)
                  ChoiceChip(
                    avatar: template.premium
                        ? const Icon(Icons.lock_rounded, size: 16)
                        : null,
                    label: Text(
                      template.nameFor(AppSettings.instance.localeCode),
                    ),
                    selected: _template == template,
                    onSelected: (_) => _pickTemplate(template),
                  ),
              ],
            ),
            if (TripBlogStyle.coverCandidates(widget.log).length > 1) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppSettings.instance.localeCode == 'en'
                      ? 'Cover photo'
                      : 'Cover ဓာတ်ပုံ ရွေးပါ',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 64,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final candidate
                        in TripBlogStyle.coverCandidates(widget.log))
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _cover = candidate),
                          child: Container(
                            width: 64,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    (_cover ??
                                                TripBlogStyle.bestCover(
                                                  widget.log,
                                                ))
                                            ?.id ==
                                        candidate.id
                                    ? Brand.terracotta
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: _CoverPhoto(media: candidate),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _sharing
                        ? null
                        : () => Navigator.of(context).pop(),
                    // Command labels stay in English.
                    child: const Text('Close'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _sharing ? null : _share,
                    icon: _sharing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.ios_share),
                    // Command labels stay in English.
                    label: const Text('Share'),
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

/// Convenience for callers holding catalog places: derive the visited
/// list, then preview. Keeps detail/finish call sites one line.
Future<void> previewTripShareCard(
  BuildContext context, {
  required TripLog log,
  Iterable<Pagoda> candidates = const [],
}) {
  return showTripSharePreview(
    context,
    log: log,
    places: TripSummary.visitedPlaces(log, candidates: candidates),
  );
}

