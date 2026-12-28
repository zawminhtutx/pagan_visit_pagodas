import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:bagan_pilgrimage/screens/social/compose_post_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_media_viewer_page.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_replay_page.dart';
import 'package:bagan_pilgrimage/screens/video/create_video_page.dart';
import 'package:bagan_pilgrimage/widgets/confirm_dialog.dart';
import 'package:bagan_pilgrimage/widgets/map/map_basemap.dart';

class TripLogDetailPage extends StatefulWidget {
  const TripLogDetailPage({
    super.key,
    required this.log,
    required this.route,
    this.data,
  });

  final TripLog log;
  final TravelRoute route;
  final BaganData? data;

  @override
  State<TripLogDetailPage> createState() => _TripLogDetailPageState();
}

class _TripLogDetailPageState extends State<TripLogDetailPage> {
  late TripLog _log = widget.log;
  RangeValues? _trim;
  JourneyStore? _resolvedStore;

  @override
  void initState() {
    super.initState();
    _syncMoments();
  }

  /// The store holding this trip (trips live per city; the detail page
  /// can be opened for a trip from another city than the active one).
  Future<JourneyStore> _store() async {
    final cached = _resolvedStore;
    if (cached != null) return cached;
    final app = await JourneyStore.loadApp();
    for (final entry in app.cities.entries) {
      if (entry.value.tripLogs.any((log) => log.id == _log.id)) {
        return _resolvedStore = JourneyStore(entry.key);
      }
    }
    return _resolvedStore = JourneyStore();
  }

