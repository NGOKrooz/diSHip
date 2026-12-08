# diSHip Database

**MongoDB** (MongoDB Atlas in production) via **Prisma 5**. The schema lives at
`services/api/prisma/schema.prisma`. MongoDB is the single source of truth;
Redis never holds authoritative data.

**Status:** schema implemented for MongoDB and applied with `prisma db push`.
No application code reads or writes these models yet (only the readiness
check pings the database). Creating and connecting the Atlas database:
[mongodb-atlas.md](mongodb-atlas.md).

## Schema workflow

Prisma Migrate does not support MongoDB, so there are no migration files for
it. The schema file is the definition, and `prisma db push` applies it:

```bash
cd services/api
npx prisma validate          # check the schema
npm run db:push              # = prisma db push: create collections + indexes, regenerate Prisma Client
```

What `db push` does on MongoDB, and what it does not:

- It creates collections and the indexes declared in the schema (`@id`,
  `@unique`, `@@index`). Declare every index in the schema: an index created
  by hand (Atlas, Compass, `mongosh`) is not part of the schema, may be
  removed by a later `db push`, and should not be relied on.
- It **does not rewrite existing documents.** Renaming a field, changing its
  type or making it required leaves old documents as they were, and Prisma
  fails when it reads an old document that lacks a required field. Add new
  fields as optional (or with a `@default`, which only applies to new
  documents) and backfill existing documents with a reviewed one-off script
  before making a field required.
- It refuses changes that could lose data unless `--accept-data-loss` is
  passed. Never pass that flag against production.

## PostgreSQL history (archived)

The project started on PostgreSQL. `services/api/prisma/migrations/` holds the
two migrations that were applied there. They are **kept unchanged as
history**; they do not apply to MongoDB and no `prisma migrate` command is used
any more.

| Migration | Purpose |
|---|---|
| `20261002140657_init` | Initial PostgreSQL schema: 11 models, enums, indexes, foreign keys |
| `20261112220500_rider_operational_identity` | Riders got their own `fullName` and unique `phone`; `Rider.userId` became optional |

No data was migrated: no environment held real data (no application code
wrote to the database). The MongoDB schema keeps the same models and business
rules, with the changes described under "Changes from the PostgreSQL schema".

## IDs

Every document's primary key is MongoDB's `_id`, an **ObjectId**, generated
when the document is created (`@id @default(auto()) @map("_id") @db.ObjectId`).
Prisma exposes it as `id`, a 24-character hex string. Every relation field
(`vendorId`, `orderId`, ...) is also stored as an ObjectId (`@db.ObjectId`).

The API must validate incoming IDs (24 hex characters) before querying: a
malformed ID makes Prisma throw (`P2023`) rather than return "not found", so
it would surface as a 500 instead of a 400/404.

## Money handling

All monetary values are stored as **integers in kobo** (NGN minor unit) —
never floats — to avoid rounding/precision bugs:

- `MenuItem.priceKobo`
- `Order.subtotalKobo`, `Order.deliveryFeeKobo`, `Order.totalKobo`
- `OrderItem.unitPriceKobo`, `OrderItem.totalPriceKobo`
- `Payment.amountKobo`

Any UI must divide by 100 only at the point of display; all arithmetic and
storage stays in integer kobo. Prisma `Int` is a 32-bit integer, as it was in
PostgreSQL: one stored value can be at most 2,147,483,647 kobo (about
₦21.4 million). Totals across many orders are computed, never stored, so they
are not limited by this; if a single stored amount could ever exceed it,
change that field to `BigInt`.

## Models (12)

- **User** — sign-in identity (`role: CUSTOMER | VENDOR | RIDER | ADMIN`),
  identified by a unique `phone`. `phoneVerifiedAt` is set once the phone
  number has completed OTP verification. OTP codes are never stored in the
  database; they live in Redis with a short TTL once auth is implemented.
  A `Vendor` links back to exactly one `User` (one business per owning user).
- **AdminCredential** — email + password login for an `ADMIN` user: required,
  unique `email` and `userId`, plus `passwordHash`. Store emails lowercased;
  the API must only create these for `ADMIN` users.
- **Vendor** — a food business; owns `MenuItem`s and receives `Order`s.
- **MenuItem** — belongs to a `Vendor`; referenced by `OrderItem`.
- **Rider** — delivery agent, managed by admin; has its own `fullName` and
  unique `phone`; owns the `Delivery` records it is assigned to. Riders have
  no `User` account (see "Riders" below).
- **Address** — belongs to a `User`; an `Order` references one as its delivery
  address. Defaults to Kabba, Kogi as the city/state.
- **Order** — the central transactional record. References `customer`,
  `vendor`, and `deliveryAddress`. Holds `status` plus the kobo totals. Does
  **not** reference a rider directly — see `Delivery` below.
