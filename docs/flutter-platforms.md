# Flutter platforms (customer-app, vendor-app)

Both Flutter apps target **Android, iOS and Web**.

| | Customer | Vendor |
|---|---|---|
| Folder | `apps/customer-app` | `apps/vendor-app` |
| Dart package (`pubspec.yaml` `name`) | `goochop_customer_app` | `goochop_vendor_app` |
| Root widget | `GooChopCustomerApp` | `GooChopVendorApp` |
| Initial route | `/onboarding` | `/auth` |
| SDK constraint | `>=3.3.0 <4.0.0` | `>=3.3.0 <4.0.0` |
| **Android `applicationId`** | **`com.diship.customer`** | **`com.diship.vendor`** |
| **iOS bundle identifier** | **`com.diship.customer`** | **`com.diship.vendor`** |
| Display name | diSHip | diSHip Vendor |

The application IDs are **decided** and must not change once the apps are
registered with Firebase, Google Maps key restrictions, Google Play or App
Store Connect (store IDs are permanent and appear in public store URLs). No
`com.goochop` identifier is used for any app identity. The Dart package names
and root widget classes are internal and stay as they are.

Flutter SDK: pinned in `.flutter-version` (**3.50.2**, Dart 3.14), used by
Codespaces, GitHub Actions and Codemagic alike. No local Flutter install is
needed; see `docs/cloud-development.md`.

## Status

| Item | Status |
|---|---|
| `lib/` source, `pubspec.yaml` | **Implemented** (placeholder screens, named routes) |
| `test/widget_test.dart`, `analysis_options.yaml` | **Implemented** (smoke test per app, `flutter_lints`) |
| `lib/core/api_config.dart` | **Implemented**: `API_BASE_URL` and `DEV_ACCESS_TOKEN` dart-defines (not yet used by any screen). The token is debug-only: always empty in release and profile builds |
| `android/`, `ios/`, `web/` platform folders | **Generated on demand** by `scripts/flutter/create-platforms.sh`; generate once in a Codespace and commit them (below) |
| Firebase / Google Maps native config | **Planned**, documented below and in `docs/integrations/` |

## 1. Generate the platform folders (one-time, in a Codespace)

```bash
npm run flutter:platforms     # both apps; or: bash scripts/flutter/create-platforms.sh customer
git status                    # review: apps/*/android, ios, web, .metadata, .gitignore
git add apps/customer-app apps/vendor-app && git commit -m "chore(apps): generate Flutter platform folders"
```

The script (`scripts/flutter/create-platforms.sh`) is idempotent and safe:

- It runs `flutter create --org com.diship --project-name <customer|vendor>`
  in a **temporary directory** and copies in only the platform folders that
  are missing, so `lib/`, `pubspec.yaml`, `test/` and
  `analysis_options.yaml` are never overwritten. An existing platform folder
  is never touched.
- It sets the display names (Android label, iOS `CFBundleDisplayName` /
  `CFBundleName`, web title and manifest) and adds the Android `INTERNET`
  permission to the release manifest (Flutter only adds it for debug builds).
- It fails unless the result has exactly `com.diship.customer` /
  `com.diship.vendor` as Android `applicationId` and iOS bundle identifier.

The GitHub Actions and Codemagic workflows and `npm run dev:customer|vendor`
run the same script, so builds work before the folders are committed; once
committed, the script does nothing.

Before committing generated folders, check `git diff --stat` and confirm
`android/gradlew` is stored with LF line endings (enforced by `.gitattributes`).

## 2. Verify (per app, in a Codespace)

```bash
cd apps/customer-app
flutter pub get
flutter analyze
flutter test
flutter build web                 # Web
flutter build apk --debug         # Android (Codespaces has no Android SDK by default:
                                  # use the GitHub Actions workflow instead)
```

iOS needs macOS + Xcode: use the Codemagic `ios-compile-check` workflow
(`codemagic.yaml`).

## 3. Build-time configuration (no `.env` files in Flutter apps)

Secrets for native platforms are injected at build time and kept out of Git.

| Setting | Android | iOS | Web |
|---|---|---|---|
| API base URL | `--dart-define=API_BASE_URL=https://.../api/v1` (absolute) | same | default `/api/v1` (same-origin; the dev server proxies it) |
| Dev access token | Never (ignored in release builds; installed apps will get a runtime, short-lived token, see `docs/cloud-development.md`) | Never | Debug web dev server only: `npm run dev:<app>` passes it from the Codespaces secret |
| Google Maps key | `MAPS_API_KEY` in `android/local.properties` (gitignored by Flutter) -> `manifestPlaceholders` -> `com.google.android.geo.API_KEY` meta-data in `AndroidManifest.xml` | `MAPS_API_KEY` in `ios/Flutter/Secrets.xcconfig` (gitignored at repo root) -> Info.plist -> `GMSServices.provideAPIKey` in `AppDelegate` | Maps JavaScript API `<script>` in `web/index.html`; substitute the per-environment browser key at build/deploy time |
| Firebase | `android/app/google-services.json` | `ios/Runner/GoogleService-Info.plist` | `lib/firebase_options.dart` + `web/firebase-messaging-sw.js` |

The Firebase files are produced by `flutterfire configure` per environment
and are gitignored (see `docs/integrations/firebase.md`). Details per
integration: `docs/integrations/google-maps.md`,
`docs/integrations/firebase.md`.

## 4. Plugin and SDK constraints (implementation phase)

Adding `firebase_core`, `firebase_messaging` and `google_maps_flutter` will
likely require raising the minimum Android `minSdk`, the iOS deployment
target, and possibly the Dart SDK lower bound. Check each plugin's current
requirements when adding it, and change constraints only as far as needed.
iOS push additionally requires the Push Notifications and Background Modes
(remote notifications) capabilities in Xcode.
