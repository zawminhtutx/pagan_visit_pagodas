import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/models.dart';
import 'package:bagan_pilgrimage/services/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

TripLog freeTrip({
  TripStatus status = TripStatus.tracking,
  TripSyncState syncState = TripSyncState.pendingStart,
  String serverTripId = '',
}) {
  final start = DateTime.utc(2026, 12, 27, 9);
  return TripLog(
    id: 'trip-1',
    routeId: 'here-trip-1',
    routeName: 'Yangon trip',
    mode: TransportMode.walk,
    startedAt: start,
    status: status,
    runningSince: status == TripStatus.tracking ? start : null,
    origin: TripOrigin.here,
    startLatitude: 16.84,
    startLongitude: 96.17,
    startPlaceName: 'Yangon',
    serverTripId: serverTripId,
    visibility: 'PRIVATE',
    syncState: syncState,
  );
}

void main() {
  test('free trip round-trips through JSON with sync fields', () {
    final log = freeTrip(serverTripId: 'srv-1').copyWith(
      endLatitude: 16.9,
      endLongitude: 96.2,
      endPlaceName: 'Insein',
      syncState: TripSyncState.pendingFinish,
    );
    final restored = TripLog.fromJson(log.toJson());
    expect(restored.isFromHere, isTrue);
    expect(restored.startPlaceName, 'Yangon');
    expect(restored.endPlaceName, 'Insein');
    expect(restored.serverTripId, 'srv-1');
    expect(restored.syncState, TripSyncState.pendingFinish);
    expect(restored.needsSync, isTrue);
    expect(restored.startPoint, const LatLng(16.84, 96.17));
  });

  test('old route-trip JSON defaults to route origin and local sync', () {
    final restored = TripLog.fromJson({
      'id': 'trip-old',
      'routeId': 'route-1',
      'routeName': 'Old',
      'mode': 'car',
      'startedAt': '2026-12-26T06:00:00Z',
      'status': 'completed',
    });
    expect(restored.origin, TripOrigin.route);
    expect(restored.syncState, TripSyncState.local);
    expect(restored.serverTripId, isEmpty);
    expect(restored.visibility, 'PRIVATE');
    expect(restored.isOpen, isFalse);
  });

  test('elapsed time counts while paused and stops at end', () {
    final start = DateTime.utc(2026, 12, 27, 9);
    final paused = freeTrip(status: TripStatus.paused).copyWith(
      pausedAt: start.add(const Duration(minutes: 10)),
      movingMs: const Duration(minutes: 10).inMilliseconds,
    );
    final later = start.add(const Duration(hours: 2));
    expect(paused.elapsedDurationAt(later), const Duration(hours: 2));
    expect(paused.movingDurationAt(later), const Duration(minutes: 10));

    final done = TripEngine.complete(
      freeTrip(),
      start.add(const Duration(minutes: 45)),
    );
    expect(done.status, TripStatus.completed);
    expect(done.elapsedDurationAt(later), const Duration(minutes: 45));
    expect(done.isOpen, isFalse);
  });

  test('ready trip clock stays at zero until Start is tapped', () {
    final preparedAt = DateTime.utc(2026, 12, 30, 6, 38);
    final ready = TripLog.start(
      id: 'trip-ready',
      routeId: 'route-1',
      routeName: 'Mandalay route',
      mode: TransportMode.bicycle,
      now: preparedAt,
    );
    final later = preparedAt.add(const Duration(minutes: 20));
    expect(ready.isReady, isTrue);
    expect(ready.hasStarted, isFalse);
    // Looking at the ready map / Trips screen for 20 minutes must
    // not count as trip time.
    expect(ready.elapsedDurationAt(later), Duration.zero);
    expect(ready.movingDurationAt(later), Duration.zero);

    final started = TripEngine.begin(ready, later);
    expect(started.hasStarted, isTrue);
    expect(started.startedAt, later);
    expect(started.elapsedDurationAt(later), Duration.zero);
    expect(
      started.elapsedDurationAt(later.add(const Duration(minutes: 5))),
      const Duration(minutes: 5),
    );
    expect(
      started.movingDurationAt(later.add(const Duration(minutes: 5))),
      const Duration(minutes: 5),
    );
  });

  test('cancel produces a cancelled record that is no longer open', () {
    final start = DateTime.utc(2026, 12, 27, 9);
    final cancelled = TripEngine.cancel(
      freeTrip(),
      start.add(const Duration(minutes: 5)),
    );
    expect(cancelled.status, TripStatus.cancelled);
    expect(cancelled.isCancelled, isTrue);
    expect(cancelled.isOpen, isFalse);
    expect(cancelled.endedAt, start.add(const Duration(minutes: 5)));
    // Completing or cancelling again is a no-op.
    expect(TripEngine.complete(cancelled, start).status, TripStatus.cancelled);
    expect(TripEngine.cancel(cancelled, start).status, TripStatus.cancelled);
    final restored = TripLog.fromJson(cancelled.toJson());
    expect(restored.isCancelled, isTrue);
  });

  test('cancel deletes: only server-held trips queue a server delete', () {
    // Purely local (guest / never synced): purge locally at once,
    // nothing is saved private/public or on the timeline.
    expect(
      FreeTripService.cancelMustQueueServerDelete(
        freeTrip(syncState: TripSyncState.local),
      ),
      isFalse,
    );
    // Server already holds it, or a start sync may have reached it:
    // queue the DELETE, then purge the tombstone.
    expect(
      FreeTripService.cancelMustQueueServerDelete(
        freeTrip(syncState: TripSyncState.local, serverTripId: 'srv-1'),
      ),
      isTrue,
    );
    expect(
      FreeTripService.cancelMustQueueServerDelete(
        freeTrip(syncState: TripSyncState.pendingStart),
      ),
      isTrue,
    );
    expect(
      FreeTripService.cancelMustQueueServerDelete(
        freeTrip(syncState: TripSyncState.pendingCancel),
      ),
      isTrue,
    );
    expect(
      FreeTripService.cancelMustQueueServerDelete(
        freeTrip(syncState: TripSyncState.synced),
      ),
      isTrue,
    );
  });

  test('stale copy cannot wipe server id or queued finish', () {
    final stored = freeTrip(
      status: TripStatus.completed,
      syncState: TripSyncState.pendingFinish,
      serverTripId: 'srv-9',
    );
    // A keep-alive copy from before the finish synced its server id.
    final stale = freeTrip();
    final merged = stale.preserveSyncFieldsFrom(stored);
    expect(merged.serverTripId, 'srv-9');
    expect(merged.syncState, TripSyncState.pendingFinish);
    expect(merged.startPlaceName, 'Yangon');
  });

  test('only one ongoing trip is found across cities', () {
    final app = AppUserData(
      activeCityId: 'yangon',
      cities: {
        'yangon': UserJourney.fromJson({
          'tripLogs': [freeTrip(status: TripStatus.ready).toJson()],
        }),
        'mandalay': UserJourney.fromJson({
          'tripLogs': [
            freeTrip().copyWith().toJson()..['id'] = 'trip-2',
          ],
        }),
      },
    );
    // The started trip wins over the merely ready one.
    expect(app.openTripRef?.log.id, 'trip-2');
    expect(app.openTripRef?.cityId, 'mandalay');

    final none = AppUserData(
      activeCityId: 'yangon',
      cities: {
        'yangon': UserJourney.fromJson({
          'tripLogs': [
            freeTrip(status: TripStatus.cancelled).toJson(),
          ],
        }),
      },
    );
    expect(none.openTripRef, isNull);
  });

  test('place name from geocode parts', () {
    expect(
      FreeTripService.placeNameFromParts(
        locality: 'Yangon',
        administrativeArea: 'Yangon Region',
      ),
      'Yangon, Yangon Region',
    );
    expect(
      FreeTripService.placeNameFromParts(
        subLocality: 'Kamaryut',
        locality: '',
        administrativeArea: 'Yangon Region',
      ),
      'Kamaryut, Yangon Region',
    );
    expect(
      FreeTripService.placeNameFromParts(name: '123', country: 'Myanmar'),
      'Myanmar',
    );
    expect(FreeTripService.placeNameFromParts(), isEmpty);
    expect(FreeTripService.dateLabel(DateTime(2026, 1, 5)), '2026-01-05');
  });

  test('server active trip parsing tolerates response shapes', () {
    expect(ApiClient.serverTripIdFrom({'id': 'a'}), 'a');
    expect(ApiClient.serverTripIdFrom({'trip': {'id': 'b'}}), 'b');
    expect(ApiClient.serverTripIdFrom({'data': {'tripId': 'c'}}), 'c');
    expect(ApiClient.serverTripIdFrom({}), isEmpty);

    final imported = FreeTripService.logFromServerActive(
      {
        'id': 'srv-1',
        'clientId': 'trip-7',
        'title': 'Mandalay trip',
        'startedAt': '2026-12-27T02:30:00Z',
        'startLat': 21.95,
        'startLng': 96.08,
        'startPlaceName': 'Mandalay',
        'visibility': 'FRIENDS',
      },
      mode: TransportMode.car,
    );
    expect(imported, isNotNull);
    expect(imported!.id, 'trip-7');
    expect(imported.serverTripId, 'srv-1');
    expect(imported.isFromHere, isTrue);
    expect(imported.isOpen, isTrue);
    expect(imported.syncState, TripSyncState.synced);
    expect(imported.visibility, 'FRIENDS');
    expect(
      FreeTripService.logFromServerActive({}, mode: TransportMode.car),
      isNull,
    );
  });

  test('start-from-here strings resolve in Burmese and English', () {
    final my = lookupAppLocalizations(const Locale('my'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(my.startTripFromHere, 'ခရီးစတင်မည်');
    expect(my.finishTrip, 'ခရီးပြီးဆုံးမည်');
    expect(en.startTripFromHere, 'Start a trip');
    expect(en.finishTrip, 'Finish trip');
    expect(my.defaultFreeTripTitle('ရန်ကုန်', '2026-12-27'),
        'ရန်ကုန် ခရီး • 2026-12-27');
    expect(en.tripStartedFrom('Yangon'), 'Started from Yangon');
  });
}
