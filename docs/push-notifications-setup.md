# Push notifications setup (FCM)

The app code is ready and safe to merge **before** Firebase is
configured: without `google-services.json` the app builds and runs
exactly as before, Firebase init fails gracefully in Dart, and push
is a no-op (the Settings toggle reports "not set up in this build
yet"). Follow these steps once to turn it on.

## 1. Create the Firebase project

1. Go to the [Firebase console](https://console.firebase.google.com/)
   and create a project (e.g. `travel-note`). Google Analytics is
   optional.
2. In the project, **Add app → Android**.
   - Android package name: **`com.baganpilgrimage.bagan_pilgrimage`**
     (this is the `applicationId` in `android/app/build.gradle.kts`).
   - App nickname: anything (e.g. `Bagan Pilgrimage`).
   - SHA-1 is not required for FCM, but add the release SHA-1 if you
     later use other Firebase/Google services in the same project.
3. Download **`google-services.json`** from the setup wizard.

## 2. Add the config file to the app

Put the downloaded file at:

```
android/app/google-services.json
```

That is all the app-side wiring needed. The Gradle build already
applies the `com.google.gms.google-services` plugin **only when this
file exists** (see `android/app/build.gradle.kts` and
`android/settings.gradle.kts`), so:

- file absent → build succeeds, push is a no-op;
- file present → rebuild and push is live.

`google-services.json` is not a secret (it identifies the project);
you may commit it or keep it local-only. If you keep it local, every
machine that builds a push-enabled APK needs its own copy.

## 3. Backend service account (server side, secret)

The backend needs a Firebase service account to send messages:

1. Firebase console → **Project settings → Service accounts →
   Generate new private key**. This downloads a JSON key file.
2. Give that JSON to the backend as an environment variable
   (e.g. `FIREBASE_SERVICE_ACCOUNT_JSON` on Render) — the backend
   PR defines the exact variable name.
3. **Never commit this key** to either repo and never put it in the
   app. Anyone with it can send notifications as your project.

## 4. Rebuild and test

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release   # or run on the phone from VS Code
```

Then, on the phone:

1. Sign in. The app asks for notification permission once (signed-in
   users who never chose; guests are never prompted). Allow it.
   The toggle also lives in **Settings → Notifications → Push
   notifications** (off unregisters the device, on re-registers).
2. The app registers the device with the backend:
   `POST /api/v1/me/device-tokens` with `{token, platform, deviceId}`.
3. Send a test push from Firebase console → **Messaging → Send test
   message**, or trigger a real event (friend request, shared
   place) from a second account.
4. Check all three states:
   - app in foreground → terracotta in-app banner with **Open**;
   - app in background → system tray notification, tap opens the
     relevant screen;
   - app terminated → same, via the initial-message handler.

## Payload contract (backend → app)

Send a notification (title/body) plus a data payload; all data
values are strings:

```json
{
  "type": "FRIEND_REQUEST",
  "notificationId": "<in-app notification id>",
  "requestId": "<friend request id>",
  "userId": "<actor user id>",
  "placeId": "<shared place id, when relevant>",
  "tripId": "<trip id, when relevant>"
}
```

Routing on tap:

| `type` | Opens |
| --- | --- |
| `FRIEND_REQUEST`, `FRIEND_ACCEPTED`, `FRIEND_ADDED` | Friends screen (accept/decline + friend list) |
| `FRIEND_SHARED_PLACE` (or any `*PLACE*`/`*SHARED*` with `placeId`) | Shared place detail |
| everything else (trip/clip/comment/like/unknown) | In-app notifications list |

Trip payloads land on the notifications list for now: the trip
detail screen needs a local `TripLog`, not a server trip id.

## Notes

- **Versions:** `firebase_core ^4.15.1` + `firebase_messaging
  ^16.7.0`. `firebase_messaging` 17 replaced FCM registration
  tokens with Firebase Installation IDs; the backend registers
  classic device tokens, so the app stays on 16.x until the backend
  contract changes.
- **Android 13+ permission:** `POST_NOTIFICATIONS` is already in
  the manifest; the runtime prompt is handled by
  `firebase_messaging.requestPermission()`.
- **Logout / account switch:** logout unregisters the device token
  before the session clears; switching accounts re-registers the
  same device token against the new account.
- **iOS later:** add an iOS app in the same Firebase project, put
  `GoogleService-Info.plist` in `ios/Runner/`, enable Push
  Notifications + Background Modes (remote notifications) in Xcode,
  and upload an APNs auth key (`.p8`) in Firebase console →
  Project settings → Cloud Messaging. No Dart changes needed.
