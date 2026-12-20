#!/bin/sh
# Generates update.json for the root managers' built-in updater (module.prop: updateJson=...).
# Usage: tools/make_update_json.sh [--check] <built-module.zip> [output]   (default output: update.json)
#   --check  also verifies that the GitHub release asset URL answers HTTP 200 (needs network).
# Publish order matters: upload the ZIP to the GitHub release FIRST, then commit update.json.
set -eu
CHECK=0
[ "${1:-}" = "--check" ] && { CHECK=1; shift; }
ZIP=${1:?usage: tools/make_update_json.sh [--check] <module.zip> [output]}
REPO=$(cd "$(dirname "$0")/.." && pwd)
OUT=${2:-$REPO/update.json}
GH=${GH_REPO:-toastinitiatives/smartmanager-cn}

[ -f "$ZIP" ] || { echo "FAIL: $ZIP not found" >&2; exit 1; }
VERSION=$(sed -n 's/^version=//p' "$REPO/module/module.prop")
CODE=$(sed -n 's/^versionCode=//p' "$REPO/module/module.prop")
ZVER=$(unzip -p "$ZIP" module.prop | sed -n 's/^version=//p')
ZCODE=$(unzip -p "$ZIP" module.prop | sed -n 's/^versionCode=//p')
[ "$VERSION" = "$ZVER" ] && [ "$CODE" = "$ZCODE" ] || {
  echo "FAIL: repo module.prop is $VERSION ($CODE) but the ZIP contains $ZVER ($ZCODE)" >&2; exit 1; }
case "$CODE" in ''|*[!0-9]*) echo "FAIL: versionCode '$CODE' is not an integer" >&2; exit 1 ;; esac

ASSET=$(basename "$ZIP")
URL="https://github.com/$GH/releases/download/v$VERSION/$ASSET"
cat > "$OUT" <<JSON
{
  "version": "$VERSION",
  "versionCode": $CODE,
  "zipUrl": "$URL",
  "changelog": "https://raw.githubusercontent.com/$GH/main/CHANGELOG.md"
}
JSON
echo "wrote $OUT"; cat "$OUT"

if [ "$CHECK" = 1 ]; then
  STATUS=$(curl -sIL -o /dev/null -w '%{http_code}' "$URL" 2>/dev/null || echo 000)
  if [ "$STATUS" = 200 ]; then echo "check: release asset reachable (HTTP 200)"
  else echo "check FAILED: $URL answered HTTP $STATUS. Upload the release asset (tag v$VERSION) before publishing update.json." >&2; exit 1; fi
fi
