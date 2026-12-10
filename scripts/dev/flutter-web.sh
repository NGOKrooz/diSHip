#!/usr/bin/env bash
# Runs a Flutter app in the web development server (hot reload with `r`,
# hot restart with `R`, quit with `q`). Port and the /api proxy come from the
# app's web_dev_config.yaml; open the forwarded port from the Ports panel.
#
# API calls go browser -> Flutter dev server (/api/) -> development API proxy
# (127.0.0.1:4001, scripts/dev/api-proxy.mjs, adds DEV_ACCESS_TOKEN) -> API.
# The token stays in the proxy: it is removed from this script's environment
# before Flutter runs, so the Flutter tool, its compilers and the web app
# never receive it.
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
PROXY_PORT=4001   # must match the proxy target in apps/*/web_dev_config.yaml
PROXY_LOG="${TMPDIR:-/tmp}/diship-api-proxy.log"

listening() { (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }

# Start the shared proxy unless it already runs (the other app may have
# started it). It keeps running in the background until the Codespace stops;
# restart it after changing DEV_ACCESS_TOKEN: pkill -f api-proxy.mjs
if ! listening "$PROXY_PORT"; then
  echo "Starting the development API proxy on 127.0.0.1:$PROXY_PORT (log: $PROXY_LOG)"
  DEV_API_PROXY_PORT="$PROXY_PORT" nohup node "$ROOT/scripts/dev/api-proxy.mjs" >>"$PROXY_LOG" 2>&1 &
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    listening "$PROXY_PORT" && break
    sleep 0.5
  done
  listening "$PROXY_PORT" || { echo "The API proxy did not start; see $PROXY_LOG" >&2; exit 1; }
fi

# Nothing below (create-platforms, pub get, flutter run, the compilers) gets
# the token.
unset DEV_ACCESS_TOKEN

if [ ! -d "$APP_DIR/web" ]; then
  bash "$ROOT/scripts/flutter/create-platforms.sh" "$APP"
fi

cd "$APP_DIR"
flutter pub get >/dev/null

echo "Starting $APP web app on port $PORT (open it from the Ports panel)"
exec flutter run -d web-server --web-hostname 127.0.0.1 --web-port "$PORT" \
  "--dart-define=API_BASE_URL=${API_BASE_URL:-/api/v1}"
