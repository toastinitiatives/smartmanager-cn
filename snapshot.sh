#!/system/bin/sh
# Prints a package / ART / mount snapshot to stdout. Sourced by service.sh and collect_logs.sh.
# Strictly read-only.

sm_snapshot() {
  echo "### date: $(date)"
  echo "### fingerprint: $(getprop ro.build.fingerprint)"
  echo "### model: $(getprop ro.product.model)  sdk: $(getprop ro.build.version.sdk)"
  echo "### one ui (sem): $(getprop ro.build.version.sem)"
  echo "### boot_id: $(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
  echo
  echo "### mounts touching /system (module backends)"
  grep -E ' /system(/| )|overlay|KSU|magisk|nomount|hybrid' /proc/mounts 2>/dev/null | head -40
  echo
  for p in com.samsung.android.sm_cn com.samsung.android.sm.devicesecurity.tcm \
           com.samsung.android.applock com.sec.android.app.firewall \
           com.samsung.android.lool com.samsung.android.sm.devicesecurity; do
    echo "### package $p"
    pm path "$p" 2>&1 | head -5
    dumpsys package "$p" 2>/dev/null | grep -E 'codePath=|versionCode=|versionName=|sharedUser=|userId=|flags=|privateFlags=|primaryCpuAbi=|enabled=|installed=|lastUpdateTime=' | head -20
    echo
  done
  echo "### dexopt state"
  dumpsys package dexopt 2>/dev/null | grep -A4 -E '\[(com.samsung.android.sm_cn|com.samsung.android.sm.devicesecurity.tcm|com.samsung.android.applock|com.sec.android.app.firewall)\]'
  echo
  echo "### floating feature (effective values)"
  grep -E 'SMARTMANAGER_CONFIG_PACKAGE_NAME|DEVICEMONITOR_PACKAGE_NAME|NAL_PRELOADAPP_REGULATION' /system/etc/floating_feature.xml 2>/dev/null
  echo
  echo "### processes"
  # shellcheck disable=SC2009
  ps -A 2>/dev/null | grep -E 'sm_cn|devicesecurity|applock|firewall' | head -20
}
