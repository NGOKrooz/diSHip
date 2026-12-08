# Configuration and deployment

## Templates

| Template | Copy to | Consumed by |
|---|---|---|
| `services/api/.env.example` | `services/api/.env` | API (`src/config/env.ts`), Prisma CLI |
| `apps/admin-dashboard/.env.example` | `apps/admin-dashboard/.env.local` | Vite (admin build) |
| `.env.example` (root) | - | Index only; points to the files above |
| Flutter apps | - | Build-time config, see `docs/flutter-platforms.md` |

## Backend variables (`services/api`)

Status: **Used** = read and acted on by current code; **Loaded** = read into
`env.ts` but nothing uses it yet; **Prisma** = read by the Prisma CLI/client.

| Variable | Status | Secret | Notes |
|---|---|---|---|
| `NODE_ENV` | Used | No | `production` makes `JWT_SECRET` mandatory |
| `PORT` | Used | No | Render injects this automatically |
| `API_BASE_PATH` | Used | No | `/api/v1` |
| `API_PUBLIC_URL` | Loaded | No | Public API URL, for future webhook/callback URLs |
| `DATABASE_URL` | Prisma | **Yes** (contains password) | MongoDB connection string, including the database name; required when `NODE_ENV=production`. See `docs/mongodb-atlas.md` |
| `REDIS_URL` | Loaded | Yes in production | No Redis client in the code yet |
| `JWT_SECRET` | Loaded | **Yes** | Required when `NODE_ENV=production` |
| `JWT_EXPIRES_IN` | Loaded | No | |
| `TERMII_API_KEY` | Loaded | **Yes** | OTP not implemented |
| `TERMII_SENDER_ID` | Loaded | No | Sender ID approved by Termii |
| `PAYSTACK_SECRET_KEY` | Loaded | **Yes** | Payments not implemented; also used to verify webhook signatures |
| `FIREBASE_PROJECT_ID` | Loaded | No | `docs/integrations/firebase.md` |
| `FIREBASE_CLIENT_EMAIL` | Loaded | Low | |
| `FIREBASE_PRIVATE_KEY` | Loaded | **Yes** | One line, `\n`-escaped |
| `GOOGLE_MAPS_SERVER_KEY` | Loaded | **Yes** | Server-only key; `docs/integrations/google-maps.md` |
| `CLOUDINARY_CLOUD_NAME` | Loaded | No | `docs/integrations/cloudinary.md` |
| `CLOUDINARY_API_KEY` | Loaded | Low | |
| `CLOUDINARY_API_SECRET` | Loaded | **Yes** | |
| `CLOUDINARY_UPLOAD_FOLDER` | Loaded | No | `diship/dev`, `diship/prod` |

## Admin variables (`apps/admin-dashboard`)

Everything here is compiled into the **public** JS bundle.

| Variable | Status | Notes |
|---|---|---|
| `VITE_API_BASE_URL` | Not read yet | e.g. `https://<api>.onrender.com/api/v1` |
| `VITE_GOOGLE_MAPS_BROWSER_KEY` | Not read yet | Referrer-restricted browser key |

## Secret-handling rules

1. Real values live only in local `.env` / `.env.local` files (gitignored)
   and in the Render / Vercel dashboards.
2. Anything a client app ships (Flutter build, admin bundle, `web/` folder)
   is public. Only restricted, client-safe keys may go there.
3. Never commit: `.env*` (except `*.example`), service-account JSON, `.p8`
   / `.pem` keys, Firebase client config files, `Secrets.xcconfig`. These are
   all in `.gitignore`.
4. A leaked secret is rotated at the provider immediately. Rewriting Git
   history is not a substitute.

## Deployment

### API - Render (direction confirmed; not yet set up)

| Setting | Value |
|---|---|
| Root directory | repository root (npm workspaces) |
| Build command | `npm ci && npm run prisma:generate --workspace=services/api && npm run build:api` |
| Pre-deploy / release step | `cd services/api && npx prisma db push --skip-generate` (syncs collections and indexes with the schema; never `--accept-data-loss` in production) |
| Start command | `npm run start --workspace=services/api` |
| Health check path | `/api/v1/health` |
| Environment | All backend variables above, with `NODE_ENV=production` |

### Admin - Vercel (direction confirmed; not yet set up)

| Setting | Value |
|---|---|
| Root directory | `apps/admin-dashboard` |
| Framework preset | Vite (`npm run build`, output `dist`) |
| Environment | `VITE_API_BASE_URL`, `VITE_GOOGLE_MAPS_BROWSER_KEY` |
| SPA routing | Needs a rewrite of all paths to `/index.html` (a `vercel.json`), because the dashboard uses `BrowserRouter`. Not added yet |

### Open deployment decisions

- Where Redis runs in production (e.g. Render Key Value). The database is
  MongoDB Atlas (`docs/mongodb-atlas.md`); its tier and region are still to be
  chosen.
- Where the customer and vendor **Flutter Web** builds are hosted, and on
  which domains. This is needed for Maps referrer restrictions, Firebase web
  apps, and CORS.
- CORS: `app.ts` currently allows **all origins** (`cors()`). Before
  production it must be restricted to the admin and Flutter Web origins.
