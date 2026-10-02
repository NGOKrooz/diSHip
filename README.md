# gooChop

**Access to premium Chow for Everyday Living**

gooChop is a multi-vendor food ordering and delivery platform for **Kabba,
Kogi State, Nigeria**. Customers browse local vendors, order meals, pay
online, and receive delivery. Vendors manage their own menus and incoming
orders. Riders handle deliveries. Admin operates the marketplace manually in
Phase 1, including manually assigning riders to orders.

> Phase 2 may introduce a physical eatery, **gooChop Kitchen**. It is out of
> scope for the current build.

This repository is at the **foundation milestone**: infrastructure, API
skeleton, database schema, and placeholder app shells. No business logic
(OTP, payments, order flow, rider assignment) is implemented yet — see
`docs/architecture.md` for what's intentionally deferred and why.

## Repository structure

```
goochop-app/
├── apps/
│   ├── customer-app/      Flutter - customers
│   ├── vendor-app/        Flutter - vendors
│   ├── rider-app/         Flutter - riders
│   └── admin-dashboard/   React + Vite + TypeScript - admin
├── services/
│   └── api/               goochop-api: Node + Express + TypeScript
├── packages/
│   ├── shared-types/      TS types shared between API and admin dashboard
│   └── ui-kit/            Draft design tokens (palette not final)
├── infra/
│   └── docker-compose.yml Postgres + Redis, persistent volumes
├── docs/
│   ├── architecture.md
│   └── database.md
├── .env.example
└── package.json            npm workspaces root
```

See `docs/architecture.md` and `docs/database.md` for details and rationale.

## Prerequisites

- Node.js 20+ and npm 10+
- Docker Desktop (for Postgres + Redis) — or your own local Postgres/Redis
- Flutter SDK 3.x (only needed to run the mobile app shells)

## 1. Install dependencies

From the repo root (installs the API, admin dashboard, and shared packages
via npm workspaces):

```bash
npm install
```

## 2. Start PostgreSQL and Redis

```bash
docker compose -f infra/docker-compose.yml up -d
```

This starts `goochop-postgres` (port 5432) and `goochop-redis` (port 6379) with
persistent named volumes. To stop them:

```bash
docker compose -f infra/docker-compose.yml down
```

## 3. Configure environment variables

```bash
cp services/api/.env.example services/api/.env
```

Edit `services/api/.env` — the defaults match the `docker-compose.yml`
credentials, so if you're using Docker Compose as-is you shouldn't need to
change `DATABASE_URL` or `REDIS_URL`. Leave the third-party keys
(`TERMII_API_KEY`, `PAYSTACK_SECRET_KEY`, etc.) as placeholders for now —
none of those integrations are implemented yet.

## 4. Run Prisma migrations

```bash
cd services/api
npx prisma generate
npx prisma migrate dev
```

This applies the committed migrations in `prisma/migrations/` (starting with
`init`), creating the schema (User, Vendor, MenuItem, Rider, Address, Order,
OrderItem, OrderStatusHistory, Payment, Review, Delivery) in the
`goochop_dev` database.

## 5. Start the API

```bash
npm run dev --workspace=services/api
# or from services/api: npm run dev
```

Verify it's up:

```bash
curl http://localhost:4000/api/v1/health
# {"status":"ok","service":"goochop-api"}

curl http://localhost:4000/api/v1/health/ready
# {"status":"ok","service":"goochop-api","dependencies":{"database":"ok"}}
```

## 6. Start the admin dashboard

```bash
npm run dev --workspace=apps/admin-dashboard
```

Open the printed local URL (typically http://localhost:5173). You should see
placeholder screens for Login, Dashboard, Vendor Management, Order
Monitoring, Rider Management, and Analytics.

## 7. Run the Flutter apps

Each Flutter app (`apps/customer-app`, `apps/vendor-app`, `apps/rider-app`)
was hand-scaffolded (this environment doesn't have the Flutter SDK
installed) with a `pubspec.yaml` and a `lib/` tree using clean,
feature-folder organization, but **no platform (`android/`, `ios/`) folders
yet**. On a machine with Flutter installed, generate those and fetch
packages once per app:

```bash
cd apps/customer-app
flutter create --org com.goochop .   # adds android/ios/etc. around the existing lib/
flutter pub get
flutter run
```

Repeat for `apps/vendor-app` and `apps/rider-app`. Each app boots straight
into its first placeholder screen (onboarding / login) and can navigate
between the scaffolded feature screens via named routes in `lib/main.dart`.

## Development principles for this repo

- Backend business logic lives in `service/` files, never in `routes/`.
- Money is always an integer kobo value — never a float.
- Order status changes only happen through validated transitions, recorded
  in `OrderStatusHistory`.
- Payment status is only ever updated from a verified webhook, never trusted
  from the client.
- The brand palette in `packages/ui-kit` is a draft — do not treat it as
  final.
