# diSHip Architecture

Status labels used throughout the docs:

- **Implemented** - code exists and runs.
- **Configuration-ready** - environment variables, templates and setup docs
  exist; no integration code.
- **Planned** - designed for the MVP, not implemented.
- **Deferred** - explicitly out of MVP scope.

## Overview

diSHip (Dish Ship) is a multi-vendor food ordering and delivery platform for
Kabba, Kogi State. The MVP has exactly **three interfaces**, **one central API**, and
**one database**:

```
 Customer app   (Flutter: Android, iOS, Web) ─┐
 Vendor app     (Flutter: Android, iOS, Web) ─┼─► goochop-api  /api/v1/  ─┬─► MongoDB     (source of truth; Atlas in production)
 Admin dashboard (React + Vite + TS: Web)    ─┘   Node + Express + TS      ├─► Redis       (ephemeral: OTP TTL, rate limits, queues)
                                                  Prisma ORM               └─► External: Firebase FCM, Google Maps,
                                                                                         Cloudinary, Termii, Paystack
```

| Interface | Users | MVP responsibilities |
|---|---|---|
| Customer app | Customers | Browse vendors and menus, cart, checkout and payment, order tracking, saved addresses (map pin), push notifications |
| Vendor app | Vendors | Menu items, images and availability; vendor location; incoming orders and order progress; push notifications |
| Admin dashboard | diSHip staff | Vendors, orders and riders; **manual rider assignment**; delivery status updates on the rider's behalf; order/delivery locations on a map; basic analytics |

Phase 2 (diSHip Kitchen) is out of scope.

## Riders in the MVP

There is **no rider app and no rider login**. Riders are operational records
owned by admin:

- Admin creates, edits, activates and deactivates `Rider` records (name,
  phone).
- Admin assigns a rider to an order's `Delivery` and contacts the rider
  outside the platform (phone call / WhatsApp).
- Admin records delivery progress (`ASSIGNED -> ... -> DELIVERED` or
  `FAILED`/`CANCELLED`) in the dashboard on the rider's behalf.
- Riders receive no push notifications from the platform.

A `Rider` has no `User` account: it carries its own `fullName` and unique
`phone`. (The PostgreSQL schema kept an optional `userId` link for a possible
future rider app; the MongoDB schema drops it. See `docs/database.md`.)

## Monorepo layout

```
diSHip/
├── apps/
│   ├── customer-app/     Flutter - customers (Android, iOS, Web)
│   ├── vendor-app/       Flutter - vendors (Android, iOS, Web)
│   └── admin-dashboard/  React + Vite + TS - admin (incl. rider management)
├── services/
│   └── api/              goochop-api: Node + Express + TypeScript + Prisma
├── packages/
│   ├── shared-types/     TS types shared by API and admin dashboard
│   └── ui-kit/           Draft design tokens
├── infra/
│   └── docker-compose.yml  MongoDB replica set + Redis (local development)
└── docs/
    ├── architecture.md, database.md, mongodb-atlas.md, configuration.md, flutter-platforms.md
    └── integrations/     firebase.md, google-maps.md, cloudinary.md
```

npm workspaces cover `services/api`, `apps/admin-dashboard` and `packages/*`.
The Flutter apps are independent Dart projects (no pub workspace).

## API module structure

`services/api/src` is organised by technical layer at the top, and by domain
module underneath:

```
src/
├── config/       environment loading (env.ts)
├── middleware/   error handling, 404s
├── utils/        logging
├── modules/
│   ├── auth/ users/ vendors/ menu/ orders/ delivery/
│   ├── payments/ notifications/ reviews/   (empty scaffolds)
│   └── health/   (implemented - liveness + DB readiness)
├── routes/       versioned route mounting (/api/v1)
├── app.ts        Express app wiring (no listen())
└── server.ts     process entrypoint (listen())
```

Each domain module will contain `routes/`, `controller/`, `service/`,
`types/` and `validation/`. Controllers stay thin and delegate to services;
**no business logic lives in route files**. `app.ts` is separate from
`server.ts` so the app can be tested without binding a port.

## Component status

| Component | Status |
|---|---|
| API skeleton, `/api/v1/health`, `/api/v1/health/ready` (pings MongoDB, 5 s timeout) | Implemented |
| Prisma schema on MongoDB (12 models, `db push`); PostgreSQL migrations archived | Implemented |
| Admin dashboard shell (6 placeholder pages) | Implemented |
| Customer / vendor Flutter `lib/` shells (placeholder screens) | Implemented |
| Flutter `android/`, `ios/`, `web/` platform folders | Planned - not generated yet (see `docs/flutter-platforms.md`) |
| Redis | Configuration-ready - runs in Docker Compose; no client in the API; not checked by `/health/ready` |
| Firebase / FCM | Configuration-ready |
| Google Maps | Configuration-ready |
| Cloudinary | Configuration-ready |
| Termii OTP, Paystack payments | Configuration-ready (placeholders only) |
| Auth, menus, orders, payments, delivery assignment, notifications | Planned |

