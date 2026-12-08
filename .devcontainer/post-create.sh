#!/usr/bin/env bash
# Runs once when a Codespace is created (or rebuilt). Everything it installs
# stays inside the Codespace: node_modules, the Prisma client, the Flutter SDK
# (/workspaces/.tools) and Dart packages (/workspaces/.tools/pub-cache).
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> Node $(node --version), npm $(npm --version)"
echo "==> Installing npm dependencies (npm ci)"
npm ci --no-audit --no-fund

echo "==> Generating Prisma Client"
npm run prisma:generate --workspace=services/api

echo "==> Installing Flutter (web only)"
bash scripts/flutter/install-flutter.sh
export PATH="/workspaces/.tools/flutter/bin:$PATH"
export PUB_CACHE="/workspaces/.tools/pub-cache"

for app in customer vendor; do
  echo "==> flutter pub get ($app)"
  (cd "apps/$app-app" && flutter pub get)
done

cat <<'EOF'

diSHip Codespace is ready. Next steps: docs/cloud-development.md
  npm run dev:api        API             (port 4000)
  npm run dev:admin      admin dashboard (port 5173)
  npm run dev:customer   customer web    (port 8080)
  npm run dev:vendor     vendor web      (port 8081)
EOF
