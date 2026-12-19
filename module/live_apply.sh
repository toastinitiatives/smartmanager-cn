#!/system/bin/sh
# Helper for setups where the phone is NOT rebooted (temporary root).
# Scripts such as post-fs-data.sh / service.sh only run at boot, so they never run there.
#
#   sh live_apply.sh status                      read-only report
#   sh live_apply.sh compile [package ...]       ART-compile registered packages (default: Firewall)
#   sh live_apply.sh restart --yes               restart the Android framework (zygote)
#
# It never mounts anything: mount the module with your metamodule's own live-mount first.
# Run as root. Exit codes: 0 ok, 1 problem found / action failed, 2 usage or not root.

STOCK_ROOT="${STOCK_ROOT:-/system}"
FW=com.sec.android.app.firewall
ALL="com.samsung.android.sm_cn com.samsung.android.sm.devicesecurity.tcm com.samsung.android.applock $FW"
MODE="${COMPILE_MODE:-speed}"
DELAY="${RESTART_DELAY:-3}"
FILES="priv-app/Firewall/Firewall.apk priv-app/SmartManagerCN/SmartManagerCN.apk app/SmartManager_v6_DeviceSecurity_CN/SmartManager_v6_DeviceSecurity_CN.apk app/AppLock/AppLock.apk etc/sysconfig/hiddenapi-package-allowlist-com.sec.android.app.firewall.xml"

[ "$(id -u)" = 0 ] || { echo "Run as root."; exit 2; }

pm_registered() { pm path "$1" 2>/dev/null | grep -q '^package:'; }
files_visible() {
  for f in $FILES; do [ -e "$STOCK_ROOT/$f" ] || return 1; done
  return 0
}

cmd_status() {
  echo "== module files visible through the mount"
  for f in $FILES; do
    if [ -e "$STOCK_ROOT/$f" ]; then echo "  yes  $f"; else echo "  NO   $f"; fi
  done
  echo "== packages known to PackageManager"
  for p in $ALL; do
    if pm_registered "$p"; then echo "  registered      $p  $(pm path "$p" | head -1)"
    else echo "  NOT registered  $p"; fi
  done
  echo "== stock packages that should NOT be active"
  stock_left=0
  for p in com.samsung.android.lool com.samsung.android.sm.devicesecurity; do
    if pm_registered "$p"; then
      echo "  STILL ACTIVE  $p  $(pm path "$p" | head -1)"
      stock_left=1
    else
      echo "  gone          $p"
    fi
  done
  if pm_registered "$FW"; then
    echo "== Firewall package record"
    dumpsys package "$FW" 2>/dev/null | grep -i -E 'codePath=|versionCode=|privateFlags=|flags=|hidden' | head -12
    echo "== Firewall dexopt state"
    dumpsys package dexopt 2>/dev/null | grep -A4 "\[$FW\]"
  fi
  echo "== verdict"
  if ! files_visible; then
    echo "  Some module files are not visible under $STOCK_ROOT: the mount is not active."
    echo "  Mount the module with your metamodule (live) first."
    return 1
  fi
  if ! pm_registered "$FW"; then
    echo "  The files are visible but PackageManager does not know the Firewall package."
    echo "  It scans /system only when the framework starts: run  sh live_apply.sh restart --yes"
    return 1
  fi
  if [ "$stock_left" = 1 ]; then
    echo "  Mount active and Firewall registered, but a stock Smart Manager package is still active."
    echo "  Send this output together with collect_logs.sh."
    return 1
  fi
  echo "  Mount active and Firewall registered. Next: sh live_apply.sh compile"
  return 0
}

cmd_compile() {
  [ "$#" -gt 0 ] || set -- "$FW"
  rc=0
  for p in "$@"; do
    if ! pm_registered "$p"; then echo "skip $p: not registered (see status)"; rc=1; continue; fi
    echo "compiling $p (mode $MODE) ..."
    out=$(cmd package compile -m "$MODE" -f "$p" 2>&1)
    echo "$out"
    if echo "$out" | grep -q '^Success'; then echo "ok: $p"; else echo "FAILED: $p"; rc=1; fi
  done
  return $rc
}

cmd_restart() {
  if [ "$1" != "--yes" ]; then
    echo "This restarts the Android framework: every app closes and the screen locks."
    echo "If your temporary-root method does not survive that, you lose root."
    echo "Repeat with --yes to continue."
    return 2
  fi
  if ! files_visible; then
    echo "Refusing: module files are not visible, a restart would not pick them up."
    echo "Run: sh live_apply.sh status"
    return 1
  fi
  echo "Restarting zygote in ${DELAY}s ..."
  sleep "$DELAY"
  setprop ctl.restart zygote
}

case "$1" in
  status)  cmd_status ;;
  compile) shift; cmd_compile "$@" ;;
  restart) shift; cmd_restart "$@" ;;
  *) echo "usage: sh live_apply.sh status | compile [package ...] | restart --yes"; exit 2 ;;
esac