## Data stores

- **MongoDB** (Atlas in production) is the single source of truth for users, vendors, menus,
  riders, orders, deliveries, payments and reviews. All money is integer kobo.
- **Redis** holds only ephemeral, reconstructible data: OTP codes with a TTL,
  rate-limit counters, caches and job/notification queues. Losing Redis must
  never lose an order or payment. It is not a hard dependency until a feature
  that needs it (OTP) is built.

## Integration boundaries

The API is the trusted boundary for every third-party secret. Clients only
ever hold public or restricted credentials.

| Integration | Clients do | API does | Secret held only by API |
|---|---|---|---|
| Firebase FCM | Request permission, get FCM token, register it with the API, display notifications | Store tokens, send pushes via Firebase Admin SDK, prune invalid tokens | Service-account private key |
| Google Maps | Render maps, pin-drop (Android/iOS/browser keys, each restricted) | Optional server-side reverse geocoding; future routing | Server key |
| Cloudinary | Upload directly to Cloudinary with API-signed params; render transformed URLs | Authorise and sign uploads, verify and store `publicId`, delete replaced images | API secret |
| Paystack | Open the checkout URL returned by the API | Initialise transactions, verify webhooks, update payment status | Secret key |
| Termii | Enter phone number and OTP | Send and verify OTP | API key |

Details: `docs/integrations/firebase.md`, `docs/integrations/google-maps.md`,
`docs/integrations/cloudinary.md`. Variables and deployment:
`docs/configuration.md`.

## Why these technology choices

- **Single backend**: every interface talks to the same `goochop-api`. No
  per-app backends and no microservices: one deployable, one schema, one
  place to enforce business rules.
- **Express + TypeScript**: small team, well understood, minimal ceremony.
- **Prisma + MongoDB (Atlas)**: Prisma gives type-safe queries, enforces the
  relations and delete rules that MongoDB itself lacks, and runs multi-document
  writes (orders, payments, status transitions) as transactions. The project
  started on PostgreSQL; the schema moved to MongoDB with the same models and
  rules (see `docs/database.md`).
- **Flutter**: one codebase per mobile role (customer, vendor) covering
  Android, iOS and Web, without shipping vendor code to customers.
- **No rider app in the MVP**: riders are few and coordinated by staff; a
  third app would add build, release and support cost without changing what
  the business can do on day one.
- **React + Vite + TS for admin**: web-only internal tool; fast iteration.

## Auth flow (planned)

```
Phone number -> OTP request -> OTP verification -> user lookup/creation -> JWT issuance -> authenticated requests
```

- Customers and vendors: phone + OTP (Termii, behind a provider interface).
- Admin: email + password (stored in `AdminCredential`).
- Riders: **no authentication** in the MVP.
- RBAC roles: CUSTOMER, VENDOR, ADMIN in use; RIDER remains in the enum for a
  possible future rider app. Clients may never modify another user's or
  vendor's resources.
- OTP codes live in Redis with a short TTL, never in the database.

## Order status transitions (planned)

```
PENDING -> ACCEPTED -> PREPARING -> READY -> PICKED_UP -> DELIVERED
                                                        ↘ CANCELLED (allowed source states to be defined)
```

Transitions are validated in the service layer - never set directly from a
request body - and every transition is written to `OrderStatusHistory`.

## Delivery model (schema implemented, logic planned)

Rider assignment is `Order -> Delivery -> Rider`. `Delivery` is the single
source of truth for "who is delivering this order right now"
(`DeliveryStatus`: `PENDING -> ASSIGNED -> ACCEPTED -> PICKED_UP -> DELIVERED`,
with `CANCELLED`/`FAILED` as off-ramps). In the MVP every `Delivery`
transition is made by an admin user; there is no automatic dispatch.

## Payments (planned)

Endpoints reserved: `POST /payments/initialize`, `POST /payments/webhook`,
`GET /payments/:reference`. Payment status is only updated from a verified
webhook - the client can never declare a payment successful. The webhook
handler is idempotent per payment `reference`.

## MVP vs. deferred

**Planned for the MVP:** phone OTP + JWT auth (customers, vendors); admin
email + password; vendor menu and image management; vendor location;
customer ordering with map-pin addresses; Paystack checkout; order tracking;
FCM push to customer and vendor apps; admin oversight of vendors, orders and
riders; manual rider assignment and admin-recorded delivery progress;
reviews.

**Deferred:** rider app and rider login; automatic dispatch/matching; live
rider location tracking; route optimisation and Routes API distance/ETA;
Places autocomplete (re-assess after launch); admin browser push; diSHip
Kitchen (Phase 2).
