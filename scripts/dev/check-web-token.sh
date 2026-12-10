#!/usr/bin/env bash
# Verifies that DEV_ACCESS_TOKEN does not reach the Flutter web apps:
#   1. the running Flutter web dev servers (`flutter run ... --web-port`) and
#      their child processes (compilers) do not have it in their environment
#      or command line;
#   2. no file in the apps' lib/, web/, build/ or .dart_tool/ contains it;
#   3. nothing the dev servers on ports 8080/8081 deliver to the browser
#      (HTML and the JavaScript files it references) contains it.
# Run in the Codespace, ideally while `npm run dev:customer` / `dev:vendor`
# are running and after the apps have loaded once in a browser.
# Prints only process ids, file names and URLs, never the token.
#
# Usage: npm run check:web-token     (exit 1 if the token is found)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [ -z "${DEV_ACCESS_TOKEN:-}" ]; then
  echo "DEV_ACCESS_TOKEN is not set in this shell: nothing to look for." >&2
  exit 2
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
chmod 700 "$WORK"
# The token goes to grep through a private file, not the command line.
printf '%s\n' "$DEV_ACCESS_TOKEN" > "$WORK/pattern"
contains() { grep -qaF -f "$WORK/pattern" "$1" 2>/dev/null; }
listening() { (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }

FOUND=0
found() { echo "  FOUND in $1"; FOUND=1; }

echo "1. Flutter web dev server processes"
if command -v pgrep >/dev/null 2>&1 && [ -d /proc/self ]; then
  CHECKED=0
  check_tree() {
    local pid="$1" part child
    CHECKED=$((CHECKED + 1))
    for part in environ cmdline; do
      if [ -r "/proc/$pid/$part" ] && contains "/proc/$pid/$part"; then
        found "process $pid ($(cat "/proc/$pid/comm" 2>/dev/null || echo '?')) $part"
      fi
    done
    for child in $(pgrep -P "$pid" || true); do check_tree "$child"; done
  }
  for pid in $(pgrep -f -- '--web-port' || true); do check_tree "$pid"; done
  if [ "$CHECKED" -eq 0 ]; then echo "  none running (start npm run dev:customer / dev:vendor to check them)"
  else echo "  checked $CHECKED processes"; fi
else
  echo "  skipped (needs Linux /proc and pgrep, as in a Codespace)"
fi

echo "2. App files (lib/, web/, build/, .dart_tool/)"
FILES=0
for app in customer vendor; do
  for dir in lib web build .dart_tool; do
    path="$ROOT/apps/$app-app/$dir"
    [ -d "$path" ] || continue
    while IFS= read -r -d '' file; do
      FILES=$((FILES + 1))
      if contains "$file"; then found "${file#"$ROOT"/}"; fi
    done < <(find "$path" -type f -print0)
  done
done
echo "  checked $FILES files"

echo "3. What the dev servers deliver to the browser (ports 8080, 8081)"
for port in 8080 8081; do
  if ! listening "$port"; then
    echo "  port $port: not running"
    continue
  fi
  base="http://127.0.0.1:$port"
  queue=("/" "/flutter_bootstrap.js" "/flutter.js" "/main.dart.js" "/main_module.bootstrap.js" "/flutter_service_worker.js")
  seen=" "
  count=0
  while [ "${#queue[@]}" -gt 0 ] && [ "$count" -lt 500 ]; do
    path="${queue[0]}"
    queue=("${queue[@]:1}")
    case "$seen" in *" $path "*) continue ;; esac
    seen="$seen$path "
    body="$WORK/body"
    curl -fsS --max-time 30 -o "$body" "$base$path" 2>/dev/null || continue
    count=$((count + 1))
    if contains "$body"; then found "$base$path"; fi
    # Follow same-origin .js references (quoted relative or root paths).
    while IFS= read -r ref; do
      ref="${ref#./}"
      case "$ref" in http://*|https://*|//*) continue ;; /*) ;; *) ref="/$ref" ;; esac
      queue+=("$ref")
    done < <(grep -aoE "[\"'\`][A-Za-z0-9_./-]+\.js[\"'\`]" "$body" | tr -d "\"'\`" | sort -u || true)
  done
  echo "  port $port: checked $count delivered files"
  if [ "$count" -eq 0 ]; then
    echo "  port $port: is listening but nothing could be fetched" >&2
    INCONCLUSIVE=1
  fi
done

if [ "$FOUND" -ne 0 ]; then
  echo "FAIL: the development access token was found (locations above). Rotate it." >&2
  exit 1
fi
if [ "${INCONCLUSIVE:-0}" -ne 0 ]; then
  echo "INCONCLUSIVE: not found, but a running dev server could not be checked." >&2
  exit 3
fi
echo "OK: the development access token was not found."