- **OrderItem** — line items on an `Order`, each pinned to a `MenuItem` at the
  price/quantity at order time, plus an `itemName` snapshot (see "Historical
  order snapshot" below). Kept as its own collection rather than embedded in
  `Order`, so items stay individually queryable and the model matches the
  rest of the API.
- **Delivery** — the single source of truth for order fulfillment/rider
  assignment (see "Delivery model" below).
- **OrderStatusHistory** — append-only log of every order status transition
  (`fromStatus` → `toStatus`, who changed it, when). This is what lets us
  reconstruct an order's timeline and is the enforcement point for valid
  transitions (the service layer writes here, never lets a client set
  `Order.status` directly). Rider assignment changes are tracked separately,
  on `Delivery` itself, not here.
- **Payment** — one-to-one with `Order`. `reference` is unique and is the
  idempotency key for the payment webhook: a webhook retry for the same
  `reference` must not double-apply a status change.
- **Review** — one-to-one with `Order`, authored by the customer.

## Changes from the PostgreSQL schema

| Change | Why |
|---|---|
| IDs: `cuid()` strings → ObjectId `_id` | Native MongoDB primary key |
| `User.email` and `User.passwordHash` → new **`AdminCredential`** model | `email` was optional and unique. MongoDB indexes a missing value as `null`, so a unique index on it would have allowed only **one** user without an email (every customer and vendor has none). In `AdminCredential` the email is required, so uniqueness is enforced for every admin and nobody else is affected |
| `Rider.userId` and `User.rider` removed | Same optional-unique problem: only one rider could have had no linked user. The link was unused (riders never sign in in the MVP) and MongoDB can add fields later without a migration |
| `Payment`: redundant `@@index([reference])` removed | Prisma rejects a second index on a field that is already `@unique` on MongoDB; the unique index serves lookups |
| Added `@@index([deliveryAddressId])` on `Order`, `@@index([changedById])` on `OrderStatusHistory` | Every relation field is now indexed, because Prisma checks relations with queries (see below) |

Enums, money fields, required/optional fields, defaults, every relation and
every `onDelete` rule are otherwise unchanged.

## Uniqueness and optional fields

Unique indexes (each also serves lookups): `User.phone`,
`AdminCredential.email`, `AdminCredential.userId`, `Vendor.ownerId`,
`Rider.phone`, `Delivery.orderId`, `Payment.orderId`, `Payment.reference`,
`Review.orderId`.

Rule: **never put `@unique` on an optional field.** A plain MongoDB unique
index treats every document that lacks the field as having `null`, so only
one such document can exist, and Prisma cannot declare a partial/sparse
index. Model an optional one-to-one link as a separate document whose keys
are all required and unique (as `AdminCredential` does).

## Relations and referential integrity

MongoDB has no foreign keys. **Prisma Client enforces relations and the
`onDelete` rules itself**, which has consequences:

- Rules apply only to writes made through Prisma Client. Editing data in
  Atlas, Compass or `mongosh` bypasses all of them.
- When creating or re-linking a record, use `connect: { id }`. Prisma then
  checks that the referenced document exists. Setting the raw ID field
  (`vendorId: "..."`) skips that check and can store a dangling reference.
- Writes that must succeed or fail together (an order with its items,
  delivery and payment) use nested writes or `prisma.$transaction`. MongoDB
  transactions need a replica set: Atlas clusters are replica sets, and the
  local Docker MongoDB is configured as one.
- Prisma runs extra queries to enforce `Restrict`/`SetNull`/`Cascade` on
  delete, which is why every relation field is indexed.

## Riders (operational records, no authentication)

In the MVP riders never sign in; admin creates and manages them and records
their delivery progress. A `Rider` has its own `fullName` and unique `phone`,
and no link to a `User`. The `RIDER` role stays in the enum for a possible
future rider app. If one is built, link riders to sign-in accounts with a
separate document holding a required, unique `riderId` and `userId` (the
`AdminCredential` pattern), not an optional unique field on `Rider`.

## Delivery model

`Order → Delivery → Rider` replaces the earlier design where `Order` held a
direct nullable `riderId`. `Delivery` is now the **only** place rider
assignment is recorded — `Order` has no `riderId` field, so there is exactly
one source of truth for "who is delivering this order right now."

- `Delivery.orderId` is `@unique` — one `Delivery` per `Order` (1:1).
- `Delivery.riderId` is optional — a `Delivery` exists (`status: PENDING`)
  before a rider has been assigned, and is populated when an admin assigns a
  rider (manual assignment; there is no automatic dispatch in the MVP).
- In the MVP all `Delivery` status changes are made by admin on the rider's
  behalf.
- `DeliveryStatus`: `PENDING → ASSIGNED → ACCEPTED → PICKED_UP → DELIVERED`,
  with `CANCELLED`/`FAILED` reachable from the in-flight states.
  `failureReason` is free text, set when a delivery ends in `FAILED`.
- Timestamps (`assignedAt`, `acceptedAt`, `pickedUpAt`, `deliveredAt`,
  `cancelledAt`) record when each lifecycle milestone happened.

This is a deliberately simple MVP shape: **one active `Delivery` document per
`Order`**, mutated in place as status changes (e.g. reassigning a rider
updates `Delivery.riderId`/`assignedAt` on the same document). It does not yet
support multiple delivery attempts or a reassignment audit trail — a future
`DeliveryAttempt`/`DeliveryAssignmentHistory` model can be introduced later
without disturbing this shape, by keeping `Delivery` as the current-state
pointer and adding a child collection for history.

## Historical order snapshot

`OrderItem.itemName` snapshots the menu item's name at the moment the order
was placed. Combined with `unitPriceKobo`/`totalPriceKobo` (already snapshot
fields, not live lookups), a historical order can be fully reconstructed and
displayed even if the referenced `MenuItem` is later renamed or deactivated.
`OrderItem.menuItemId` is kept for traceability/analytics, but no financial or
display logic may re-read the *current* `MenuItem.priceKobo`/`name` to
represent a past order.

## Order status enum

```
PENDING → ACCEPTED → PREPARING → READY → PICKED_UP → DELIVERED
                                                     ↘ CANCELLED
```

Enforced application-side (not as a DB constraint) so the validation logic
can express which transitions are legal from which state, and by whom
(e.g. only a vendor can move PENDING → ACCEPTED; only a rider/admin can move
READY → PICKED_UP — in the MVP that means admin, recording it on the rider's
behalf, since riders have no client).

## Indexes

Besides the unique indexes listed above:

- `User.role` — filtering users by role.
- `Vendor.isActive` — listing active vendors.
- `MenuItem.vendorId` — fetching a vendor's menu.
- `Rider.isOnline` — finding available riders for manual assignment (set by
  admin in the MVP).
- `Address.userId` — a user's saved addresses.
- `Order.status`, `Order.vendorId`, `Order.customerId` — the hot query paths
  for vendor order queues and customer order history;
  `Order.deliveryAddressId` — relation checks.
- `OrderItem.orderId`, `OrderItem.menuItemId`
- `Delivery.riderId`, `Delivery.status` — deliveries assigned to a given
  rider, and operational dashboards filtering by delivery status.
- `OrderStatusHistory.orderId`, `OrderStatusHistory.changedById`
- `Payment.status`
- `Review.authorId`

## Delete/update behavior

No relation relies on Prisma's implicit defaults. Every relation explicitly
declares `onDelete`/`onUpdate` (enforced by Prisma Client, see above):

- **`onUpdate: Cascade`** everywhere. ObjectId `_id` values are immutable, so
  this never fires; it is declared rather than left implicit.
- **`onDelete: Restrict`** on every relation whose child is a historical or
  operational record that must not silently disappear or cascade-delete when
  its parent goes away — e.g. `Order → customer/vendor/deliveryAddress`,
  `OrderItem → order/menuItem`, `Delivery → order/rider`,
  `Payment → order`, `Review → order/author`, `OrderStatusHistory → order`,
  and the operational-entity links `Vendor → owner`, `Address → user`,
  `MenuItem → vendor`. In practice this means: you cannot hard-delete a
  `User`, `Vendor`, `Rider`, `MenuItem`, or `Order` while any historical
  record still references it — deactivate (`isActive = false`) instead.
- **`onDelete: SetNull`** on the one genuinely optional attribution field,
  `OrderStatusHistory.changedBy` — if the acting `User` is ever removed, the
  history record survives with `changedById = null` rather than blocking the
  deletion or being deleted itself.
- **`onDelete: Cascade`** only on `AdminCredential → user`: a login
  credential is not a historical record and goes with its user.

This makes `Order` and its dependents (`OrderItem`, `Delivery`, `Payment`,
`Review`, `OrderStatusHistory`) effectively undeletable once created, which is
intentional: financial and delivery history must remain intact.

## Planned schema additions (NOT created)

Proposed by the integration-readiness work; each needs approval and is added
to `schema.prisma` and applied with `db push` in its feature phase (new fields
optional, see "Schema workflow"):

| Proposal | For | Doc |
|---|---|---|
| `DeviceToken` model (+ `DevicePlatform`, `ClientApp` enums) | FCM token storage | `docs/integrations/firebase.md` |
| `Vendor.latitude`, `Vendor.longitude` (`Float?`) | Vendor pickup location on maps | `docs/integrations/google-maps.md` |
| `Vendor.logoImagePublicId`, `Vendor.coverImagePublicId`, `MenuItem.imagePublicId` (`String?`) | Cloudinary images | `docs/integrations/cloudinary.md` |

## Connecting

Set `DATABASE_URL` in `services/api/.env` (local) or in the Render service
environment (production). The local Docker MongoDB and MongoDB Atlas are both
covered, step by step, in [mongodb-atlas.md](mongodb-atlas.md).
