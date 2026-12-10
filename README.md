# diSHip

**Access to premium Chow for Everyday Living**

**diSHip** (full brand name **Dish Ship**) is a multi-vendor food ordering and delivery platform for **Kabba,
Kogi State, Nigeria**. Customers browse local vendors, order meals, pay
online and receive delivery. Vendors manage their menus and incoming orders.
diSHip staff run the marketplace from an admin dashboard, including
**riders, who are admin-managed records with no app or login**: admin assigns
deliveries manually and coordinates riders by phone or WhatsApp.

> Phase 2 may introduce a physical eatery, **diSHip Kitchen**. It is out of
> scope for the current build.

**Current state: foundation + integration readiness.** Infrastructure, API
skeleton with health checks, database schema, placeholder app shells, and
documented configuration for Firebase, Google Maps and Cloudinary. No
business logic (auth, ordering, payments, delivery assignment) is
implemented yet. See [Status](#status).

## Applications

Three interfaces, one central API, one database:

```
 Customer app    (Flutter: Android, iOS, Web) ─┐
 Vendor app      (Flutter: Android, iOS, Web) ─┼─► goochop-api /api/v1/ ─┬─► MongoDB (source of truth)
 Admin dashboard (React + Vite + TS: Web)     ─┘                          ├─► Redis
                                                                          └─► Firebase FCM, Google Maps, Cloudinary,
                                                                              Termii, Paystack
```

| Interface | Path | Users | Responsibilities (MVP) |
|---|---|---|---|
| Customer app | `apps/customer-app` | Customers | Browse vendors/menus, cart, checkout + payment, order tracking, map-pin addresses, push notifications |
| Vendor app | `apps/vendor-app` | Vendors | Menu items, images and availability, vendor location, incoming orders, push notifications |
| Admin dashboard | `apps/admin-dashboard` | diSHip staff | Vendors, orders, riders; manual rider assignment; delivery updates on the rider's behalf; maps; basic analytics |
| API | `services/api` | All of the above | All business rules, persistence, and every third-party secret |

## Technology stack

| Layer | Technology |
|---|---|
| Mobile + web clients | Flutter / Dart (customer, vendor) |
| Admin | React 19, Vite, TypeScript, React Router |
| API | Node.js, Express, TypeScript (`/api/v1/`) |
| Database | MongoDB via Prisma 5 (MongoDB Atlas in production, MongoDB 8 in Docker locally) |
| Cache / queues | Redis 7 |
| Integrations | Firebase Cloud Messaging, Google Maps, Cloudinary, Termii (OTP), Paystack (payments) |
| Development environment | GitHub Codespaces (cloud), MongoDB Atlas dev cluster; Docker Compose optional for local work |
| CI builds (manual only) | GitHub Actions (Flutter web + Android APK), Codemagic (iOS compile check) |
| Deployment (planned, **disabled**) | API on Render, admin on Vercel, database on MongoDB Atlas |

## Repository structure

```
diSHip/
├── apps/
│   ├── customer-app/      Flutter - customers
│   ├── vendor-app/        Flutter - vendors
│   └── admin-dashboard/   React + Vite + TypeScript - admin (incl. rider management)
├── services/
│   └── api/               goochop-api: Express + TypeScript + Prisma
│       └── prisma/        schema.prisma (+ archived PostgreSQL migrations/)
├── packages/
│   ├── shared-types/      TS types shared by API and admin dashboard
│   └── ui-kit/            Draft design tokens (palette not final)
├── infra/
│   └── docker-compose.yml MongoDB (replica set) + Redis for optional local development
├── scripts/
│   ├── flutter/           install-flutter.sh, create-platforms.sh (com.diship.* app IDs)
│   ├── dev/               flutter-web.sh, api-proxy.mjs (adds the dev token server-side),
│   │                      api-port.sh (port visibility), check-web-token.sh
│   └── db/                backup.sh (mongodump), atlas-ip.sh (Atlas IP allowlisting help)
├── .devcontainer/         GitHub Codespaces definition (2-core, Node 24, Flutter)
├── .github/workflows/     flutter-builds.yml: manual web + Android APK builds
├── codemagic.yaml         Manual iOS compile check on Codemagic
├── .flutter-version       Pinned Flutter SDK (3.50.2) for Codespaces and CI
├── docs/
│   ├── cloud-development.md  Codespaces, previews, phone testing, builds, costs, backups
│   ├── architecture.md    System design, boundaries, MVP vs deferred
│   ├── database.md        Models, MongoDB rules, schema workflow
│   ├── mongodb-atlas.md   Creating and connecting the Atlas database
│   ├── configuration.md   Environment variables, secrets, Render/Vercel
│   ├── flutter-platforms.md  Android/iOS/Web setup for the Flutter apps
│   └── integrations/      firebase.md, google-maps.md, cloudinary.md
├── .env.example           Index of the per-component env templates
└── package.json           npm workspaces root
```

npm workspaces: `services/api`, `apps/admin-dashboard`, `packages/*`. The
Flutter apps are independent Dart projects managed with `flutter`.

## Cloud development (recommended)

Development runs entirely in the cloud; your computer needs only a web
browser (or VS Code). No local Node.js, Flutter, Android Studio, Xcode,
Docker or MongoDB.

| What | Where |
|---|---|
| Code, API, admin, Flutter web apps, dependencies, build outputs | GitHub Codespace (`.devcontainer/`) |
| Database | MongoDB Atlas free dev cluster |
| Android APK builds | GitHub Actions, started by hand |
| iOS builds | Codemagic, started by hand |

```bash
# in the Codespace terminal
npm run dev:api        # API on port 4000 (private)
npm run dev:admin      # admin on port 5173
npm run dev:customer   # customer Flutter web app on port 8080
npm run dev:vendor     # vendor Flutter web app on port 8081
```

One-time account setup, starting/stopping, phone testing, builds, costs and
backups: **[docs/cloud-development.md](docs/cloud-development.md)**.

## Local setup (optional)

Only if you prefer to work on your own machine. Required tools:

| Tool | Needed for |
|---|---|
| Node.js 20+ (24 recommended, as in Codespaces) and npm 10+ | API, admin, Prisma |
| Docker Desktop, or a MongoDB Atlas dev cluster (+ local Redis 7) | Local database and Redis |
| Flutter SDK (version in `.flutter-version`) | Customer and vendor apps |
| Android SDK / Android Studio | Android builds |
| macOS + Xcode | iOS builds (cannot be built on Windows/Linux) |

### 1. Install dependencies

```bash
npm ci            # exact install from package-lock.json (use npm install only to change deps)
```

### 2. Start MongoDB and Redis

```bash
npm run infra:up      # docker compose -f infra/docker-compose.yml up -d
npm run infra:down    # stop; named volumes (data) are kept
```

The MongoDB container is a single-node replica set (Prisma requires one).
To use a MongoDB Atlas cluster instead, see
[docs/mongodb-atlas.md](docs/mongodb-atlas.md).

### 3. Configure environment

```bash
cp services/api/.env.example services/api/.env
cp apps/admin-dashboard/.env.example apps/admin-dashboard/.env.local   # optional for now
```

The API defaults match `docker-compose.yml`. Integration keys stay as
placeholders until those features are built. Variable reference and
secret-handling rules: [docs/configuration.md](docs/configuration.md).

### 4. Database

```bash
npm run db:push      # prisma db push: creates collections + indexes, generates Prisma Client
```

MongoDB uses `prisma db push`, not Prisma Migrate. Schema workflow and data
rules: [docs/database.md](docs/database.md).

### 5. Run

```bash
npm run dev:api      # http://localhost:4000/api/v1
npm run dev:admin    # http://localhost:5173
```

```bash
curl http://localhost:4000/api/v1/health
# {"status":"ok","service":"goochop-api"}
curl http://localhost:4000/api/v1/health/ready
# 200 {"status":"ok",...,"dependencies":{"database":"ok"}}
# 503 {"status":"degraded",...,"dependencies":{"database":"error"}} when MongoDB is unreachable (within ~5 s)
```

### 6. Flutter apps

App IDs: `com.diship.customer` and `com.diship.vendor` (Android and iOS).
The `android/`, `ios/` and `web/` platform folders are generated by
`npm run flutter:platforms` (run it once in a Codespace and commit the
result; see [docs/flutter-platforms.md](docs/flutter-platforms.md)). Then:

```bash
npm run dev:customer     # or dev:vendor: Flutter web dev server with the /api proxy
```

## Build and verification commands

```bash
npm run build:api        # prisma client must be generated first
npm run build:admin
npm run build            # both

cd services/api
npx prisma validate      # needs DATABASE_URL set to a mongodb:// URL

# Flutter (per app, in a Codespace)
flutter analyze
flutter test
flutter build web
```

Android APKs and the iOS compile check run in the cloud, on demand only:
GitHub → **Actions → Flutter builds → Run workflow**, and Codemagic →
**Start new build → ios-compile-check**. See
[docs/cloud-development.md](docs/cloud-development.md).

## Status

| Area | Status |
|---|---|
| API skeleton, health + readiness endpoints | Implemented |
| Prisma schema on MongoDB (12 models, applied with `db push`) | Implemented; PostgreSQL migrations archived |
| Admin dashboard shell, Flutter `lib/` shells | Implemented (placeholder screens) |
| Cloud development (Codespaces, manual GitHub Actions / Codemagic builds, dev access token) | Implemented; needs one-time account setup ([guide](docs/cloud-development.md)) |
| Flutter Android/iOS/Web platform folders | Script ready (`npm run flutter:platforms`); to be generated and committed from a Codespace |
| Production deployment | Disabled (planned: Render, Vercel, Atlas) |
| Firebase FCM, Google Maps, Cloudinary | Configuration-ready (env vars + docs, no code) |
| Termii OTP, Paystack | Configuration-ready (placeholders) |
| Redis | Runs locally; not used by code yet |
| Auth, menus, ordering, payments, delivery assignment, notifications | Planned |
| Rider app, automatic dispatch, live tracking, routing, diSHip Kitchen | Deferred |

## Brand and naming

The product's official name is **Dish Ship**, stylised **diSHip**. Use
`diSHip` in every interface, page title, piece of metadata and customer-facing
text; use `Dish Ship` where the full name is needed (for example legal text or
a first mention). The product was previously called gooChop; this repository
([NGOKrooz/diSHip](https://github.com/NGOKrooz/diSHip)) continues the full
history of the former `NGOKrooz/gooChop` repository.

Some technical identifiers keep the old `goochop` name on purpose. Renaming
them would break existing setups or needs its own coordinated migration, and
none of them is shown to customers:

| Identifier | Where | Why it is kept |
|---|---|---|
| `goochop-app`, `goochop-api`, `@goochop/*` | npm package names, `package-lock.json`, `--workspace` scripts | Renaming requires regenerating the lockfile and workspace links; no user impact |
| `"service": "goochop-api"` | `/api/v1/health` and `/health/ready` responses | Machine-readable API contract that monitors may match on |
| `goochop-redis` container, `goochop-redis-data` volume | `infra/docker-compose.yml` | Renaming the volume would orphan existing local Redis data |
| `goochop_customer_app`, `goochop_vendor_app`, `GooChopCustomerApp`, `GooChopVendorApp` | Flutter `pubspec.yaml` names, root widget classes | Internal Dart identifiers. The app identities (Android `applicationId`, iOS bundle ID) are `com.diship.customer` / `com.diship.vendor`: see [docs/flutter-platforms.md](docs/flutter-platforms.md) |

## Development principles

- One central backend (`services/api`) serves every interface: no per-app
  backends, no microservices.
- Backend business logic lives in `service/` files, never in `routes/`.
- Money is always an integer kobo value, never a float.
- Order status changes only happen through validated transitions, recorded
  in `OrderStatusHistory`.
- Payment status is only updated from a verified webhook, never trusted from
  the client.
- Third-party secrets live only in the API's environment; clients hold only
  public or restricted keys.
- Schema changes go through `schema.prisma` and `prisma db push`, never with
  `--accept-data-loss` in production. Existing documents are backfilled with
  a reviewed script, never fixed by dropping data.
- Every database write goes through Prisma Client, which enforces relations
  and delete rules (MongoDB has no foreign keys).
- The brand palette in `packages/ui-kit` is a draft.
