#!/system/bin/sh
# Keeps the generated floating_feature.xml in sync with the firmware that is actually
# installed (an OTA replaces the stock file; a copy made at install time would go stale).
# Never blocks boot: every path ends in "exit 0".
MODDIR=${0%/*}
BASE=/data/adb/smartmanager_cn
DST="$MODDIR/system/etc/floating_feature.xml"
FPFILE="$MODDIR/.ff_fingerprint"

# shellcheck source=lib/floating_feature.sh
. "$MODDIR/lib/floating_feature.sh" 2>/dev/null || exit 0

note() {
  /system/bin/log -t SmartManagerCN "post-fs-data: $*" 2>/dev/null
  [ -d "$BASE" ] && echo "$(date '+%m-%d %H:%M:%S') post-fs-data: $*" >> "$BASE/module.log" 2>/dev/null
}

FP=$(getprop ro.build.fingerprint)

if ff_is_patched "$FF_STOCK"; then
  # The visible file already carries our values, so the module overlay is mounted (or the
  # firmware ships them). Rewriting files under an active mount is not safe: only report.
  if [ -f "$DST" ] && [ "$(cat "$FPFILE" 2>/dev/null)" != "$FP" ]; then
    note "WARNING: firmware fingerprint changed but the stock floating_feature.xml is hidden by the overlay. Disable the module, reboot once, then re-enable it."
  fi
else
  if ff_generate "$FF_STOCK" "$DST"; then
    echo "$FP" > "$FPFILE"
    note "floating_feature.xml regenerated from stock"
  else
    note "floating_feature.xml NOT regenerated (rc=$?), previous file kept"
  fi
fi
exit 0
