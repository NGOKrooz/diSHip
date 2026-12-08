#!/usr/bin/env bash
# Switches the API's Codespaces port (4000) between private and public.
#
#   public   only for testing INSTALLED apps (APK / TestFlight) against this
#            Codespace. Refuses unless the running API enforces
#            DEV_ACCESS_TOKEN, because a public port is reachable by anyone
#            who learns the URL.
#   private  the default; browsers reach the API through the dev-server
#            proxies, so nothing needs a public port.
#   status   shows the current port visibility.
#
# Usage: bash scripts/dev/api-port.sh public|private|status
set -euo pipefail

MODE="${1:-}"
case "$MODE" in public|private|status) ;; *) echo "Usage: $0 public|private|status" >&2; exit 2 ;; esac
if [ -z "${CODESPACE_NAME:-}" ]; then
  echo "This only applies inside a GitHub Codespace." >&2
  exit 1
fi
API_URL="https://${CODESPACE_NAME}-4000.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-app.github.dev}/api/v1"

manual() {
  echo "Could not change it automatically. In VS Code: Ports panel > right-click port 4000 > Port Visibility > $1." >&2
}

if [ "$MODE" = "status" ]; then
  gh codespace ports -c "$CODESPACE_NAME" 2>/dev/null || echo "Check the Ports panel (Visibility column)."
  exit 0
fi

if [ "$MODE" = "public" ]; then
  TOKEN="${DEV_ACCESS_TOKEN:-}"
  if [ "${#TOKEN}" -lt 32 ]; then
    echo "Refusing: set the DEV_ACCESS_TOKEN Codespaces secret (32+ characters) first." >&2
    exit 1
  fi
  STATUS="$(curl -s -o /dev/null -w '%{http_code}' http://localhost:4000/api/v1/health/ready || true)"
  case "$STATUS" in
    401) ;;  # token enforced: safe to expose
    000) echo "Refusing: the API is not running. Start it with 'npm run dev:api'." >&2; exit 1 ;;
    *)   echo "Refusing: the running API does not enforce DEV_ACCESS_TOKEN (got HTTP $STATUS without a token). Restart it after adding the secret." >&2; exit 1 ;;
  esac
fi

if gh codespace ports visibility "4000:$MODE" -c "$CODESPACE_NAME" >/dev/null 2>&1; then
  echo "API port 4000 is now $MODE."
else
  manual "$MODE"
fi

if [ "$MODE" = "public" ]; then
  cat <<EOF

API base URL for installed apps:
  $API_URL
Every request except GET /api/v1/health must send the X-Dev-Access-Token header.
Make it private again when you finish testing:  npm run api:private
EOF
fi
