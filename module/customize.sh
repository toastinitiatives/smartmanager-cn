#!/system/bin/sh
# Installer for Magisk / KernelSU / APatch. Runs after the zip has been extracted to $MODPATH.
# It only writes inside $MODPATH. It never writes to /system and keeps no backups.
# shellcheck shell=sh disable=SC2034

STOCK_ROOT="${STOCK_ROOT:-/system}"   # read-only view of the firmware (overridable for tests)

ui_print " "
ui_print "======================================"
ui_print " Samsung Smart Manager CN - One UI 9"
ui_print " systemless module v$(grep_prop version "$MODPATH/module.prop" 2>/dev/null)"
ui_print "======================================"

[ "$BOOTMODE" = true ] || abort "! Install from the root manager app, not from recovery."
[ -n "$API" ] || API=$(getprop ro.build.version.sdk)

# ---------------------------------------------------------------- device checks
MFR=$(getprop ro.product.manufacturer | tr '[:upper:]' '[:lower:]')
[ "$MFR" = samsung ] || abort "! Samsung devices only (found: $MFR)."
[ "$ARCH" = arm64 ] || abort "! arm64 only (found: $ARCH). The bundled ODEX/VDEX files are arm64."
# AppLock.apk declares minSdkVersion 37 in its manifest.
[ "$API" -ge 37 ] 2>/dev/null || abort "! Android API 37+ required (AppLock minSdk 37). Found API: $API"
ui_print "- Device: $(getprop ro.product.model), Android API $API"

if [ "$KSU" = true ] || [ "$APATCH" = true ]; then
  ui_print "- Root manager: KernelSU/APatch. Files are mounted by your mount"
  ui_print "  metamodule (Hybrid Mount or NoMount); this module mounts nothing itself."
else
  ui_print "- Root manager: Magisk (built-in Magic Mount)."
fi

# ---------------------------------------------------------------- payload check
for f in \
  system/app/AppLock/AppLock.apk \
  system/app/SmartManager_v6_DeviceSecurity_CN/SmartManager_v6_DeviceSecurity_CN.apk \
  system/priv-app/SmartManagerCN/SmartManagerCN.apk \
  system/priv-app/SmartManagerCN/oat/arm64/SmartManagerCN.odex \
  system/priv-app/SmartManagerCN/oat/arm64/SmartManagerCN.vdex \
  system/priv-app/Firewall/Firewall.apk \
  system/etc/sysconfig/hiddenapi-package-allowlist-com.sec.android.app.firewall.xml \
  system/etc/permissions/privapp-permissions-com.samsung.android.applock.xml \
  system/etc/permissions/privapp-permissions-com.samsung.android.sm_cn.xml \
  system/etc/permissions/signature-permissions-com.samsung.android.sm_cn.xml \
  system/etc/permissions/privapp-permissions-com.sec.android.app.firewall.xml \
  system/etc/permissions/signature-permissions-com.sec.android.app.firewall.xml
do
  [ -s "$MODPATH/$f" ] || abort "! Missing payload file: $f"
done
ui_print "- Payload verified (AppLock, DeviceSecurity CN, SmartManager CN, patched Firewall, permission XMLs)."

# Give every shipped file a fresh modification time. The ZIP carries a fixed date (reproducible build),
# and Android's package cache treats an APK that is older than its cache entry as unchanged.
find "$MODPATH/system" -exec touch {} + 2>/dev/null
. "$MODPATH/lib/pm_cache.sh"
ui_print "- Stale PackageManager cache entries removed: $(pm_cache_clear)"

# Firewall ships only the patched APK. The original ODEX/VDEX belong to the unpatched dex files
# and must never sit next to it.
[ ! -e "$MODPATH/system/priv-app/Firewall/oat" ] || abort "! Firewall package must not contain oat/ (ODEX/VDEX of the unpatched APK)."

# ---------------------------------------------------------------- hide conflicting stock apps
# Whiteout = character device 0:0. Documented for Magisk (Magic Mount) and KernelSU (OverlayFS);
# Hybrid Mount's Magic Mount backend lists whiteout support. No .replace markers are used.
# Functions return non-zero on failure; the caller aborts (abort inside a subshell would
# only leave the subshell). Recursion runs in subshells because POSIX sh has no local variables.
make_whiteout() {
  mkdir -p "${1%/*}" || return 1
  mknod "$1" c 0 0 || return 1
  [ -c "$1" ] || return 1
  chcon u:object_r:system_file:s0 "$1" 2>/dev/null
  return 0
}

shadow() {
  rel=$1
  { [ -e "$STOCK_ROOT/$rel" ] || [ -L "$STOCK_ROOT/$rel" ]; } || return 0
  if [ ! -e "$MODPATH/system/$rel" ]; then
    make_whiteout "$MODPATH/system/$rel" || return 1
    ui_print "- Hiding stock /system/$rel"
    return 0
  fi
  # The module ships this path. A file simply overrides. A directory is merged, so hide
  # every stock child that the module does not provide.
  if [ -d "$STOCK_ROOT/$rel" ] && [ ! -L "$STOCK_ROOT/$rel" ] && [ -d "$MODPATH/system/$rel" ]; then
    for p in "$STOCK_ROOT/$rel"/* "$STOCK_ROOT/$rel"/.[!.]*; do
      { [ -e "$p" ] || [ -L "$p" ]; } || continue
      ( shadow "$rel/${p##*/}" ) || return 1
    done
  fi
  return 0
}

