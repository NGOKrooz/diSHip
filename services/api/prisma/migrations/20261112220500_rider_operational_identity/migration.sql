-- Rider operational identity (MVP: riders are admin-managed, no rider login).
--
-- A Rider no longer requires a linked User account. It carries its own
-- fullName/phone; userId becomes an optional link kept for a possible future
-- rider-facing app. Delivery.riderId and the Delivery -> Rider relation are
-- untouched.
--
-- Non-destructive: no column, row or constraint is dropped. Existing riders
-- (which all have a User, since userId was NOT NULL) are backfilled from that
-- User before the new columns become NOT NULL. The end state is identical to
-- `prisma migrate diff` between the previous and current schema.

-- AlterTable: add columns as nullable so existing rows can be backfilled
ALTER TABLE "Rider" ADD COLUMN     "fullName" TEXT,
ADD COLUMN     "phone" TEXT;

-- Backfill from the linked User (User.phone is NOT NULL and unique, and
-- Rider.userId is unique, so the backfilled phones are unique too)
UPDATE "Rider" AS r
SET "fullName" = COALESCE(u."fullName", u."phone"),
    "phone"    = u."phone"
FROM "User" AS u
WHERE r."userId" = u."id";

-- AlterTable: enforce the new columns and make the User link optional
ALTER TABLE "Rider" ALTER COLUMN "fullName" SET NOT NULL,
ALTER COLUMN "phone" SET NOT NULL,
ALTER COLUMN "userId" DROP NOT NULL;

-- CreateIndex
CREATE UNIQUE INDEX "Rider_phone_key" ON "Rider"("phone");
