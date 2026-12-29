import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/screens/trips/trip_replay_page.dart';
import 'package:bagan_pilgrimage/services/services.dart';

/// Opens the route-replay player for a trip-replay Clip.
///
/// Resolution order: the local trip log when this device has it
/// (full track + local moment files, works offline); otherwise the
/// server track points + moments for the clip's trip, so another
/// user's public/friends clip — or your own after a reinstall —
/// still replays route + moments instead of a plain video. A clip
/// the viewer may not see (private trip, visibility mismatch) is
/// refused here as well as filtered from the feed, and no track
/// request is made for it.
Future<void> openClipReplay(BuildContext context, TravelPost post) async {
  final l10n = context.l10n;
  final viewerId = AppSettings.instance.authUserId;
  if (!clipVisibleTo(post, viewerId: viewerId, friendsScope: true)) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.clipPrivateNote)));
    return;
  }

  final local = await _localLogFor(post);
  if (!context.mounted) return;
  if (local != null) {
    // Merge server moments BEFORE replaying (bounded wait): the
    // local copy can be stale — moments uploaded from another
    // device, or a local media list that never got the server
    // URLs — and replaying it as-is showed the posted trip without
    // its photos/videos. Offline/slow sync falls back to local.
    var replayLog = local;
    if (local.serverTripId.isNotEmpty) {
      try {
        replayLog = await _syncLocalMoments(
          local,
        ).timeout(const Duration(seconds: 8), onTimeout: () => local);
      } catch (_) {
        replayLog = local;
      }
      if (!context.mounted) return;
    }
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => TripReplayPage(log: replayLog)));
    return;
  }

  final tripId = post.clipTripId.isNotEmpty
      ? post.clipTripId
      : (post.serverTripId ?? '');
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  var track = const <TripTrackPoint>[];
  var moments = const <TripMedia>[];
  if (tripId.isNotEmpty) {
    try {
      track = await ApiClient.instance.tripTrackPoints(tripId);
    } catch (_) {}
    try {
      moments = await ApiClient.instance.tripMoments(tripId);
    } catch (_) {}
    // Even without a matching local trip log, this device may hold
    // the moment files (matched by clientId): prefer them over
    // server URLs that may be dead, and kick repair for any that
    // fail to load in replay.
    try {
      final index = await LocalMediaIndex.load();
      moments = [
        for (final moment in moments)
          if (index.matchMoment(moment) case final local?)
            moment.copyWith(
              relativePath: local.fileUrl.substring(5),
            )
          else
            moment,
      ];
    } catch (_) {}
  }
  if (!context.mounted) return;
  Navigator.of(context).pop(); // loading dialog
  final log = replayLogFromClip(post, track: track, moments: moments);
  await Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => TripReplayPage(log: log)));
}

Future<TripLog?> _localLogFor(TravelPost post) async {
  final app = await JourneyStore.loadApp();
  for (final journey in app.cities.values) {
    for (final log in journey.tripLogs) {
      if (post.tripLogId != null &&
          post.tripLogId!.isNotEmpty &&
          log.id == post.tripLogId) {
        return log;
      }
      final serverId = post.clipTripId.isNotEmpty
          ? post.clipTripId
          : (post.serverTripId ?? '');
      if (serverId.isNotEmpty && log.serverTripId == serverId) return log;
    }
  }
  return null;
}

Future<TripLog> _syncLocalMoments(TripLog log) async {
  if (log.serverTripId.isEmpty) return log;
  final app = await JourneyStore.loadApp();
  for (final entry in app.cities.entries) {
    if (entry.value.tripLogs.any((item) => item.id == log.id)) {
      return TripMomentSync.syncTrip(log, JourneyStore(entry.key));
    }
  }
  return log;
}
