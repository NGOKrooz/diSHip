# gooChop Database (Foundation Milestone)

PostgreSQL via Prisma. Schema lives at `services/api/prisma/schema.prisma`.

## Money handling

All monetary values are stored as **integers in kobo** (NGN minor unit) —
never floats — to avoid rounding/precision bugs:

- `MenuItem.priceKobo`
- `Order.subtotalKobo`, `Order.deliveryFeeKobo`, `Order.totalKobo`
- `OrderItem.unitPriceKobo`, `OrderItem.totalPriceKobo`
- `Payment.amountKobo`

Any UI must divide by 100 only at the point of display; all arithmetic and
storage stays in integer kobo.

## Models

- **User** — identity shared by all roles (`role: CUSTOMER | VENDOR | RIDER | ADMIN`).
  A `Vendor` or `Rider` record links back to exactly one `User` via a unique
  foreign key (one business/rider profile per owning user). Carries the
  minimum auth schema for both flows the platform supports: `passwordHash`
  (optional — only set for `ADMIN` users, who authenticate with email +
  password) and `phoneVerifiedAt` (optional — set once a phone number has
  completed OTP verification). OTP codes themselves are never stored in
  Postgres; they live in Redis with a short TTL once auth is implemented.
- **Vendor** — a food business; owns `MenuItem`s and receives `Order`s.
- **MenuItem** — belongs to a `Vendor`; referenced by `OrderItem`.
- **Rider** — delivery agent; owns a subset of `Delivery` records once
  assigned to orders.
- **Address** — belongs to a `User`; an `Order` references one as its delivery
  address. Defaults to Kabba, Kogi as the city/state.
- **Order** — the central transactional record. References `customer`,
  `vendor`, and `deliveryAddress`. Holds `status` plus the kobo totals. Does
  **not** reference a rider directly — see `Delivery` below.
- **OrderItem** — line items on an `Order`, each pinned to a `MenuItem` at the
  price/quantity at order time, plus an `itemName` snapshot (see "Historical
  order snapshot" below).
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

## Delivery model

`Order → Delivery → Rider` replaces the earlier design where `Order` held a
direct nullable `riderId`. `Delivery` is now the **only** place rider
assignment is recorded — `Order` has no `riderId` field, so there is exactly
one source of truth for "who is delivering this order right now."

- `Delivery.orderId` is `@unique` — one `Delivery` per `Order` (1:1).
- `Delivery.riderId` is optional — a `Delivery` exists (`status: PENDING`)
  before a rider has been assigned, and is populated once dispatch assigns a
  rider.
- `DeliveryStatus`: `PENDING → ASSIGNED → ACCEPTED → PICKED_UP → DELIVERED`,
  with `CANCELLED`/`FAILED` reachable from the in-flight states.
  `failureReason` is free text, set when a delivery ends in `FAILED`.
- Timestamps (`assignedAt`, `acceptedAt`, `pickedUpAt`, `deliveredAt`,
  `cancelledAt`) record when each lifecycle milestone happened.

This is a deliberately simple MVP shape: **one active `Delivery` row per
`Order`**, mutated in place as status changes (e.g. reassigning a rider
updates `Delivery.riderId`/`assignedAt` on the same row). It does not yet
support multiple delivery attempts or a reassignment audit trail — a future
`DeliveryAttempt`/`DeliveryAssignmentHistory` model can be introduced later
without disturbing this shape, by keeping `Delivery` as the current-state
pointer and adding a child table for history.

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
READY → PICKED_UP).

## Indexes

- `User.role` — filtering users by role.
- `Vendor.isActive` — listing active vendors.
- `MenuItem.vendorId` — fetching a vendor's menu.
- `Rider.isOnline` — finding available riders for manual assignment.
- `Address.userId` — a user's saved addresses.
- `Order.status`, `Order.vendorId`, `Order.customerId` — the hot query paths
  for vendor order queues and customer order history.
- `OrderItem.orderId`, `OrderItem.menuItemId`
- `Delivery.riderId`, `Delivery.status` — deliveries assigned to a given
  rider, and operational dashboards filtering by delivery status. (The unique
  index implied by `Delivery.orderId @unique` already covers order → delivery
  lookups.)
- `OrderStatusHistory.orderId`
- `Payment.status`, `Payment.reference` (also unique)
- `Review.authorId`

## Delete/update behavior

No relation relies on Prisma's implicit defaults or on cascading deletes.
Every foreign key explicitly declares `onDelete`/`onUpdate`:

- **`onUpdate: Cascade`** everywhere (primary keys are immutable `cuid()`
  strings, so this never actually fires in practice, but it is declared
  rather than left implicit).
- **`onDelete: Restrict`** on every relation whose child is a historical or
  operational record that must not silently disappear or cascade-delete when
  its parent goes away — e.g. `Order → customer/vendor/deliveryAddress`,
  `OrderItem → order/menuItem`, `Delivery → order/rider`,
  `Payment → order`, `Review → order/author`, `OrderStatusHistory → order`,
  and the operational-entity links `Vendor → owner`, `Rider → user`,
  `Address → user`, `MenuItem → vendor`. In practice this means: you cannot
  hard-delete a `User`, `Vendor`, `Rider`, `MenuItem`, or `Order` while any
  historical record still references it — deactivate (`isActive = false`)
  instead.
- **`onDelete: SetNull`** on the one genuinely optional attribution field,
  `OrderStatusHistory.changedBy` — if the acting `User` is ever removed, the
  history row survives with `changedById = null` rather than blocking the
  deletion or being deleted itself.

This makes `Order` and its dependents (`OrderItem`, `Delivery`, `Payment`,
`Review`, `OrderStatusHistory`) effectively undeletable once created, which is
intentional: financial and delivery history must remain intact.

## Running migrations

```bash
cd services/api
cp .env.example .env        # then set DATABASE_URL etc.
npx prisma generate
npx prisma migrate dev --name init
```

This requires Postgres to be reachable at `DATABASE_URL` (see
`infra/docker-compose.yml`).
