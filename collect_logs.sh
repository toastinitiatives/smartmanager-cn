#!/system/bin/sh
# Bundles everything useful into one archive. Run as root:
#   adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/collect_logs.sh'
# then pull the path it prints:  adb pull <path>
MODDIR=${0%/*}
BASE=/data/adb/smartmanager_cn
TS=$(date +%Y%m%d-%H%M%S)
WORK=/data/local/tmp/smcn_logs_$TS
OUT=/data/local/tmp/smcn_logs_$TS.tar.gz

mkdir -p "$WORK" || { echo "cannot create $WORK" >&2; exit 1; }
# shellcheck source=lib/snapshot.sh
. "$MODDIR/lib/snapshot.sh"

sm_snapshot > "$WORK/snapshot_now.txt" 2>&1
logcat -d -b all -v threadtime > "$WORK/logcat_buffer_now.txt" 2>&1
dmesg > "$WORK/dmesg_now.txt" 2>&1
{
  echo "### module files with SELinux labels"
  ls -lZR "$MODDIR/system" 2>&1
  echo
  echo "### whiteout nodes (character devices) in module"
  find "$MODDIR/system" -type c 2>&1
  echo
  echo "### .replace markers (must be none)"
  find "$MODDIR" -name '.replace' 2>&1
} > "$WORK/module_tree.txt"
cp "$MODDIR/module.prop" "$WORK/" 2>/dev/null
[ -d "$BASE" ] && cp -r "$BASE" "$WORK/persisted" 2>/dev/null

if tar -czf "$OUT" -C /data/local/tmp "smcn_logs_$TS"; then
  chmod 0644 "$OUT"
  rm -rf "$WORK"
  echo "Archive written: $OUT"
  echo "Pull it with:   adb pull $OUT"
else
  echo "tar failed; raw files remain in $WORK" >&2
  exit 1
fi
