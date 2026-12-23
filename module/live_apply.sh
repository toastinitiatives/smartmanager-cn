#!/system/bin/sh
# Helper for setups where the phone is NOT rebooted (temporary root).
# Scripts such as post-fs-data.sh / service.sh only run at boot, so they never run there.
#
#   sh live_apply.sh status                      read-only report
#   sh live_apply.sh fixup                       run the boot-time repair now (re-enable SecurityActivity if disabled)
#   sh live_apply.sh disable-stock               disable a user-installed stock Device Care / DeviceSecurity (reversible)
#   sh live_apply.sh stock                       show where the stock Device Care / DeviceSecurity live and why they may still be active
#   sh live_apply.sh security                    diagnose "App protection" not opening (ACTION_SECURITY)
#   sh live_apply.sh enable-security             re-enable SecurityActivity if Android has it disabled
#   sh live_apply.sh clear-cache                 delete stale PackageManager cache of this module's apps
#   sh live_apply.sh compile [package ...]       ART-compile registered packages (default: Firewall)
#   sh live_apply.sh restart --yes               restart the Android framework (zygote)
#
# It never mounts anything: mount the module with your metamodule's own live-mount first.
# Run as root. Exit codes: 0 ok, 1 problem found / action failed, 2 usage or not root.

MODDIR="${MODDIR:-${0%/*}}"
STOCK_ROOT="${STOCK_ROOT:-/system}"
EXPECTED_SM_VERSION=18.0.01.5     # SmartManagerCN.apk versionName shipped by this module
FW=com.sec.android.app.firewall
SEC_ACTION=com.samsung.android.sm.ACTION_SECURITY
ALL="com.samsung.android.sm_cn com.samsung.android.sm.devicesecurity.tcm com.samsung.android.applock $FW"
MODE="${COMPILE_MODE:-speed}"
DELAY="${RESTART_DELAY:-3}"
FILES="priv-app/Firewall/Firewall.apk priv-app/SmartManagerCN/SmartManagerCN.apk app/SmartManager_v6_DeviceSecurity_CN/SmartManager_v6_DeviceSecurity_CN.apk app/AppLock/AppLock.apk etc/sysconfig/hiddenapi-package-allowlist-com.sec.android.app.firewall.xml"

[ "$(id -u)" = 0 ] || { echo "Run as root."; exit 2; }

# shellcheck source=lib/fixup.sh
. "$MODDIR/lib/fixup.sh" || { echo "lib/fixup.sh missing"; exit 2; }

pm_registered() { pm path "$1" 2>/dev/null | grep -q '^package:'; }
files_visible() {
  for f in $FILES; do [ -e "$STOCK_ROOT/$f" ] || return 1; done
  return 0
}

