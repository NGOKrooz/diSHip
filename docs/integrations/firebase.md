# Firebase Cloud Messaging (FCM)

**Status: configuration-ready, not implemented.** No Firebase SDK is installed
in any app or in the API yet, no Firebase project is connected, and no
notification is sent anywhere. This document is the setup and design contract
for the implementation phase.

## Scope (MVP)

| Interface | Push? | Platforms |
|---|---|---|
| Customer app | Yes - order accepted / ready / picked up / delivered, payment confirmed | Android, iOS, Web |
| Vendor app | Yes - new order, order cancelled | Android, iOS, Web |
| Admin dashboard | **Not recommended for MVP** (see below) | - |
| Riders | No - riders have no app; admin contacts them by phone/WhatsApp | - |

### Admin dashboard recommendation

Do not add browser push to the admin dashboard in the MVP. Admin staff work
inside the open dashboard; polling the API for "orders awaiting rider
assignment" (e.g. every 15-30 s) with an in-page badge/sound covers the need
without a service worker, notification-permission prompts, a third Firebase
web app, or token management for staff browsers. Revisit if staff miss orders
when the tab is in the background.

## Trust boundary

- **Only `goochop-api` sends notifications**, using the Firebase Admin SDK
  (`firebase-admin`, to be added to `services/api` when implemented).
- Flutter apps only *receive* notifications and *register* their FCM token
  with the API.
- The service-account key (Admin SDK credential) exists only in the API's
  environment. It must never appear in Flutter code, `web/` assets, the admin
  bundle, or Git.

## 1. Firebase project setup

1. Create Firebase projects - recommended: one per environment
   (`diship-dev`, `diship-prod`) so test pushes never reach real users.
2. Register **six apps** per project (IDs must match the final identifiers,
   see `docs/flutter-platforms.md`):

   | App | Android package | iOS bundle ID | Web app |
   |---|---|---|---|
   | Customer | `com.goochop.goochop_customer_app` | `com.goochop.goochopCustomerApp` | "diSHip Customer Web" |
   | Vendor | `com.goochop.goochop_vendor_app` | `com.goochop.goochopVendorApp` | "diSHip Vendor Web" |

3. Android: add the debug, release **and Play App Signing** SHA-1/SHA-256
   fingerprints to each Android app.
4. iOS: requires an Apple Developer Program account. Create an **APNs
   authentication key (.p8)** and upload it under Project settings > Cloud
   Messaging. The `.p8` file is gitignored and must be stored in a password
   manager / secret store.
5. Web: under Project settings > Cloud Messaging > Web Push certificates,
   generate a **VAPID key pair**. The public VAPID key is used by the web
   clients when requesting a token.

## 2. Client configuration files

Generated per app and per environment with the FlutterFire CLI
(`dart pub global activate flutterfire_cli`, then `flutterfire configure`
inside each app folder):

| Platform | File | In Git? |
|---|---|---|
| Android | `android/app/google-services.json` | No (gitignored) |
| iOS | `ios/Runner/GoogleService-Info.plist` | No (gitignored) |
| All (Dart) | `lib/firebase_options.dart` | No (gitignored) |
| Web | `web/firebase-messaging-sw.js` (service worker; contains the public web config) | Yes once written, with config values injected at build time |

These client files contain *public* identifiers (API key, app ID, project ID),
not secrets - Firebase relies on security rules and App Check, not on hiding
them. They are kept out of Git here to keep dev/prod configs separate and to
satisfy the "no API keys in the repository" rule; CI/build machines must run
`flutterfire configure` (or restore the files from a secret store) before
building. If the team later prefers committing them, remove the three lines
from `.gitignore` deliberately.

Flutter packages to add at implementation time: `firebase_core`,
`firebase_messaging` (plus `flutter_local_notifications` only if foreground
notification banners are required).

## 3. Permissions

| Platform | Requirement |
|---|---|
| Android 13+ | Runtime `POST_NOTIFICATIONS` permission (prompted via `FirebaseMessaging.requestPermission()`) |
| iOS | User permission prompt; Push Notifications + Background Modes (remote notifications) capabilities in Xcode |
| Web | Browser permission prompt; HTTPS only (localhost allowed for dev); a registered service worker. iOS Safari only delivers web push to sites added to the Home Screen (iOS 16.4+), so iOS users should be steered to the native app |

Ask for permission at a meaningful moment (e.g. after the first order is
placed), not on first launch.

## 4. Token registration architecture (planned)

```
App start / login / onTokenRefresh
   -> FirebaseMessaging.getToken(vapidKey: <web only>)
   -> POST /api/v1/notifications/device-tokens   { token, platform, app }
      (authenticated; upsert by token; sets userId + lastSeenAt)
Logout
   -> DELETE /api/v1/notifications/device-tokens/:token
API sends a push
   -> firebase-admin messaging().sendEach(...) to all of the user's tokens
   -> tokens returning "registration-token-not-registered" / invalid-argument
      are deleted immediately
Scheduled clean-up
   -> delete tokens whose lastSeenAt is older than a chosen threshold
      (e.g. 30-60 days, per Firebase's token-management guidance)
```

Rules:
- One user can have many tokens (several devices, app + web).
- A token belongs to at most one user: re-registering an existing token under
  a new user (shared device) moves it.
- Clients re-send the token on every app start so `lastSeenAt` stays fresh,
  and on `onTokenRefresh`.

### Token storage (proposed schema - NOT created)

This depends on authentication, so it belongs in the auth/notifications
phase and needs approval before it is added to the schema:

```prisma
enum DevicePlatform { ANDROID IOS WEB }
enum ClientApp      { CUSTOMER VENDOR }

model DeviceToken {
  id         String         @id @default(auto()) @map("_id") @db.ObjectId
  userId     String         @db.ObjectId
  user       User           @relation(fields: [userId], references: [id], onDelete: Cascade, onUpdate: Cascade)
  token      String         @unique
  platform   DevicePlatform
  app        ClientApp
  lastSeenAt DateTime       @default(now())
  createdAt  DateTime       @default(now())
  updatedAt  DateTime       @updatedAt

  @@index([userId])
}
```

`onDelete: Cascade` is proposed deliberately: tokens are not historical
records, unlike orders and payments.

## 5. Backend credentials

From Firebase console > Project settings > Service accounts > Generate new
private key. Copy three fields of the JSON into the API environment and then
delete the downloaded file:

| Variable | JSON field |
|---|---|
| `FIREBASE_PROJECT_ID` | `project_id` |
| `FIREBASE_CLIENT_EMAIL` | `client_email` |
| `FIREBASE_PRIVATE_KEY` | `private_key` - one line, newlines kept as `\n` (`env.ts` converts them) |

- Render: set as environment variables (or a Secret File) on the API service.
- Use a separate service account per environment.
- Rotation: generate a new key, update Render, redeploy, verify a test push,
  then delete the old key in Google Cloud IAM.
- A leaked key must be deleted in IAM immediately - removing it from Git
  history alone is not enough.