if [ -f "$MODPATH/conflicts.list" ]; then
  while IFS= read -r line; do
    case "$line" in ''|'#'*) continue ;; esac
    ( shadow "$line" ) || abort "! Could not hide stock entry: /system/$line"
  done < "$MODPATH/conflicts.list"
fi

. "$MODPATH/lib/fixup.sh"

# Device-independent discovery: ask PackageManager where the stock copies of the replaced apps live,
# instead of relying on directory names that differ between Samsung models.
if [ -f "$MODPATH/packages.list" ] && command -v pm >/dev/null 2>&1; then
  ui_print "- Looking up stock Smart Manager packages ..."
  while IFS= read -r pkg; do
    case "$pkg" in ''|'#'*) continue ;; esac
    path=$(pm path "$pkg" 2>/dev/null | sed -n '1s/^package://p')
    rel=''
    case "$path" in
      '')
        ui_print "  not installed: $pkg" ;;
      /system/app/*/*|/system/priv-app/*/*)
        rel=$(echo "${path#/system/}" | cut -d/ -f1,2) ;;
      /system_ext/app/*/*|/system_ext/priv-app/*/*|/product/app/*/*|/product/priv-app/*/*|/vendor/app/*/*|/vendor/priv-app/*/*|/odm/app/*/*|/odm/priv-app/*/*)
        # Other partitions are reachable below /system (system_ext, product, vendor, odm) and modules
        # address them as system/<partition>/...
        rel=$(echo "${path#/}" | cut -d/ -f1,2,3)
        ui_print "  $pkg is in a separate partition ($path); hiding via system/$rel"
        ui_print "  (support depends on your root manager / mount metamodule; verify with live_apply.sh stock)" ;;
      /data/app/*)
        if fx_is_system_app "$pkg"; then
          ui_print "! $pkg is a store UPDATE of a system app: $path"
          ui_print "  Its /system copy (if any) cannot be located from here, so nothing was hidden for it."
          ui_print "  If it stays active: cmd package uninstall-system-updates $pkg, then reinstall this module."
        else
          ui_print "! $pkg is installed as a normal user app (not part of the firmware): $path"
          ui_print "  A module cannot hide it, so it runs next to the CN version and both declare the same provider names."
          ui_print "  Disable it with: sh live_apply.sh disable-stock   (undo: pm enable --user 0 $pkg)"
        fi ;;
      *)
        ui_print "! $pkg is at $path (unrecognised location), NOT hidden" ;;
    esac
    if [ -n "$rel" ]; then
      ( shadow "$rel" ) || abort "! Could not hide stock entry: /system/$rel"
      ui_print "  $pkg -> /system/$rel"
    fi
  done < "$MODPATH/packages.list"
fi
WHITEOUTS=$(find "$MODPATH/system" -type c 2>/dev/null | wc -l)
ui_print "- Stock directories hidden: $WHITEOUTS"

# ---------------------------------------------------------------- floating_feature.xml
. "$MODPATH/lib/floating_feature.sh"
if ff_generate "$FF_STOCK" "$MODPATH/system/etc/floating_feature.xml"; then
  getprop ro.build.fingerprint > "$MODPATH/.ff_fingerprint"
  ui_print "- floating_feature.xml patched (3 tags), written inside the module only."
else
  abort "! Could not generate floating_feature.xml from $FF_STOCK (rc=$?)."
fi

# ---------------------------------------------------------------- permissions / SELinux labels
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm_recursive "$MODPATH/system" 0 0 0755 0644 u:object_r:system_file:s0
for s in post-fs-data.sh service.sh uninstall.sh collect_logs.sh live_apply.sh; do
  [ -f "$MODPATH/$s" ] && set_perm "$MODPATH/$s" 0 0 0755
done

# Re-enable SecurityActivity right away when the package is already registered (re-install / update).
# On a first install the package is not registered yet; service.sh repeats this at every boot.
fx_msg=$(fx_enable_security_if_disabled); fx_rc=$?
case "$fx_rc" in
  0) [ -n "$fx_msg" ] && ui_print "- $fx_msg" ;;
  1) ui_print "! $fx_msg" ;;
esac
ui_print "- 'App protection' repair runs automatically at every boot (service.sh)."

ui_print " "
ui_print "- Firewall is the PATCHED build (re-signed, not Samsung-signed). It has no ODEX/VDEX,"
ui_print "  so ART compiles it on the device after the first boot."
ui_print "- No reboot (temporary root)? post-fs-data/service scripts will not run, and the"
ui_print "  framework must restart once so PackageManager scans the new apps. See README,"
ui_print "  section 'Temporary root / no reboot' (live_apply.sh)."
ui_print "- Optional debug logs: see README (touch /data/adb/smartmanager_cn/debug)."
ui_print "- Reboot to apply."
ui_print " "
