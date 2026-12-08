# Cloudinary (image storage and delivery)

**Status: configuration-ready, not implemented.** Environment variables are
defined and loaded by `services/api/src/config/env.ts`, but no Cloudinary SDK
is installed, no upload endpoint exists, and the schema has no image fields
yet.

## MVP image use cases

| Image | Uploaded by | Shown in |
|---|---|---|
| Vendor logo / profile image | Vendor app, admin | Customer app (vendor lists), vendor app, admin |
| Vendor storefront / cover image | Vendor app, admin | Customer app (vendor details) |
| Menu item image | Vendor app, admin | Customer app (menu, cart), vendor app, admin |

Not in MVP: customer profile photos, rider photos, review photos.

## 1. Account setup

1. Create a Cloudinary account. Note the **cloud name**, **API key** and
   **API secret** (Dashboard / API Keys).
2. Separate environments: at minimum use separate root folders
   (`diship/dev`, `diship/prod`) via `CLOUDINARY_UPLOAD_FOLDER`. Better, if
   the plan allows: a separate Cloudinary product environment (separate
   credentials) for production.
3. Create a dedicated API key for the API service, rather than using the
   account's default key, so it can be rotated independently.

## 2. Configuration

| Variable | Where | Secret? |
|---|---|---|
| `CLOUDINARY_CLOUD_NAME` | API env | No (appears in every image URL) |
| `CLOUDINARY_API_KEY` | API env | Low sensitivity, but kept server-side |
| `CLOUDINARY_API_SECRET` | API env only | **Yes** - never in Flutter, admin bundle or Git |
| `CLOUDINARY_UPLOAD_FOLDER` | API env | No |

`CLOUDINARY_URL` is deliberately not used: the Node SDK reads it
automatically if present, which would create a second, implicit source of
configuration. Configure the SDK explicitly from the variables above.
The npm package (`cloudinary`) is added to `services/api` at implementation
time.

## 3. Secure upload architecture (signed direct upload)

Images go straight from the client to Cloudinary (no image bytes pass through
the API on Render), but **only with parameters the API has signed**:

```
1. Client  -> POST /api/v1/uploads/signature  { purpose: "menu-item" | "vendor-logo" | "vendor-cover", targetId }
              API checks auth + ownership (e.g. vendor owns the menu item)
2. API     -> { cloudName, apiKey, timestamp, signature, folder, publicId?, allowed_formats, ... }
              signed with CLOUDINARY_API_SECRET; short validity (timestamp)
3. Client  -> POST https://api.cloudinary.com/v1_1/<cloudName>/image/upload  (file + signed params)
4. Client  -> POST /api/v1/uploads/confirm  { purpose, targetId, publicId, version, signature }
              API verifies Cloudinary's response signature (or fetches the asset via the Admin API),
              checks folder prefix, format, size and dimensions, then saves publicId to MongoDB.
              Anything that fails the checks is deleted from Cloudinary.
```

- Signed params pin the **folder** (e.g.
  `<CLOUDINARY_UPLOAD_FOLDER>/vendors/<vendorId>/menu-items`), so a client
  cannot write elsewhere.
- No unsigned upload presets.
- Uploads are tagged `pending` at step 2; the tag is removed on confirm. A
  scheduled job deletes `pending` assets older than ~24 h (abandoned
  uploads).

## 4. Validation

| Check | Where |
|---|---|
| Formats: `jpg`, `jpeg`, `png`, `webp` | `allowed_formats` in the signed params, re-checked on confirm |
| Max file size (proposed 5 MB) | Client pre-check for UX; **authoritative check on confirm** using the asset's `bytes` |
| Max dimensions | Incoming transformation (e.g. limit to 1600x1600) in signed params, so stored originals stay small |
| Content type spoofing | Cloudinary parses the image; non-images fail upload |

## 5. Storing references in the database

Store the Cloudinary **`publicId`** (and optionally `version` for cache
busting), not a full URL. Delivery URLs are built at read time with
transformations such as `f_auto,q_auto,w_<size>`, so image sizes can change
without a data migration.

Proposed fields (NOT created - add with approval in the vendor/menu phase,
applied with `prisma db push`):

```prisma
model Vendor {
  // ...
  logoImagePublicId  String?
  coverImagePublicId String?
}

model MenuItem {
  // ...
  imagePublicId String?
}
```

## 6. Replacement and deletion

- **Replace:** upload under a new unique public ID (no `overwrite`), update
  the DB row, then delete the old asset (`invalidate: true`) best-effort.
  Log failures for later clean-up; never block the user on it.
- **Delete:** vendors and menu items are deactivated, not hard-deleted (see
  `docs/database.md`), so their images are kept. Past orders do not reference
  images (`OrderItem` snapshots name and price only).
- **Account clean-up:** use folder + tag listings to find orphaned assets;
  never bulk-delete a folder in production without a DB cross-check.

## 7. Environments and deployment

| Environment | `CLOUDINARY_UPLOAD_FOLDER` | Credentials |
|---|---|---|
| Local dev | `diship/dev` | dev key |
| Production (Render) | `diship/prod` | production key (or separate product environment) |

Rotation: create a new API key in Cloudinary, update Render, redeploy, then
revoke the old key.
