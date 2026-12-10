#!/usr/bin/env bash
# Runs a Flutter app in the web development server (hot reload with `r`,
# hot restart with `R`, quit with `q`). Port and the /api proxy come from the
# app's web_dev_config.yaml; open the forwarded port from the Ports panel.
#
# Usage: bash scripts/dev/flutter-web.sh customer|vendor
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
case "${1:-}" in
  customer) PORT=8080 ;;
  vendor)   PORT=8081 ;;
  *) echo "Usage: $0 customer|vendor" >&2; exit 2 ;;
esac
APP="$1"
APP_DIR="$ROOT/apps/$APP-app"

if [ ! -d "$APP_DIR/web" ]; then
  bash "$ROOT/scripts/flutter/create-platforms.sh" "$APP"
fi

cd "$APP_DIR"
flutter pub get >/dev/null

# Same-origin API path by default (proxied to the API). DEV_ACCESS_TOKEN, when
# set as a Codespaces secret, is compiled into this DEBUG web build so the app
# can call the guarded API (the Flutter proxy cannot add headers). The build is
# only served on a private port (owner-only); keep ports 8080/8081 private.
# Release builds ignore the value (lib/core/api_config.dart).
DEFINES="--dart-define=API_BASE_URL=${API_BASE_URL:-/api/v1}"
if [ -n "${DEV_ACCESS_TOKEN:-}" ]; then
  DEFINES="$DEFINES --dart-define=DEV_ACCESS_TOKEN=$DEV_ACCESS_TOKEN"
fi

echo "Starting $APP web app on port $PORT (open it from the Ports panel)"
# shellcheck disable=SC2086
exec flutter run -d web-server --web-hostname 127.0.0.1 --web-port "$PORT" $DEFINES
