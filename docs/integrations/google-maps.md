# Google Maps

**Status: configuration-ready, not implemented.** No Maps SDK is installed,
no key exists, and no map screen is built. Rider assignment stays manual;
there is no automatic dispatch, live rider tracking or route optimisation in
the MVP.

## MVP use cases

| # | Use case | Interface | Data |
|---|---|---|---|
| 1 | Customer picks a delivery address by dropping a pin (plus free-text line/landmark) | Customer app | `Address.latitude/longitude` (already in schema) |
| 2 | Show the delivery location on a map | Customer app (order tracking), admin | `Address` lat/lng |
| 3 | Show the vendor's location | Customer app (vendor details), vendor app (set own location), admin | **Vendor has no coordinates yet** - see "Schema gaps" |
| 4 | Admin sees vendor (pickup) and customer (drop-off) for an order, to brief the rider | Admin dashboard | Vendor + Address lat/lng |
| 5 | Route/distance estimation (e.g. distance-based delivery fee) | API | **Future** - not needed for manual assignment |

Pin-drop is the primary address input on purpose: many Kabba addresses are
informal, so a map pin plus a landmark description is more reliable than
address search.

## Which APIs to enable

Enable only what is listed as **Required** at launch.

| API | Status | Purpose | Used by |
|---|---|---|---|
| Maps SDK for Android | **Required** | Interactive map + pin-drop in the Android apps | Customer, vendor (Android) |
| Maps SDK for iOS | **Required** | Same on iOS | Customer, vendor (iOS) |
| Maps JavaScript API | **Required** | Maps in Flutter Web (`google_maps_flutter_web` loads it) and in the admin dashboard | Customer/vendor Web, admin |
| Geocoding API | Optional (recommended) | Reverse-geocode a dropped pin into a suggested address line, server-side | API |
| Places API | Not for MVP | Address autocomplete; coverage of small-town POIs is uncertain and it is billed per session. Re-assess after launch | - |
| Routes API | Deferred | Distance/ETA for fees or dispatch. Only needed if the delivery-fee model becomes distance-based | API |

Not needed: Directions/Distance Matrix (legacy; Routes API replaces them),
Maps Static API, Street View.

## Keys and restrictions

Use **separate keys per platform and per environment** (dev / prod). A key
shipped in an app or web page can be extracted - its restrictions are the
protection.

| Key | Application restriction | API restriction | Lives in |
|---|---|---|---|
| Android | Android apps: `com.diship.customer` and `com.diship.vendor` + SHA-1 of debug, release **and Play App Signing** certificates | Maps SDK for Android | `android/local.properties` -> manifest placeholder (not in Git) |
| iOS | iOS apps: `com.diship.customer` and `com.diship.vendor` | Maps SDK for iOS | `ios/Flutter/Secrets.xcconfig` (not in Git) |
| Browser - customer/vendor web | HTTP referrers: the customer and vendor web domains (dev key: `http://localhost:*`) | Maps JavaScript API | `web/index.html`, injected at build time |
| Browser - admin | HTTP referrers: admin domain(s) on Vercel, incl. preview domains if used | Maps JavaScript API | `VITE_GOOGLE_MAPS_BROWSER_KEY` (Vercel env var) |
| Server | IP addresses, if the Render service has stable outbound IPs; otherwise API restriction + quotas only | Geocoding API (later also Routes API) | `GOOGLE_MAPS_SERVER_KEY` (API env only) |

Rules:
- The server key is never used in, or shipped to, any client.
- No key is left unrestricted, including dev keys.
- Package names / bundle IDs are final (`com.diship.customer`,
  `com.diship.vendor`; see `docs/flutter-platforms.md`).

## Platform setup (implementation phase)

- **Flutter (Android, iOS, Web):** add `google_maps_flutter`. Android: add
  `<meta-data android:name="com.google.android.geo.API_KEY" android:value="${mapsApiKey}"/>`
  to `AndroidManifest.xml` and feed `mapsApiKey` from `local.properties` via
  `manifestPlaceholders`. iOS: call `GMSServices.provideAPIKey` in
  `AppDelegate` with the value read from Info.plist. Web: add the Maps
  JavaScript API `<script>` to `web/index.html`.
- **Admin (React):** load the Maps JavaScript API with
  `VITE_GOOGLE_MAPS_BROWSER_KEY`; choose a loader library at implementation
  time.
- **API:** call Geocoding over HTTPS with `GOOGLE_MAPS_SERVER_KEY`; no SDK
  dependency is required.

## Billing, quotas and rotation

- Maps Platform requires a Google Cloud billing account. Pricing is per SKU,
  with monthly free usage on many SKUs; check the current pricing page before
  launch, since Google has changed the model before (March 2025).
- In Google Cloud console set: a **budget with alerts**, and **per-API daily
  quota caps** (especially Maps JavaScript API and Geocoding) so a leaked or
  abused key cannot run up unbounded cost.
- Monitor usage per key (APIs & Services > Metrics).
- Rotation: create a new key with identical restrictions, ship it (app
  release / env var change), watch the old key's traffic fall to zero, then
  delete it. Mobile keys rotate slowly because old app versions keep using
  them, so plan rotation together with forced-update policy.

## Schema gaps (proposed - NOT created)

- `Vendor.latitude Float?`, `Vendor.longitude Float?` - vendor pickup
  location (use cases 3 and 4). `Vendor.address` is free text only.
- Optional `Address.landmark String?` - if `line2` is not enough for
  landmark directions.

Add these in the vendor/address implementation phase, with approval, as
optional fields applied with `prisma db push`.
