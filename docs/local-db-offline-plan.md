# Local DB / offline plan

## Local DB (offline, per account)
SQLite via sqflite, one file per account
(`travel_note_local_<account>.db`, guest separate) so 2–3 accounts on
one phone never mix. Tables: `cache_entries` (YBS/transit routes,
recommended places), `personal_transit_lines`, `saved_locations`,
`search_history`, `trip_drafts`, `local_settings`, `sync_queue`.
Trip GPS tracks, the photo/video upload queue and want/visited marks
already live in the per-account JourneyStore file; map tiles use the
flutter_map tile cache. Photo/video files stay as files, never blobs,
so the DB stays a few MB of text data.

- Admin transit lines (server) are visible to every logged-in user;
  personal lines a user adds/edits locally are visible only to that
  user and are never uploaded.
- Saving a location another user shared stores a copy with a new
  local id; editing the copy never touches the original.
- Sign-up needs internet. Offline use is for logged-in users whose
  data is already cached; a 401 never serves cached login-only data.

## Backend (online)
Account, friends, posts, like/comment, notifications, shared places,
corrections, admin transit management.

## Sync
- Trip finish uploads track points, media and caption (existing
  queues, retry when back online).
- Want/visited marks and custom places sync up (existing).
- Transit and recommended datasets are version/ETag checked; when
  the server version changes the local cache is replaced, otherwise
  the cached copy is served without re-downloading.

## Security / size
The local DB is on-device only and does not weaken server security:
server rules (login required, admin-only writes) are unchanged, and
personal lines never leave the device. Cached datasets are text JSON
(YBS is the largest, well under a few MB).
