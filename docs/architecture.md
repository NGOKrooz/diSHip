# gooChop Architecture (Foundation Milestone)

## Overview

gooChop is a multi-vendor food ordering and delivery platform for Kabba, Kogi State.
Phase 1 scope: customer ordering, vendor menu/order management, rider delivery, and
manual admin operation (including manual rider assignment). Phase 2 (gooChop Kitchen)
is explicitly out of scope for now.

## Monorepo layout

```
goochop-app/
├── apps/
│   ├── customer-app/     Flutter - customers
│   ├── vendor-app/       Flutter - vendors
│   ├── rider-app/        Flutter - riders
│   └── admin-dashboard/  React + Vite + TS - admin
├── services/
│   └── api/              goochop-api: Node + Express + TypeScript
├── packages/
│   ├── shared-types/     TS types shared by API and admin dashboard
│   └── ui-kit/           Draft design tokens
├── infra/
│   └── docker-compose.yml  Postgres + Redis
└── docs/
```

Managed as an npm workspaces monorepo at the root (`services/api`,
`apps/admin-dashboard`, `packages/*`). Flutter apps are not part of the npm
workspace graph — they're independent Dart/Flutter projects.

## API module structure

`services/api/src` is organized by technical layer at the top, and by domain
module underneath:

```
src/
├── config/       environment loading
├── middleware/   error handling, 404s
├── utils/        logging, etc.
├── modules/
│   ├── auth/
│   ├── users/
│   ├── vendors/
│   ├── menu/
│   ├── orders/
│   ├── delivery/
│   ├── payments/
│   ├── notifications/
│   ├── reviews/
│   └── health/   (implemented first - process + dependency checks)
├── routes/       versioned route mounting (/api/v1)
├── app.ts        Express app wiring (no listen())
└── server.ts     process entrypoint (listen())
```

Each domain module is expected to eventually contain `routes/`, `controller/`,
`service/`, `types/`, and `validation/` subfolders. Controllers stay thin and
delegate to services; **no business logic lives in route files**. In this
milestone, only `health` has real logic — the rest are scaffolded empty so the
shape of the codebase is established before behavior is added.

`app.ts` (Express wiring) is separated from `server.ts` (process bootstrap) so
the app can be imported and tested (e.g. with supertest) without binding a port.

## Why these technology choices

- **Express + TypeScript**: small team, well-understood, minimal ceremony for
  an MVP. TypeScript catches an entire class of bugs (wrong shapes crossing
  module boundaries) before they reach production.
- **Prisma + PostgreSQL**: relational integrity matters here — orders,
  payments, and status transitions must not go inconsistent. Prisma gives
  type-safe queries and migrations without hand-writing SQL for every change.
- **Redis**: reserved for infrastructure that needs it later (OTP rate
  limiting, caching, job/notification queues). It is deliberately **not** the
  source of truth for orders or payments — Postgres is authoritative.
- **JWT + phone OTP**: OTP is abstracted behind a provider interface so Termii
  can be swapped for another provider later without touching call sites.
- **Flutter**: one codebase per role (customer/vendor/rider) instead of one
  app with role-based views — keeps each app's UI and permissions simple and
  avoids shipping vendor/rider code to customers.
- **React + Vite + TS for admin**: admin is a web-first internal tool; Vite
  gives fast iteration without a heavier framework the team doesn't need yet.

## Auth flow (architecture only in this milestone)

```
Phone number → OTP request → OTP verification → user lookup/creation → JWT issuance → authenticated requests
```

The OTP provider is abstracted behind an interface (Termii first) so it can be
swapped later. Admin uses email + password rather than phone OTP. RBAC covers
CUSTOMER, VENDOR, RIDER, ADMIN — clients may never modify another user's or
vendor's resources.

The `User` model now carries the minimum schema for both flows:
`phoneVerifiedAt` (set once phone OTP verification succeeds) and
`passwordHash` (set only for `ADMIN` users). OTP codes are never persisted in
Postgres — they will live in Redis with a short TTL once auth is implemented.
This milestone only adds the columns; OTP generation/verification and JWT
issuance are still not implemented.

## Order status transitions

Orders move through a fixed state machine:

```
PENDING → ACCEPTED → PREPARING → READY → PICKED_UP → DELIVERED
                                                     ↘ CANCELLED (from most states)
```

Transitions are validated in a service layer — never set directly from a
request body — and every transition is recorded in `OrderStatusHistory` for
auditability.

## Delivery model

Rider assignment is modeled as `Order → Delivery → Rider`, not as a direct
`riderId` on `Order`. `Delivery` is the single source of truth for "who is
delivering this order right now" and its lifecycle (`DeliveryStatus`:
`PENDING → ASSIGNED → ACCEPTED → PICKED_UP → DELIVERED`, with
`CANCELLED`/`FAILED` as terminal off-ramps). See `docs/database.md` for the
full field list and rationale. Delivery/rider assignment logic itself is not
implemented yet — only the schema.

## Payments (architecture only in this milestone)

Endpoints reserved: `POST /payments/initialize`, `POST /payments/webhook`,
`GET /payments/:reference`. Payment status is persisted in Postgres and only
updated via verified webhook events — the frontend never gets to declare a
payment successful. The webhook handler must be idempotent per payment
reference (see `docs/database.md`).

## What is intentionally not built yet

OTP integration, Paystack integration, Firebase, Google Maps, order business
logic, rider assignment logic, and production UI are all out of scope until
the foundation milestone is verified working.