cmd_status() {
  apk_diff=0
  echo "== module files visible through the mount"
  for f in $FILES; do
    if [ -e "$STOCK_ROOT/$f" ]; then echo "  yes  $f"; else echo "  NO   $f"; fi
  done
  echo "== packages known to PackageManager"
  for p in $ALL; do
    if pm_registered "$p"; then echo "  registered      $p  $(pm path "$p" | head -1)"
    else echo "  NOT registered  $p"; fi
  done
  echo "== Smart Manager CN: what PackageManager believes vs what is mounted"
  pmver=$(dumpsys package com.samsung.android.sm_cn 2>/dev/null | sed -n 's/^ *versionName=//p' | head -1)
  echo "  PackageManager versionName: ${pmver:-unknown}   (this module ships $EXPECTED_SM_VERSION)"
  vis="$STOCK_ROOT/priv-app/SmartManagerCN/SmartManagerCN.apk"; own="$MODDIR/system/priv-app/SmartManagerCN/SmartManagerCN.apk"
  if [ -f "$vis" ] && [ -f "$own" ]; then
    if [ "$(sha256sum "$vis" | cut -d' ' -f1)" = "$(sha256sum "$own" | cut -d' ' -f1)" ]; then
      echo "  mounted APK is identical to this module's APK"
    else
      echo "  mounted APK DIFFERS from this module's APK (another module or a stale mount)"; apk_diff=1
    fi
  fi
  if [ -n "$pmver" ] && [ "$pmver" != "$EXPECTED_SM_VERSION" ]; then
    echo "  versionName mismatch: stale PackageManager data. Run: clear-cache, then restart --yes"; apk_diff=1
  fi
  echo "  (App protection does not open? run: sh live_apply.sh security)"
  echo "== stock packages that should NOT be active"
  stock_left=0
  for p in com.samsung.android.lool com.samsung.android.sm.devicesecurity; do
    if pm_registered "$p" && fx_is_disabled "$p"; then
      echo "  disabled      $p  (ok: not active)"
    elif pm_registered "$p"; then
      echo "  STILL ACTIVE  $p  $(pm path "$p" | head -1)   (details: sh live_apply.sh stock)"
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
  if [ "$apk_diff" = 1 ]; then
    echo "  See the Smart Manager CN lines above."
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

cmd_security() {
  echo "== PackageManager record of $SM"
  if ! pm_registered "$SM"; then
    echo "  $SM is not registered with PackageManager (see: sh live_apply.sh status)"
    return 1
  fi
  dumpsys package "$SM" 2>/dev/null | grep -E 'versionName=|codePath=' | head -4
  echo "  components PackageManager lists as disabled:"
  dumpsys package "$SM" 2>/dev/null | sed -n '/disabledComponents:/,/enabledComponents:/p' | head -14
  echo "== does Android resolve $SEC_ACTION for $SM?"
  out=$(cmd package resolve-activity --brief -a "$SEC_ACTION" -p "$SM" 2>&1)
  echo "$out" | head -6
  if echo "$out" | grep -q "$SEC_ACT"; then
    echo "== verdict: the action resolves, so component state is not the cause."
    echo "  Tap 'App protection', then send:  logcat -d | grep -E 'ACTION_SECURITY|SmIntentLauncher|ActivityNotFound|FATAL'"
    return 0
  fi
  echo "== verdict: NOT resolved (or this Android does not support resolve-activity; see output above)"
  if dumpsys package "$SM" 2>/dev/null | sed -n '/disabledComponents:/,/enabledComponents:/p' | grep -q 'SecurityActivity'; then
    echo "  SecurityActivity is listed as DISABLED in PackageManager state."
    echo "  Fix: sh live_apply.sh enable-security"
  else
    echo "  SecurityActivity is not listed as disabled, yet the action does not resolve although the APK declares it."
    echo "  That points to stale PackageManager data: sh live_apply.sh clear-cache ; sh live_apply.sh restart --yes"
  fi
  return 1
}

cmd_enable_security() {
  if ! pm_registered "$SM"; then echo "$SM is not registered (see: status)"; return 1; fi
  out=$(pm enable --user 0 "$SM/$SEC_ACT" 2>&1)
  echo "$out"
  if echo "$out" | grep -qi 'new state: enabled'; then
    echo "SecurityActivity enabled. Try 'App protection' again; run 'security' to re-check."
    return 0
  fi
  echo "FAILED: could not confirm that the component is enabled."
  return 1
}

cmd_stock() {
  for p in com.samsung.android.lool com.samsung.android.sm.devicesecurity; do
    echo "== $p"
    path=$(pm path "$p" 2>/dev/null | sed -n '1s/^package://p')
    if [ -z "$path" ]; then echo "  not registered (good: the stock copy is gone)"; continue; fi
    echo "  pm path: $path"
    dumpsys package "$p" 2>/dev/null | grep -E 'versionName=|codePath=|^ *flags=|privateFlags=' | head -4
    if fx_is_disabled "$p"; then echo "  -> registered but DISABLED: not active (ok)"; continue; fi
    case "$path" in
      /system/app/*|/system/priv-app/*)
        echo "  -> stock copy in /system: the installer should have hidden it (look for a whiteout below)." ;;
      /system_ext/*|/product/*|/vendor/*|/odm/*)
        echo "  -> stock copy is in a separate partition. 1.6.2+ hides it through system/<partition>/... ; reinstall the module and read the installer output." ;;
      /data/app/*)
        if fx_is_system_app "$p"; then
          echo "  -> store UPDATE of a system app (SYSTEM flag set). If it stays active after the module hides the /system copy:"
          echo "     cmd package uninstall-system-updates $p      then: sh live_apply.sh restart --yes"
        else
          echo "  -> normal USER app (no SYSTEM flag): not part of the firmware, so the module cannot hide it."
          echo "     It runs next to Smart Manager CN. To switch it off (reversible): sh live_apply.sh disable-stock"
          echo "     Undo: pm enable --user 0 $p"
        fi ;;
      *) echo "  -> unrecognised location" ;;
    esac
  done
  echo "== whiteout nodes in this module (each hides one stock path)"
  find "$MODDIR/system" -type c 2>/dev/null | sed "s|^$MODDIR/||"
}

cmd_disable_stock() {
  rc=0
  for p in com.samsung.android.lool com.samsung.android.sm.devicesecurity; do
    if ! pm_registered "$p"; then echo "$p: not installed, nothing to do"; continue; fi
    if fx_is_disabled "$p"; then echo "$p: already disabled"; continue; fi
    if fx_is_system_app "$p"; then
      echo "$p: system app or system-app update, not touched (see: stock)"; continue
    fi
    out=$(pm disable-user --user 0 "$p" 2>&1)
    echo "$out"
    if echo "$out" | grep -qi 'new state: disabled'; then
      echo "  disabled. Undo: pm enable --user 0 $p"
    else
      echo "  FAILED: could not confirm that $p is disabled"; rc=1
    fi
  done
  return $rc
}

cmd_fixup() {
  msg=$(fx_enable_security_if_disabled); rc=$?
  case "$rc" in
    0) echo "${msg:-SecurityActivity already enabled: nothing to repair}" ;;
    1) echo "FAILED: $msg" ;;
    2) echo "Smart Manager CN is not registered with PackageManager yet (see: status)" ;;
  esac
  return $rc
}

# internal: started in the background by "restart"; waits for the framework, then repairs.
cmd_post_restart() {
  sleep "${POST_RESTART_SETTLE:-5}"
  if fx_wait_registered "${POST_RESTART_WAIT:-180}"; then
    msg=$(fx_enable_security_if_disabled)
    [ -n "$msg" ] && /system/bin/log -t SmartManagerCN "post-restart: $msg" 2>/dev/null
  fi
  return 0
}

cmd_clear_cache() {
  # shellcheck source=lib/pm_cache.sh
  . "$MODDIR/lib/pm_cache.sh"
  echo "Removed $(pm_cache_clear) stale PackageManager cache file(s). Run 'restart --yes' so Android re-parses the apps."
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
  echo "Restarting zygote in ${DELAY}s ... (the App protection repair runs by itself once Android is back)"
  nohup sh "$MODDIR/live_apply.sh" post-restart >/dev/null 2>&1 &
  sleep "$DELAY"
  setprop ctl.restart zygote
}

case "$1" in
  status)  cmd_status ;;
  stock) cmd_stock ;;
  disable-stock) cmd_disable_stock ;;
  fixup) cmd_fixup ;;
  post-restart) cmd_post_restart ;;
  security) cmd_security ;;
  enable-security) cmd_enable_security ;;
  clear-cache) cmd_clear_cache ;;
  compile) shift; cmd_compile "$@" ;;
  restart) shift; cmd_restart "$@" ;;
  *) echo "usage: sh live_apply.sh status | stock | disable-stock | fixup | security | enable-security | clear-cache | compile [package ...] | restart --yes"; exit 2 ;;
esac
