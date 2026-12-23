#!/system/bin/sh
# Runs at every boot (late_start), always in the background so boot is never delayed.
#  1. Repairs persistent PackageManager state (re-enables SecurityActivity so "App protection" opens).
#  2. Optional diagnostic logging, only when the flag file exists:
#       adb shell su -c 'mkdir -p /data/adb/smartmanager_cn && touch /data/adb/smartmanager_cn/debug'
MODDIR=${0%/*}
BASE="${SM_BASE:-/data/adb/smartmanager_cn}"

(
  # shellcheck source=lib/fixup.sh
  . "$MODDIR/lib/fixup.sh" || exit 0
  _w=0
  while [ "$(getprop sys.boot_completed)" != 1 ] && [ "$_w" -lt 150 ]; do sleep 2; _w=$((_w + 1)); done
  if fx_wait_registered "${SM_WAIT:-120}"; then
    _msg=$(fx_enable_security_if_disabled); _rc=$?
    [ -n "$_msg" ] && {
      /system/bin/log -t SmartManagerCN "service: $_msg (rc=$_rc)" 2>/dev/null
      [ -d "$BASE" ] && echo "$(date '+%m-%d %H:%M:%S') service: $_msg (rc=$_rc)" >> "$BASE/module.log" 2>/dev/null
    }
  else
    /system/bin/log -t SmartManagerCN "service: Smart Manager CN not registered after boot, nothing repaired" 2>/dev/null
  fi
) >/dev/null 2>&1 &

[ -f "$BASE/debug" ] || exit 0

(
  LOGS="$BASE/logs"
  mkdir -p "$LOGS" || exit 0
  cd "$LOGS" || exit 0

  # Keep the two previous boots so an unexpected reboot loop does not erase the evidence.
  rm -rf prev2
  [ -d prev ] && mv prev prev2
  mkdir prev
  for f in logcat.log* boot_snapshot.txt dmesg_boot.txt pstore; do
    [ -e "$f" ] && mv "$f" prev/
  done

  # Size is capped by logcat rotation: about 2 MB x 4 files per boot.
  logcat -b all -v threadtime -f "$LOGS/logcat.log" -r 2048 -n 3 &

  i=0
  while [ "$(getprop sys.boot_completed)" != 1 ] && [ "$i" -lt 150 ]; do
    sleep 2; i=$((i + 1))
  done

  # shellcheck source=lib/snapshot.sh
  . "$MODDIR/lib/snapshot.sh" && sm_snapshot > boot_snapshot.txt 2>&1
  dmesg > dmesg_boot.txt 2>&1
  if ls /sys/fs/pstore/* >/dev/null 2>&1; then
    mkdir -p pstore && cp /sys/fs/pstore/* pstore/ 2>/dev/null
  fi
) >/dev/null 2>&1 &
exit 0
