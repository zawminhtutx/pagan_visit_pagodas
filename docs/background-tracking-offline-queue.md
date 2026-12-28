# Background tracking + offline media queue

How an ongoing trip keeps recording when the app is backgrounded or
closed, what it costs in battery, what Zaw must verify on a real
phone, and how photos/videos captured offline sync later.

No new packages: `geolocator`, `flutter_foreground_task`,
`permission_handler`, `connectivity_plus` were already in
`pubspec.yaml`. No backend change: trip-media upload is already
idempotent on `clientId` with a 40 MiB cap (travel_note PR #11).

## Background tracking

Recording is owned by the keep-alive foreground service
(`TripKeepAlive`, separate isolate) with the main-isolate stream in
`LiveTripTracker` as fallback. The ongoing trip and its track
points are persisted by `JourneyStore` as they arrive, so killing
the app loses at most the last few seconds; on next open
`restoreOpenTrip` re-attaches and recording resumes on the same
trip. Finish and cancel both stop GPS and the service (cancel now
goes through the keep-alive isolate, so its last persist cannot
resurrect a tracking log).

### Adaptive GPS sampling (`TripTrackingPolicy`)

Previously: `bestForNavigation`, 5 m filter, 2 s interval, always —
even sitting still for an hour. The route only stores a point every
~40 m, so most of that was wasted battery. Now:

| State | Accuracy | Distance filter | Android interval |
|---|---|---|---|
| Moving (≥2.5 m/s) | high | 10 m | 3 s |
| Slow (walk/cycle pace) | high | 5 m | 3 s |
| Stationary (still ≥60 s, auto-pause off) | medium | 25 m | 15 s |
| Paused | medium | 50 m | 30 s |

Profile switches have 20 s hysteresis (pause/resume and leaving
stationary switch immediately). Tradeoffs accepted:

- Vehicle routes are sampled at 10 m instead of 5 m; stored points
  (every ~40 m) are unchanged, distance may shave tight corners by
  a few metres.
- A paused trip carried less than ~50 m before moving properly may
  resume late and lose that first stretch. That is the price of not
  draining the battery during a long stop; manual Resume is
  instant.
- The foreground-service tick went 5 s → 15 s and the Wi-Fi lock is
  off (recording needs GPS, not Wi-Fi). Wake lock stays on: without
  it Android may defer GPS delivery with the screen off on some
  OEMs. Expect roughly: moving trip = GPS-dominated (similar to
  before, slightly less), long stop/paused = much cheaper than
  before. Measure on the REDMI before/after if battery is a worry.

### Permissions: while-in-use vs always

Tracking never blocks on "Always":

- **While-in-use only (degraded, supported):** Android's foreground
  service (started while the app was open) and iOS background
  location keep recording while the app is backgrounded/screen off.
  If the user swipe-kills the app or the OS reclaims it, recording
  may stop until the app is opened again; the trip persists and
  resumes then, with a route gap.
- **Always:** recording also survives app kill / reboot (Android:
  `ACCESS_BACKGROUND_LOCATION` + `RECEIVE_BOOT_COMPLETED` +
  `autoRunOnBoot`; iOS: `UIBackgroundModes: location` +
  Always authorization relaunches the app on location events).

The app asks for the Always upgrade once, on the first trip start.
After that, the tracking screen shows a note with an **Allow**
button while access is while-in-use; it never nags every trip and
never blocks starting/finishing a trip.

Platform config in this change:

- Android `AndroidManifest.xml`: `ACCESS_BACKGROUND_LOCATION`,
  `RECEIVE_BOOT_COMPLETED` added (foreground-service location type
  and notification/battery-optimization permissions already there).
  **Google Play:** publishing with background location requires the
  Play Console background-location declaration and a demo video, or
  the release will be rejected. Sideloaded APKs are unaffected.
- iOS `Info.plist`: `NSLocationAlwaysAndWhenInUseUsageDescription`,
  `UIBackgroundModes` (`location`, `fetch`),
  `BGTaskSchedulerPermittedIdentifiers` for
  flutter_foreground_task. iOS still cannot record after a
  user force-quit until the app is reopened — that is an OS rule,
  not a bug. App Review will ask why background location is needed;
  the usage string says it is for ongoing-trip recording and stops
  on finish.

### Verify on phone (Zaw)

Android (REDMI Note 15 Pro):

1. Start a trip, grant location, accept the Always upgrade
   (Settings → Apps → ခရီးမှတ်တမ်း → Permissions → Location →
   **Allow all the time**). Check the ongoing notification shows
   distance/time and updates.
2. Background the app, screen off, walk/drive 5+ minutes. Reopen:
   route must have continued with no straight-line jump.
3. Swipe-kill the app mid-trip, keep moving 5 minutes, reopen:
   same trip still ongoing, route continued (Always) or resumes
   with a gap (while-in-use). Notification should persist/reappear.
4. Reboot mid-trip (Always granted): service should resume;
   reopen and confirm the trip is still recording.
5. Battery: Settings → Apps → ခရီးမှတ်တမ်း → Battery →
   **Unrestricted** if MIUI kills recording (MIUI is aggressive;
   also lock the app in Recents). The app already requests the
   battery-optimization exemption on trip start — verify it was
   granted. Compare battery use over a 1-hour trip before/after.
6. Pause for 10 minutes: notification shows paused, battery drain
   should be visibly lower; Resume, and also test auto-resume by
   walking (may take ~50 m to trigger while paused — expected).
7. Finish and Cancel: notification disappears immediately and does
   not come back; no further route points are added.

iOS (if/when tested):

1. Grant **Always** when prompted (or Settings → Privacy →
   Location Services → app → Always). Blue location indicator
   should show while backgrounded.
2. Background + screen off 5 minutes: route continues.
3. Force-quit: recording stops (OS rule); reopening resumes the
   same trip. Finish: indicator disappears.

## Offline media queue

Photos/videos are saved locally first (trip media store + persisted
trip log), then uploaded by `TripMomentSync`:

- **Queue state lives in the persisted trip log** per moment:
  `syncPending`, `syncAttempts`, `syncNextRetryAt`, `syncError`,
  `sizeBytes`. Restart/reboot resumes exactly where it left off;
  the pending badge is restored on app start.
- **Idempotent:** local moment id is sent as `clientId`; the server
  dedupes on `(tripId, clientId)`, so a retry after a lost response
  never duplicates.
- **Retry/backoff:** transient failures (offline, timeout,
  401/408/429, 5xx) retry after 30 s, 1 m, 2 m, 4 m … capped at
  30 m (+ jitter). A timer fires when a retry is due; connectivity
  returning, app resume, capture and opening trip detail also kick
  the queue. Known-offline attempts are skipped so they do not burn
  backoff steps. Uploads run one at a time, oldest first.
- **Permanent failures stop instead of looping:** file over the
  server's 40 MiB cap (`tooLarge`), local file missing, or a 4xx
  rejection (e.g. 403 free-plan limit, 413). The moment stays
  on-device for replay, is flagged in the UI, and **Retry** tries
  once more (e.g. after upgrading plan).
- **Visible state:** pending count + Retry on the tracking screen
  and the ongoing-trip card; cloud icon on moment thumbnails
  (uploading/queued vs blocked); per-moment note in trip detail;
  capture snackbar says it will upload when back online, or that
  it is too large and stays on the phone.
- **Large video:** camera capture is capped at 60 s (replay shows
  ~20 s anyway) and photos are picked at 1920 px / quality 85.
  There is **no client-side video compression** — no transcoder
  package is in the app, and adding one (e.g. video_compress) is a
  size/build decision for Zaw. Until then, a gallery video over
  40 MiB is kept local-only with a visible note rather than
  uploading for minutes into a 413. Upload timeout scales with
  file size (~100 KB/s floor, max 10 min) so a big clip on a slow
  link is not killed at a fixed 3 minutes and restarted forever.

### Verify on phone (Zaw)

1. Airplane mode on, start trip, take a photo + a video + attach
   one from gallery. Pending count shows 3; finish the trip.
2. Kill and reopen the app (still offline): pending count still
   shows; moments replay locally.
3. Airplane mode off: moments upload on their own within ~30 s,
   pending count clears, no duplicates in trip detail / Clips
   replay. Repeat the online/offline flip mid-upload of a video.
4. Attach a >40 MB gallery video: flagged too large, stays local,
   other moments still upload.
5. Log out, capture moments, log back in: queue uploads after
   login sync.
