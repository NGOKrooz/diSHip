#!/usr/bin/env bash
# Generates the missing android/, ios/ and web/ platform folders of a diSHip
# Flutter app, with the diSHip app identity:
#
#   customer -> com.diship.customer (Android applicationId and iOS bundle ID), name "diSHip"
#   vendor   -> com.diship.vendor,                                           name "diSHip Vendor"
#
# Idempotent: a platform folder that already exists is never touched. The
# scaffold is generated in a temporary directory and only the missing folders
# are copied in, so lib/, pubspec.yaml and tests are never overwritten.
# Runs in Codespaces, GitHub Actions (Linux) and Codemagic (macOS, bash 3.2).
#
# Usage: bash scripts/flutter/create-platforms.sh customer|vendor
set -euo pipefail

ORG="com.diship"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

case "${1:-}" in
  customer) PROJECT="customer"; LABEL="diSHip";        DESCRIPTION="diSHip - order meals from local vendors in Kabba." ;;
  vendor)   PROJECT="vendor";   LABEL="diSHip Vendor"; DESCRIPTION="diSHip Vendor - manage your menu and incoming orders." ;;
  *) echo "Usage: $0 customer|vendor" >&2; exit 2 ;;
esac
APP_DIR="$ROOT/apps/$PROJECT-app"
BUNDLE_ID="$ORG.$PROJECT"

command -v flutter >/dev/null 2>&1 || { echo "flutter is not on PATH" >&2; exit 1; }

MISSING=""
for platform in android ios web; do
  [ -d "$APP_DIR/$platform" ] || MISSING="$MISSING $platform"
done
if [ -z "$MISSING" ]; then
  echo "[$PROJECT] android/, ios/ and web/ already exist - nothing to do."
  exit 0
fi
PLATFORMS="$(echo $MISSING | tr ' ' ',')"
echo "[$PROJECT] generating:$MISSING ($BUNDLE_ID)"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
flutter create --org "$ORG" --project-name "$PROJECT" --platforms "$PLATFORMS" \
  --description "$DESCRIPTION" --no-pub "$TMP/$PROJECT" >/dev/null

for platform in $MISSING; do
  cp -R "$TMP/$PROJECT/$platform" "$APP_DIR/$platform"
done
# Flutter's per-app ignore rules (build/, .dart_tool/, ...) and project
# metadata, only if the app does not have them yet.
for file in .gitignore .metadata; do
  [ -f "$APP_DIR/$file" ] || cp "$TMP/$PROJECT/$file" "$APP_DIR/$file"
done

# Replace exactly one occurrence of a pattern (perl regex) in a file, or fail.
# The replacement may use capture groups (${1}) and \n; it must not contain
# braces.
replace_once() { # file pattern replacement
  PATTERN="$2" REPLACEMENT="$3" perl -0777 -pi -e '
    my $n = 0; $n++ while /$ENV{PATTERN}/g;
    die "expected 1 match of $ENV{PATTERN}, found $n\n" if $n != 1;
    s/$ENV{PATTERN}/"qq{" . $ENV{REPLACEMENT} . "}"/ee;
  ' "$1"
}

case " $MISSING " in *" android "*)
  MANIFEST="$APP_DIR/android/app/src/main/AndroidManifest.xml"
  replace_once "$MANIFEST" "android:label=\"$PROJECT\"" "android:label=\"$LABEL\""
  # Release builds need INTERNET to reach the API (Flutter only adds it to the
  # debug and profile manifests).
  if ! grep -q 'android.permission.INTERNET' "$MANIFEST"; then
    replace_once "$MANIFEST" '(<manifest[^>]*>)' '$1\n    <uses-permission android:name="android.permission.INTERNET"/>'
  fi
  grep -Eq "applicationId *=? *\"$BUNDLE_ID\"" "$APP_DIR"/android/app/build.gradle* \
    || { echo "[$PROJECT] Android applicationId is not $BUNDLE_ID" >&2; exit 1; }
;; esac

case " $MISSING " in *" ios "*)
  PLIST="$APP_DIR/ios/Runner/Info.plist"
  replace_once "$PLIST" '(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)' "\${1}$LABEL\${2}"
  replace_once "$PLIST" '(<key>CFBundleName</key>\s*<string>)[^<]*(</string>)' "\${1}$LABEL\${2}"
  grep -q "PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_ID;" "$APP_DIR/ios/Runner.xcodeproj/project.pbxproj" \
    || { echo "[$PROJECT] iOS bundle identifier is not $BUNDLE_ID" >&2; exit 1; }
;; esac

case " $MISSING " in *" web "*)
  replace_once "$APP_DIR/web/index.html" '<title>[^<]*</title>' "<title>$LABEL</title>"
  replace_once "$APP_DIR/web/index.html" '(name="apple-mobile-web-app-title" content=")[^"]*(")' "\${1}$LABEL\${2}"
  replace_once "$APP_DIR/web/manifest.json" '("name": ")[^"]*(")' "\${1}$LABEL\${2}"
  replace_once "$APP_DIR/web/manifest.json" '("short_name": ")[^"]*(")' "\${1}$LABEL\${2}"
;; esac

echo "[$PROJECT] done. Review with 'git status' and commit the new folders."
