#!/bin/sh
# Builds the flashable module ZIP from this repository plus the firmware payload archive.
# Usage: tools/build.sh /path/to/system.zip /path/to/patched/Firewall.apk [output_dir]
# Needs: unzip, zip, sha256sum, find, sort (all POSIX/GNU coreutils).
set -eu

PAYLOAD_ZIP=${1:?usage: tools/build.sh /path/to/system.zip /path/to/Firewall.apk [output_dir]}
FIREWALL_APK=${2:?usage: tools/build.sh /path/to/system.zip /path/to/Firewall.apk [output_dir]}
OUTDIR=${3:-dist}
REPO=$(cd "$(dirname "$0")/.." && pwd)
VERSION=$(sed -n 's/^version=//p' "$REPO/module/module.prop")
OUT="$OUTDIR/SmartManager_CN_OneUI9_v${VERSION}.zip"
EPOCH_DATE='2026-01-01 00:00:00 UTC'          # fixed timestamp => reproducible archive

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

echo "[1/5] extracting payload"
[ -f "$FIREWALL_APK" ] || { echo "FAIL: $FIREWALL_APK not found" >&2; exit 1; }
unzip -q "$PAYLOAD_ZIP" -d "$WORK/payload"

echo "[2/5] verifying payload SHA-256 against payload.sha256"
( cd "$WORK/payload" && sha256sum -c "$REPO/payload.sha256" )

echo "[2b/5] verifying patched Firewall.apk against firewall.sha256"
cp "$FIREWALL_APK" "$WORK/Firewall.apk"
( cd "$WORK" && sed 's|  .*|  Firewall.apk|' "$REPO/firewall.sha256" | sha256sum -c )

echo "[3/5] staging module"
STAGE="$WORK/stage"
mkdir -p "$STAGE"
cp -R "$REPO/module/." "$STAGE/"
while read -r _ path; do
  mkdir -p "$STAGE/$(dirname "$path")"
  cp "$WORK/payload/$path" "$STAGE/$path"
done < "$REPO/payload.sha256"
mkdir -p "$STAGE/system/priv-app/Firewall"
cp "$WORK/Firewall.apk" "$STAGE/system/priv-app/Firewall/Firewall.apk"

echo "[4/5] policy checks"
[ -z "$(find "$STAGE" -name '.replace' -o -name '.remove')" ] || { echo "FAIL: replace/remove markers present" >&2; exit 1; }
[ ! -e "$STAGE/backup" ] || { echo "FAIL: backup directory present" >&2; exit 1; }
[ -f "$STAGE/system/priv-app/Firewall/Firewall.apk" ] || { echo "FAIL: Firewall.apk not staged" >&2; exit 1; }
[ -z "$(find "$STAGE/system/priv-app/Firewall" -mindepth 1 -not -name Firewall.apk)" ] || { echo "FAIL: Firewall dir must contain only Firewall.apk (no oat/)" >&2; exit 1; }
[ -z "$(find "$STAGE" -type d -empty)" ] || { echo "FAIL: empty directories staged" >&2; exit 1; }

echo "[5/5] zipping (deterministic)"
find "$STAGE" -exec touch -h -d "$EPOCH_DATE" {} +
chmod 0755 "$STAGE"/*.sh "$STAGE/META-INF/com/google/android/update-binary"
mkdir -p "$OUTDIR"
rm -f "$OUT"
( cd "$STAGE" && find . -type f | LC_ALL=C sort | sed 's|^\./||' | zip -X -9 -q "$(cd "$REPO" && cd "$OUTDIR" && pwd)/$(basename "$OUT")" -@ )

sha256sum "$OUT" | tee "$OUT.sha256"
echo "built: $OUT"
