#!/system/bin/sh
# Optional diagnostic logging. Does nothing unless the flag file exists:
#   adb shell su -c 'mkdir -p /data/adb/smartmanager_cn && touch /data/adb/smartmanager_cn/debug'
# Everything runs in a background subshell, so boot is never delayed.
MODDIR=${0%/*}
BASE=/data/adb/smartmanager_cn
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
