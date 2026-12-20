#!/bin/sh
# Static checks on a built ZIP. Usage: tools/verify.sh dist/SmartManager_CN_OneUI9_vX.zip
# These are file-level checks only. They do NOT prove the module works on a device.
set -eu
ZIP=${1:?usage: tools/verify.sh <module.zip>}
REPO=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

unzip -tq "$ZIP" >/dev/null                         || fail "zip integrity"
unzip -q "$ZIP" -d "$T"
[ -f "$T/META-INF/com/google/android/update-binary" ] || fail "missing update-binary"
[ "$(cat "$T/META-INF/com/google/android/updater-script")" = "#MAGISK" ] || fail "updater-script"
grep -q "hidden-api-whitelisted-app package=\"com.sec.android.app.firewall\"" "$T"/system/etc/sysconfig/*.xml || fail "Firewall hidden-api allowlist missing"
[ -f "$T/module.prop" ] && [ -f "$T/customize.sh" ] || fail "module.prop/customize.sh"
grep -q '^updateJson=https://raw.githubusercontent.com/toastinitiatives/smartmanager-cn/main/update.json$' "$T/module.prop" || fail "updateJson missing/wrong in module.prop"
B=$(sed -n 's/^banner=//p' "$T/module.prop"); [ -n "$B" ] && [ -f "$T/$B" ] || fail "banner= does not point to a file in the zip"
[ "$(head -c 8 "$T/$B" | od -An -tx1 | tr -d ' \n')" = 89504e470d0a1a0a ] || fail "banner is not a PNG"
[ -z "$(find "$T" -name '.replace' -o -name '.remove')" ] || fail ".replace/.remove present"
[ ! -e "$T/backup" ] || fail "backup dir present"
[ -f "$T/system/priv-app/Firewall/Firewall.apk" ] || fail "patched Firewall.apk missing"
[ -z "$(find "$T/system/priv-app/Firewall" -type f -not -name Firewall.apk)" ] || fail "Firewall dir has extra files (oat/?)"
( cd "$T" && sed 's|  .*|  system/priv-app/Firewall/Firewall.apk|' "$REPO/firewall.sha256" | sha256sum -c >/dev/null ) || fail "Firewall.apk hash"
[ -z "$(find "$T" -type d -empty)" ] || fail "empty directory in zip"
for f in customize.sh post-fs-data.sh service.sh uninstall.sh collect_logs.sh live_apply.sh lib/floating_feature.sh lib/snapshot.sh lib/pm_cache.sh; do
  dash -n "$T/$f" || fail "syntax $f"
done
for x in "$T"/system/etc/permissions/*.xml "$T"/system/etc/sysconfig/*.xml; do xmllint --noout "$x" || fail "xml $x"; done
( cd "$T" && sha256sum -c "$REPO/payload.sha256" >/dev/null ) || fail "payload hashes"
echo "verify: OK ($(unzip -Z1 "$ZIP" | wc -l) entries)"
