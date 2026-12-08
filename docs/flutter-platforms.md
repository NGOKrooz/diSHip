# Flutter platforms (customer-app, vendor-app)

Both Flutter apps target **Android, iOS and Web**.

| | Customer | Vendor |
|---|---|---|
| Folder | `apps/customer-app` | `apps/vendor-app` |
| Dart package (`pubspec.yaml` `name`) | `goochop_customer_app` | `goochop_vendor_app` |
| Root widget | `GooChopCustomerApp` | `GooChopVendorApp` |
| Initial route | `/onboarding` | `/auth` |
| SDK constraint | `>=3.3.0 <4.0.0` | `>=3.3.0 <4.0.0` |

## Status

| Item | Status |
|---|---|
| `lib/` source, `pubspec.yaml` | **Implemented** (placeholder screens, named routes) |
| `android/`, `ios/`, `web/` platform folders | **Not generated yet.** Requires the Flutter SDK, which was not available in the environment that prepared this repo |
| Firebase / Google Maps native config | **Planned**, documented below and in `docs/integrations/` |

## 1. Generate the platform folders (one-time, per app)

Run on a machine with the Flutter SDK (iOS builds additionally need macOS + Xcode).
`flutter create` does **not** overwrite existing files (`lib/main.dart`,
`pubspec.yaml`) unless `--overwrite` is passed — do not pass it.

```bash
cd apps/customer-app
flutter create --org com.goochop --project-name goochop_customer_app --platforms android,ios,web .

cd ../vendor-app
flutter create --org com.goochop --project-name goochop_vendor_app --platforms android,ios,web .
```

Resulting identifiers (Flutter derives them from `--org` + `--project-name`):

| | Android `applicationId` | iOS bundle identifier |
|---|---|---|
| Customer | `com.goochop.goochop_customer_app` | `com.goochop.goochopCustomerApp` |
| Vendor | `com.goochop.goochop_vendor_app` | `com.goochop.goochopVendorApp` |

These are distinct and under `com.goochop`, as required. **Decision needed
before the first store upload or Firebase/Maps registration:** keep these, or
switch to shorter IDs such as `com.goochop.customer` / `com.goochop.vendor`
(edit `applicationId`/`namespace` in `android/app/build.gradle(.kts)`, move
`MainActivity` to the matching package path, and change
`PRODUCT_BUNDLE_IDENTIFIER` in Xcode). Store IDs cannot be changed after
publishing, and Firebase apps and Maps key restrictions are tied to them.

> **Rebrand (Dish Ship / diSHip):** the `com.goochop` IDs above predate the
> rebrand. Nothing has been generated or registered yet, so this is the
> cheapest moment to change them: store IDs appear in public store URLs and
> are permanent. Choose the final organisation prefix (for example
> `com.diship`, ideally matching a domain the business controls) **before**
> running `flutter create`, and pass it as `--org`. The Dart package names
> and root widget classes are internal and can stay as they are.

### Clean-up after `flutter create`

`flutter create` also adds files that do not match this project:

- `test/widget_test.dart` references a `MyApp` counter widget that does not
  exist here, so `flutter analyze` / `flutter test` will fail until it is
  replaced with a smoke test of `GooChopCustomerApp` / `GooChopVendorApp`.
- `README.md`, `analysis_options.yaml`, `.metadata`, `.gitignore` (per app):
  keep `analysis_options.yaml`, `.metadata` and `.gitignore`; delete or
  replace the generated `README.md`.

Before committing generated folders, check `git diff --stat` and confirm
`android/gradlew` is stored with LF line endings (enforced by `.gitattributes`).

## 2. Verify (per app)

```bash
flutter pub get
flutter analyze
flutter build apk          # Android
flutter build web          # Web
flutter build ios --no-codesign   # iOS - macOS + Xcode only
```

## 3. Build-time configuration (no `.env` files in Flutter apps)

Secrets for native platforms are injected at build time and kept out of Git.

| Setting | Android | iOS | Web |
|---|---|---|---|
| API base URL (later) | `--dart-define=API_BASE_URL=...` | same | same |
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
