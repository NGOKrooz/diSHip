#!/usr/bin/env bash
# Independent backup of the database named in DATABASE_URL, with MongoDB's own
# mongodump. Writes backups/<database>-<UTC timestamp>.archive.gz (gitignored).
# Restore and export instructions: docs/cloud-development.md#database-backups
#
# MongoDB Database Tools are downloaded once (pinned version, checksum verified
# from MongoDB's release feed) to /workspaces/.tools, outside the repository.
#
# Usage: npm run db:backup
set -euo pipefail

TOOLS_VERSION="100.20.1"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TOOLS="${DISHIP_TOOLS_DIR:-/workspaces/.tools}"
BIN="$TOOLS/mongodb-database-tools-$TOOLS_VERSION/bin"

if [ -z "${DATABASE_URL:-}" ]; then
  echo "DATABASE_URL is not set (add it as a Codespaces secret)." >&2
  exit 1
fi

if [ ! -x "$BIN/mongodump" ]; then
  . /etc/os-release
  DISTRO="${ID}$(echo "${VERSION_ID}" | tr -d '.')"   # e.g. ubuntu2204
  ARCH="$(uname -m)"
  echo "Downloading MongoDB Database Tools $TOOLS_VERSION for $DISTRO/$ARCH..."
  read -r URL SHA < <(curl -fsS https://downloads.mongodb.org/tools/db/release.json | node -e '
    let s = ""; process.stdin.on("data", d => s += d).on("end", () => {
      const [version, distro, arch] = process.argv.slice(1);
      const v = JSON.parse(s).versions.find(x => x.version === version);
      const d = v && v.downloads.find(x => x.name === distro && (x.arch === arch || (arch === "aarch64" && x.arch === "arm64")));
      if (!d) { console.error(`No download for ${version} ${distro} ${arch}`); process.exit(1); }
      console.log(d.archive.url, d.archive.sha256);
    });' "$TOOLS_VERSION" "$DISTRO" "$ARCH")
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  curl -fsSL -o "$TMP/tools.tgz" "$URL"
  echo "$SHA  $TMP/tools.tgz" | sha256sum -c --quiet
  mkdir -p "$TOOLS/mongodb-database-tools-$TOOLS_VERSION"
  tar -xzf "$TMP/tools.tgz" -C "$TOOLS/mongodb-database-tools-$TOOLS_VERSION" --strip-components=1
fi

mkdir -p "$ROOT/backups"
DB_NAME="$(node -e 'const u = new URL(process.argv[1]); console.log(u.pathname.replace(/^\//, "") || "database")' "$DATABASE_URL")"
OUT="$ROOT/backups/$DB_NAME-$(date -u +%Y%m%dT%H%M%SZ).archive.gz"

# Pass the connection string in a private config file, not on the command
# line, so the password never shows up in the process list.
CONFIG="$(mktemp)"
chmod 600 "$CONFIG"
trap 'rm -f "$CONFIG"; rm -rf "${TMP:-}"' EXIT
printf "uri: '%s'\n" "$(printf '%s' "$DATABASE_URL" | sed "s/'/''/g")" > "$CONFIG"

"$BIN/mongodump" --config="$CONFIG" --gzip --archive="$OUT" --quiet
echo "Backup written: $OUT ($(du -h "$OUT" | cut -f1))"
echo "It contains personal data: download it to secure storage, then delete it here."