  /// Upload queued moments and pull server moments for this trip, so
  /// replay also shows moments captured on another phone. Local-first:
  /// failure leaves the local timeline untouched.
  Future<void> _syncMoments() async {
    if (_log.serverTripId.isEmpty) return;
    final TripLog updated;
    try {
      final store = await _store();
      updated = await TripMomentSync.syncTrip(_log, store);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    // Compare sync metadata too, not just ids: a successful upload
    // keeps the same moments but fills serverId/remoteUrl and clears
    // syncPending, and deleting from a stale copy would not queue
    // the server DELETE.
    String signature(TripLog log) => log.timeline
        .map(
          (item) =>
              '${item.id}|${item.serverId}|${item.remoteUrl}|'
              '${item.syncPending}',
        )
        .join(';');
    if (signature(updated) != signature(_log)) {
      setState(() => _log = updated);
    }
  }

  List<TripTrackPoint> get _track => _log.track;

  RangeValues get _range {
    if (_track.length < 2) return const RangeValues(0, 1);
    return _trim ?? RangeValues(0, (_track.length - 1).toDouble());
  }

  List<LatLng> get _visibleTrack {
    if (_track.isEmpty) return const [];
    if (_track.length == 1) return [_track.first.point];
    final range = _range;
    return [
      for (var i = range.start.round(); i <= range.end.round(); i++)
        _track[i].point,
    ];
  }

  Future<void> _applyTrim() async {
    if (_track.length < 2) return;
    final range = _range;
    final from = range.start.round();
    final to = range.end.round();
    if (from == 0 && to == _track.length - 1) return;
    final ok = await confirmAction(
      context,
      title: 'လမ်းကြောင်း trim လုပ်မည်လား',
      message: 'ရွေးထားသော အပိုင်းကိုသာ ကျန်စေမည်။',
      confirmLabel: 'Trim မည်',
    );
    if (!ok || !mounted) return;
    var next = TripEngine.trimTrack(_log, from, to);
    final outside = [
      for (final item in next.media)
        if (item.capturedAt.isBefore(next.track.first.at) ||
            item.capturedAt.isAfter(next.track.last.at))
          item,
    ];
    if (outside.isNotEmpty) {
      if (!mounted) return;
      final drop = await confirmAction(
        context,
        title: 'ပြင်ပ ပုံ/ဗီဒီယို ဖျက်မည်လား',
        message: 'Trim အချိန်ပြင်ပ မီဒီယာ ${outside.length} ခု ရှိသည်။',
      );
      if (drop) {
        final store = await _store();
        for (final item in outside) {
          // Queues the server delete too when the moment was synced.
          next = await TripMomentSync.removeMoment(
            log: next,
            moment: item,
            store: store,
            persist: false,
          );
        }
      }
    }
    await (await _store()).upsertTripLog(next);
    if (!mounted) return;
    setState(() {
      _log = next;
      _trim = null;
    });
  }

  Future<void> _deleteMedia(TripMedia item) async {
    final ok = await confirmAction(
      context,
      title: 'ဤ${item.isVideo ? 'ဗီဒီယို' : 'ဓာတ်ပုံ'} ကို ဖျက်မည်လား',
    );
    if (!ok) return;
    final next = await TripMomentSync.removeMoment(
      log: _log,
      moment: item,
      store: await _store(),
    );
    if (!mounted) return;
    setState(() => _log = next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeline = _log.timeline;
    final ended = _log.endedAt ?? DateTime.now();
    final visible = _visibleTrack;
    return Scaffold(
      appBar: AppBar(
        title: Text(_log.routeName),
        actions: [
          if (!_log.isOpen)
            IconButton(
              tooltip: 'ဗီဒီယို',
              icon: const Icon(Icons.movie_creation_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CreateVideoPage(
                      source: TripVideoSource.fromLog(
                        _log,
                        authorId: AppSettings.instance.authUserId,
                      ),
                    ),
                  ),
                );
              },
            ),
          if (!_log.isOpen)
            IconButton(
              tooltip: 'ပို့စ်တင်မည်',
              icon: const Icon(Icons.ios_share),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ComposePostPage(
                      data: widget.data ??
                          BaganData(places: const [], routes: const []),
                      log: _log,
                      route: widget.route,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      body: ListView(
        children: [
          if (visible.isNotEmpty)
            SizedBox(
              height: 220,
              child: FlutterMap(
                options: MapOptions(
                  initialCameraFit: CameraFit.coordinates(
                    coordinates: visible,
                    padding: const EdgeInsets.all(28),
                    maxZoom: 16,
                  ),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                  ),
                ),
                children: [
                  MapBasemap.layer(satellite: false),
                  if (visible.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: visible,
                          strokeWidth: 4,
                          color: theme.colorScheme.primary,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      for (var i = 0; i < timeline.length; i++)
                        if (timeline[i].point != null)
                          Marker(
                            point: timeline[i].point!,
                            width: 28,
                            height: 28,
                            child: CircleAvatar(
                              radius: 12,
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                    ],
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.replayTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _track.length < 2 && timeline.isEmpty
                                ? context.l10n.replayEmpty
                                : timeline.isEmpty
                                ? context.l10n.replayNoMedia
                                : context.l10n.replayHint,
                            style: theme.textTheme.bodyMedium,
                          ),
                          if (timeline.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.replayMomentCount(timeline.length),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _track.length < 2 && timeline.isEmpty
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => TripReplayPage(log: _log),
                              ),
                            ),
                      icon: const Icon(Icons.play_arrow),
                      // Command label stays in English.
                      label: const Text('Replay'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_log.mode.icon),
                    const SizedBox(width: 8),
                    Text(_log.mode.label, style: theme.textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'ကြာချိန် ${TripLog.formatClock(_log.isFromHere ? _log.elapsedDurationAt(ended) : _log.movingDurationAt(ended))}  •  အကွာအဝေး ${TripLog.formatKm(_log.distanceMeters)}',
                ),
                if (_log.startPlaceName.isNotEmpty ||
                    _log.endPlaceName.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (_log.startPlaceName.isNotEmpty) _log.startPlaceName,
                      if (_log.endPlaceName.isNotEmpty &&
                          _log.endPlaceName != _log.startPlaceName)
                        _log.endPlaceName,
                    ].join('  →  '),
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
                if (_log.isCancelled) ...[
                  const SizedBox(height: 4),
                  Text(
                    context.l10n.tripCancelledLabel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  'ရပ်နား ${TripLog.formatClock(_log.pausedDurationAt(ended))}',
                  style: theme.textTheme.bodyMedium,
                ),
                if (_track.length > 2) ...[
                  const SizedBox(height: 16),
                  Text('လမ်းကြောင်း trim', style: theme.textTheme.titleMedium),
                  RangeSlider(
                    values: _range,
                    min: 0,
                    max: (_track.length - 1).toDouble(),
                    divisions: _track.length - 1,
                    labels: RangeLabels(
                      '${_range.start.round() + 1}',
                      '${_range.end.round() + 1}',
                    ),
                    onChanged: (value) => setState(() => _trim = value),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonal(
                      onPressed: _applyTrim,
                      child: const Text('Trim သိမ်းမည်'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('လမ်းမှတ်တမ်း', style: theme.textTheme.titleLarge),
          ),
          if (timeline.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('ဤခရီးတွင် ဓာတ်ပုံ သို့မဟုတ် ဗီဒီယို မရှိသေးပါ။'),
            )
          else
            for (var i = 0; i < timeline.length; i++)
              _TimelineTile(
                item: timeline[i],
                index: i + 1,
                showSyncPending: _log.serverTripId.isNotEmpty,
                onOpen: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TripMediaViewerPage(
                      media: timeline,
                      initialIndex: i,
                    ),
                  ),
                ),
                onDelete: () => _deleteMedia(timeline[i]),
              ),
        ],
      ),
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.item,
    required this.index,
    required this.onOpen,
    required this.onDelete,
    this.showSyncPending = false,
  });

  final TripMedia item;
  final int index;
  final bool showSyncPending;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final time =
        '${item.capturedAt.hour.toString().padLeft(2, '0')}:${item.capturedAt.minute.toString().padLeft(2, '0')}';
    final coord = item.hasLocation
        ? '${item.latitude!.toStringAsFixed(5)}, ${item.longitude!.toStringAsFixed(5)}'
        : 'တည်နေရာ မရရှိပါ';
    return ListTile(
      leading: FutureBuilder<File>(
        future: TripMediaStore.resolve(item.relativePath),
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (!item.isVideo && file != null && file.existsSync()) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(file, width: 56, height: 56, fit: BoxFit.cover),
            );
          }
          if (!item.isVideo && item.remoteUrl.startsWith('http')) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                item.remoteUrl,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => CircleAvatar(
                  child: Icon(
                    item.isVideo ? Icons.videocam : Icons.photo_camera,
                  ),
                ),
              ),
            );
          }
          return CircleAvatar(
            child: Icon(item.isVideo ? Icons.videocam : Icons.photo_camera),
          );
        },
      ),
      title: Text(
        item.caption.trim().isNotEmpty
            ? '$index. ${item.caption.trim()}  •  $time'
            : '$index. ${item.isVideo ? context.l10n.replayVideo : context.l10n.replayPhoto}  •  $time',
      ),
      subtitle: Text(
        showSyncPending && item.syncPending && item.relativePath.isNotEmpty
            ? '$coord  •  ${item.syncError == 'tooLarge' ? context.l10n.mediaTooLarge : item.isSyncBlocked ? context.l10n.mediaSyncBlocked : context.l10n.tripSyncPending}'
            : coord,
      ),
      trailing: IconButton(
        tooltip: 'ဖျက်ရန်',
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
      onTap: onOpen,
    );
  }
}
