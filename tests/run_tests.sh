#!/bin/sh
# Host-side simulation of the installer and boot scripts under busybox ash.
# Needs: busybox, unzip, xmllint, a built ZIP (tools/build.sh). Run as root (mknod c 0 0).
# SIMULATION ONLY: nothing here touches a phone, a real /system, Magisk, KernelSU or a metamodule.
set -u
REPO=$(cd "$(dirname "$0")/.." && pwd)
ZIP=${1:-$(ls "$REPO"/dist/SmartManager_CN_OneUI9_v*.zip | tail -1)}
PAYLOAD_ZIP=${PAYLOAD_ZIP:-/mnt/user-data/uploads/system.zip}
FIREWALL_APK=${FIREWALL_APK:-/mnt/user-data/uploads/Firewall.apk}
BB="busybox sh"
PASS=0; FAILS=0
ok()   { PASS=$((PASS+1)); echo "  ok   - $*"; }
bad()  { FAILS=$((FAILS+1)); echo "  FAIL - $*"; }
check(){ desc=$1; shift; if "$@" >/dev/null 2>&1; then ok "$desc"; else bad "$desc"; fi; }

T=$(mktemp -d) || exit 1
[ -n "$T" ] && [ -d "$T" ] || exit 1
trap 'rm -rf "$T"' EXIT

# ---- synthetic firmware fixtures (NOT real Samsung files)
mk_stock() {
  s=$1
  mkdir -p "$s/etc" "$s/priv-app/SmartManager_v5/oat/arm64" "$s/app/SmartManager_v6_DeviceSecurity" \
           "$s/priv-app/SAppLock" "$s/app/AppLock/oat/arm64" "$s/priv-app/Firewall/oat/arm64" \
           "$s/priv-app/SmartManager_v6_DeviceSecurity_CN" "$s/priv-app/Settings"
  : > "$s/priv-app/SmartManager_v5/SmartManager_v5.apk"; : > "$s/priv-app/SmartManager_v5/oat/arm64/x.odex"
  : > "$s/app/SmartManager_v6_DeviceSecurity/a.apk"; : > "$s/priv-app/SAppLock/SAppLock.apk"
  : > "$s/app/AppLock/AppLock.apk"; : > "$s/app/AppLock/oat/arm64/AppLock.odex"
  : > "$s/priv-app/Firewall/Firewall.apk"; : > "$s/priv-app/Firewall/oat/arm64/Firewall.odex"
  : > "$s/priv-app/SmartManager_v6_DeviceSecurity_CN/old.apk"; : > "$s/priv-app/Settings/Settings.apk"
  cat > "$s/etc/floating_feature.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>
<SecFloatingFeatureSet>
    <SEC_FLOATING_FEATURE_SMARTMANAGER_CONFIG_PACKAGE_NAME>com.samsung.android.lool</SEC_FLOATING_FEATURE_SMARTMANAGER_CONFIG_PACKAGE_NAME>
    <SEC_FLOATING_FEATURE_SECURITY_CONFIG_DEVICEMONITOR_PACKAGE_NAME>com.samsung.android.sm.devicesecurity</SEC_FLOATING_FEATURE_SECURITY_CONFIG_DEVICEMONITOR_PACKAGE_NAME>
    <SEC_FLOATING_FEATURE_COMMON_CONFIG_SOMETHING_ELSE>keep_me</SEC_FLOATING_FEATURE_COMMON_CONFIG_SOMETHING_ELSE>
</SecFloatingFeatureSet>
XML
}

cat > "$T/harness.sh" <<'EOF'
ui_print() { echo "$1"; }
abort() { echo "ABORT: $1"; exit 1; }
grep_prop() { sed -n "s/^$1=//p" "$2" | head -1; }
set_perm_recursive() { chmod -R "$4" "$1" 2>/dev/null; :; }
set_perm() { chmod "$4" "$1" 2>/dev/null; :; }
getprop() {
  case "$1" in
    ro.product.manufacturer) echo "${T_MFR:-samsung}" ;;
    ro.product.model) echo "${T_MODEL:-SM-S938B}" ;;
    ro.build.version.sdk) echo 37 ;;
    ro.build.fingerprint) echo "samsung/test/fp:1" ;;
    *) echo ;;
  esac
}
BOOTMODE=true; API=${T_API:-37}; ARCH=${T_ARCH:-arm64}
. "$MODPATH/customize.sh"
echo INSTALL_DONE
EOF

mkdir -p "$T/shim"
cat > "$T/shim/pm" <<'SHIM'
#!/bin/sh
# usage: pm path <pkg>; reads "pkg /path/to.apk" lines from $T_PM_MAP
if [ "$1" = enable ]; then echo "pm $*" >> "${T_PM_LOG:-/dev/null}"; echo "Component {$4} new state: enabled"; exit 0; fi
[ "$1" = path ] && [ -f "$T_PM_MAP" ] && grep "^$2 " "$T_PM_MAP" | head -1 | sed 's|^[^ ]* |package:|'
exit 0
SHIM
cat > "$T/shim/dumpsys" <<'SHIM'
#!/bin/sh
[ "$1" = package ] || exit 0
case " $T_SYSTEM_PKGS " in *" $2 "*) echo "    flags=[ SYSTEM HAS_CODE ]";; *) echo "    flags=[ HAS_CODE ALLOW_CLEAR_USER_DATA ]";; esac
if [ "$2" = com.samsung.android.sm_cn ] && [ -n "$T_DISABLED_SEC" ]; then echo "      disabledComponents:"; echo "        com.samsung.android.sm.security.ui.SecurityActivity"; echo "      enabledComponents:"; fi
exit 0
SHIM
chmod +x "$T/shim/pm" "$T/shim/dumpsys"

install_sim() {   # $1 = scenario dir name (stock tree must already exist at $T/$1/stock)
  d="$T/$1"; rm -rf "$d/mod"; mkdir -p "$d/mod"
  unzip -q "$ZIP" -d "$d/mod"
  PATH="$T/shim:$PATH" MODPATH="$d/mod" STOCK_ROOT="$d/stock" $BB "$T/harness.sh" > "$d/out.txt" 2>&1
  echo $?
}
snap() { ( cd "$1" && find . | LC_ALL=C sort | while read -r f; do stat -c '%n %F %s' "$f"; done | sha256sum ); }

echo "== A. happy path against a fake stock tree"
mkdir -p "$T/A"; mk_stock "$T/A/stock"
before=$(snap "$T/A/stock")
rc=$(install_sim A); M="$T/A/mod"
check "installer exits 0" [ "$rc" = 0 ]
check "prints INSTALL_DONE" grep -q INSTALL_DONE "$T/A/out.txt"
check "whiteout: priv-app/SmartManager_v5" test -c "$M/system/priv-app/SmartManager_v5"
check "whiteout: app/SmartManager_v6_DeviceSecurity" test -c "$M/system/app/SmartManager_v6_DeviceSecurity"
check "whiteout: priv-app/SAppLock" test -c "$M/system/priv-app/SAppLock"
check "whiteout: stock priv-app/..._DeviceSecurity_CN (not shipped there)" test -c "$M/system/priv-app/SmartManager_v6_DeviceSecurity_CN"
check "merge case: stock AppLock/oat hidden" test -c "$M/system/app/AppLock/oat"
check "merge case: shipped AppLock.apk is a real file" test -f "$M/system/app/AppLock/AppLock.apk"
check "Firewall: shipped patched Firewall.apk is a real file (not hidden)" test -f "$M/system/priv-app/Firewall/Firewall.apk"
check "Firewall: stock oat (old ODEX/VDEX) hidden" test -c "$M/system/priv-app/Firewall/oat"
check "Firewall: only Firewall.apk as real file" sh -c "[ \"\$(find '$M/system/priv-app/Firewall' -type f | wc -l)\" = 1 ]"
check "unrelated stock app untouched" test ! -e "$M/system/priv-app/Settings"
check "no .replace/.remove anywhere" sh -c "[ -z \"\$(find '$M' -name .replace -o -name .remove)\" ]"
check "no backup dir" test ! -e "$M/backup"
check "Firewall hidden-API allowlist installed" test -s "$M/system/etc/sysconfig/hiddenapi-package-allowlist-com.sec.android.app.firewall.xml"
FF="$M/system/etc/floating_feature.xml"
check "floating_feature.xml generated" test -s "$FF"
check "ff: SM package replaced" grep -q '<SEC_FLOATING_FEATURE_SMARTMANAGER_CONFIG_PACKAGE_NAME>com.samsung.android.sm_cn<' "$FF"
check "ff: DeviceMonitor package replaced" grep -q '<SEC_FLOATING_FEATURE_SECURITY_CONFIG_DEVICEMONITOR_PACKAGE_NAME>com.samsung.android.sm.devicesecurity.tcm<' "$FF"
check "ff: NAL tag inserted" grep -q '<SEC_FLOATING_FEATURE_COMMON_SUPPORT_NAL_PRELOADAPP_REGULATION>TRUE<' "$FF"
check "ff: unrelated tag preserved" grep -q 'keep_me' "$FF"
check "ff: well-formed XML" xmllint --noout "$FF"
after=$(snap "$T/A/stock")
check "stock tree unmodified by installer" [ "$before" = "$after" ]

echo "== B. failure paths abort cleanly"
mkdir -p "$T/B1" "$T/B2" "$T/B3"; for n in B1 B2 B3; do mk_stock "$T/$n/stock"; done
rc=$(T_API=36 install_sim B1);   check "API 36 aborts" [ "$rc" = 1 ]
rc=$(T_MFR=google install_sim B2); check "non-Samsung aborts" [ "$rc" = 1 ]
rc=$(T_ARCH=arm install_sim B3);  check "non-arm64 aborts" [ "$rc" = 1 ]
d="$T/B4"; mkdir -p "$d/stock" "$d/mod"; mk_stock "$d/stock"; unzip -q "$ZIP" -d "$d/mod"
rm "$d/mod/system/priv-app/SmartManagerCN/SmartManagerCN.apk"
MODPATH="$d/mod" STOCK_ROOT="$d/stock" $BB "$T/harness.sh" > "$d/out.txt" 2>&1; rc=$?
check "missing payload aborts" [ "$rc" = 1 ]
d="$T/B5"; mkdir -p "$d/stock" "$d/mod"; mk_stock "$d/stock"; rm "$d/stock/etc/floating_feature.xml"; unzip -q "$ZIP" -d "$d/mod"
MODPATH="$d/mod" STOCK_ROOT="$d/stock" $BB "$T/harness.sh" > "$d/out.txt" 2>&1; rc=$?
check "missing stock floating_feature.xml aborts" [ "$rc" = 1 ]
d="$T/B7"; mkdir -p "$d/stock" "$d/mod"; mk_stock "$d/stock"; unzip -q "$ZIP" -d "$d/mod"; mkdir -p "$d/mod/system/priv-app/Firewall/oat"; : > "$d/mod/system/priv-app/Firewall/oat/x"
MODPATH="$d/mod" STOCK_ROOT="$d/stock" $BB "$T/harness.sh" > "$d/out.txt" 2>&1; rc=$?
check "Firewall package containing oat/ aborts" [ "$rc" = 1 ]
d="$T/B8"; mkdir -p "$d/stock" "$d/mod"; mk_stock "$d/stock"; unzip -q "$ZIP" -d "$d/mod"; rm "$d/mod/system/priv-app/Firewall/Firewall.apk"
MODPATH="$d/mod" STOCK_ROOT="$d/stock" $BB "$T/harness.sh" > "$d/out.txt" 2>&1; rc=$?
check "missing Firewall.apk aborts" [ "$rc" = 1 ]
mkdir -p "$T/B6"; mk_stock "$T/B6/stock"
rc=$(T_MODEL=SM-A366B install_sim B6); check "any Samsung model installs (SM-A366B)" [ "$rc" = 0 ]
check "no 'target device' warning for other models" sh -c "! grep -qi 'not the target' '$T/B6/out.txt'"
check "model is printed as information" grep -q 'Device: SM-A366B' "$T/B6/out.txt"

echo "== C. device without any stock conflicts"
mkdir -p "$T/C/stock/etc"; cp "$T/A/stock/etc/floating_feature.xml" "$T/C/stock/etc/"
rc=$(install_sim C); check "installs" [ "$rc" = 0 ]
check "zero whiteouts" sh -c "[ \"\$(find '$T/C/mod/system' -type c | wc -l)\" = 0 ]"
check "Firewall dir holds exactly Firewall.apk" sh -c "[ \"\$(ls -A '$T/C/mod/system/priv-app/Firewall')\" = Firewall.apk ]"

echo "== D. floating_feature edge cases (busybox ash)"
ff() { $BB -c ". '$REPO/module/lib/floating_feature.sh'; $1"; }
printf '<SecFloatingFeatureSet>\n</SecFloatingFeatureSet>\n' > "$T/min.xml"
ff "ff_generate '$T/min.xml' '$T/min.out'"
check "minimal file: 3 tags inserted" sh -c "[ \$(grep -c SEC_FLOATING_FEATURE '$T/min.out') = 3 ]"
ff "ff_generate '$T/min.out' '$T/min.out2'"; check "idempotent" cmp -s "$T/min.out" "$T/min.out2"
printf '<SecFloatingFeatureSet>\n <SEC_FLOATING_FEATURE_COMMON_SUPPORT_NAL_PRELOADAPP_REGULATION/>\n</SecFloatingFeatureSet>\n' > "$T/sc.xml"
ff "ff_generate '$T/sc.xml' '$T/sc.out'"; check "self-closing tag converted" grep -q 'REGULATION>TRUE<' "$T/sc.out"
printf 'garbage' > "$T/bad.xml"; echo KEEP > "$T/bad.dst"
ff "ff_generate '$T/bad.xml' '$T/bad.dst'"; check "malformed source rejected, dst untouched" sh -c "[ \"\$(cat '$T/bad.dst')\" = KEEP ]"
: > "$T/empty.xml"; ff "ff_generate '$T/empty.xml' '$T/e.dst'"; check "empty source rejected, no dst" test ! -e "$T/e.dst"
check "no temp files left behind" sh -c "[ -z \"\$(ls '$T' | grep '\\.tmp\\.')\" ]"

echo "== E. post-fs-data.sh logic"
E="$T/E"; mkdir -p "$E/mod/lib" "$E/mod/system/etc" "$E/stock/etc" "$E/bin"
cp "$REPO/module/post-fs-data.sh" "$E/mod/"; cp "$REPO/module/lib/floating_feature.sh" "$E/mod/lib/"
cp "$T/A/stock/etc/floating_feature.xml" "$E/stock/etc/"
printf '#!/bin/sh\necho "fp-${T_FP:-1}"\n' > "$E/bin/getprop"; printf '#!/bin/sh\nexit 0\n' > "$E/bin/log"; chmod +x "$E/bin/"*
runpfd() { PATH="$E/bin:$PATH" STOCK_ROOT="$E/stock" T_FP=$1 $BB "$E/mod/post-fs-data.sh"; }
runpfd 1; rc=$?
check "stock visible: generates module file" test -s "$E/mod/system/etc/floating_feature.xml"
check "fingerprint recorded" grep -q 'fp-1' "$E/mod/.ff_fingerprint"
check "script exits 0" [ "$rc" = 0 ]
cp "$E/mod/system/etc/floating_feature.xml" "$E/gen1.xml"
cp "$E/gen1.xml" "$E/stock/etc/floating_feature.xml"      # simulate: overlay already visible
runpfd 2; rc=$?
check "overlay visible + new fingerprint: module file untouched" cmp -s "$E/gen1.xml" "$E/mod/system/etc/floating_feature.xml"
check "...and still exits 0" [ "$rc" = 0 ]
echo "<broken" > "$E/stock/etc/floating_feature.xml"
runpfd 3; rc=$?
check "bad stock file: previous module file kept" cmp -s "$E/gen1.xml" "$E/mod/system/etc/floating_feature.xml"
check "...and still exits 0" [ "$rc" = 0 ]


echo "== G. live_apply.sh (temporary-root / no-reboot helper), stubbed pm/cmd/dumpsys/setprop"
G="$T/G"; mkdir -p "$G/bin" "$G/sys"
cat > "$G/bin/pm" <<'SHIM'
#!/bin/sh
if [ "$1" = enable ]; then echo "pm $*" >> "$G_LOG"; echo "Component {$4} new state: ${G_ENABLE_STATE:-enabled}"; exit 0; fi
if [ "$1" = disable-user ]; then echo "pm $*" >> "$G_LOG"; echo "Package $4 new state: disabled-user"; exit 0; fi
if [ "$1 $2" = "list packages" ]; then for x in $G_DISABLED_PKGS; do echo "package:$x"; done; exit 0; fi
[ "$1" = path ] && [ -n "$G_REGISTERED" ] && case " $G_REGISTERED " in *" $2 "*) echo "package:${G_PM_PATH:-/system/priv-app/x/base.apk}";; esac
exit 0
SHIM
cat > "$G/bin/cmd" <<'SHIM'
#!/bin/sh
echo "cmd $*" >> "$G_LOG"
if [ "$1 $2" = "package resolve-activity" ]; then echo "${G_RESOLVE_OUT:-No activity found}"; exit 0; fi
echo "${G_COMPILE_OUT:-Success}"
SHIM
cat > "$G/bin/dumpsys" <<'SHIM'
#!/bin/sh
if [ "$1" = package ]; then
  case " $G_SYSTEM_PKGS " in *" $2 "*) echo "    flags=[ SYSTEM HAS_CODE ]";; *) echo "    flags=[ HAS_CODE ALLOW_CLEAR_USER_DATA ]";; esac
fi
if [ "$1" = package ] && [ "$2" = com.samsung.android.sm_cn ]; then
  [ -n "$G_PM_VERSION" ] && echo "    versionName=$G_PM_VERSION"
  if [ -n "$G_DISABLED_SEC" ]; then echo "      disabledComponents:"; echo "        com.samsung.android.sm.security.ui.SecurityActivity"; echo "      enabledComponents:"; fi
fi
exit 0
SHIM
printf '#!/bin/sh\necho "setprop $*" >> "$G_LOG"\n' > "$G/bin/setprop"
chmod +x "$G/bin/"*
live() { PATH="$G/bin:$PATH" G_LOG="$G/log" STOCK_ROOT="$G/sys" RESTART_DELAY=0 POST_RESTART_WAIT=0 POST_RESTART_SETTLE=0 $BB "$REPO/module/live_apply.sh" "$@"; }
: > "$G/log"
live status >"$G/o1" 2>&1; rc=$?
check "status: mount inactive -> rc 1 + message" sh -c "[ $rc = 1 ] && grep -q 'mount is not active' '$G/o1'"
for f in priv-app/Firewall/Firewall.apk priv-app/SmartManagerCN/SmartManagerCN.apk app/SmartManager_v6_DeviceSecurity_CN/SmartManager_v6_DeviceSecurity_CN.apk app/AppLock/AppLock.apk etc/sysconfig/hiddenapi-package-allowlist-com.sec.android.app.firewall.xml; do mkdir -p "$G/sys/$(dirname $f)"; : > "$G/sys/$f"; done
live status >"$G/o2" 2>&1; rc=$?
check "status: visible but unregistered -> suggests restart" sh -c "[ $rc = 1 ] && grep -q 'restart --yes' '$G/o2'"
G_REGISTERED="com.sec.android.app.firewall" live status >"$G/o3" 2>&1; rc=$?
check "status: registered -> rc 0" sh -c "[ $rc = 0 ] && grep -q 'Firewall registered' '$G/o3'"
live compile >"$G/o4" 2>&1; rc=$?
check "compile: unregistered package skipped, rc 1, cmd not called" sh -c "[ $rc = 1 ] && ! grep -q 'cmd package compile' '$G/log'"
G_REGISTERED="com.sec.android.app.firewall" live compile >"$G/o5" 2>&1; rc=$?
check "compile: registered -> cmd package compile -m speed -f called, rc 0" sh -c "[ $rc = 0 ] && grep -q 'cmd package compile -m speed -f com.sec.android.app.firewall' '$G/log'"
G_REGISTERED="com.sec.android.app.firewall" G_COMPILE_OUT="Failure: boom" live compile >"$G/o6" 2>&1; rc=$?
check "compile: tool failure is reported, rc 1, no false success" sh -c "[ $rc = 1 ] && grep -q 'FAILED' '$G/o6' && ! grep -q '^ok:' '$G/o6'"
: > "$G/log"; live restart >"$G/o7" 2>&1; rc=$?
check "restart without --yes: rc 2, nothing restarted" sh -c "[ $rc = 2 ] && [ ! -s '$G/log' ]"
live restart --yes >"$G/o8" 2>&1; rc=$?
check "restart --yes: setprop ctl.restart zygote" sh -c "[ $rc = 0 ] && grep -q 'setprop ctl.restart zygote' '$G/log'"
rm "$G/sys/priv-app/Firewall/Firewall.apk"; : > "$G/log"; live restart --yes >"$G/o9" 2>&1; rc=$?
check "restart refused when mount inactive" sh -c "[ $rc = 1 ] && [ ! -s '$G/log' ]"

G_REGISTERED="com.sec.android.app.firewall com.samsung.android.lool" live status >"$G/o10" 2>&1; rc=$?
check "status: stock Smart Manager still active -> rc 1 + STILL ACTIVE" sh -c "[ $rc = 1 ] && grep -q 'STILL ACTIVE  com.samsung.android.lool' '$G/o10'"

mkdir -p "$G/sys/priv-app/Firewall"; : > "$G/sys/priv-app/Firewall/Firewall.apk"   # restore fixture removed by the restart test
G_REGISTERED="com.sec.android.app.firewall" G_PM_VERSION=18.0.00.7 live status >"$G/o11" 2>&1; rc=$?
check "status: PackageManager versionName != shipped -> flagged, suggests clear-cache" sh -c "[ $rc = 1 ] && grep -q 'versionName mismatch' '$G/o11' && grep -q 'clear-cache' '$G/o11'"
G_REGISTERED="com.sec.android.app.firewall" G_PM_VERSION=18.0.01.5 live status >"$G/o12" 2>&1; rc=$?
check "status: matching versionName -> rc 0" [ "$rc" = 0 ]
mkdir -p "$G/mod/lib" "$G/mod2/lib"; cp "$REPO/module/lib/fixup.sh" "$G/mod/lib/"; cp "$REPO/module/lib/fixup.sh" "$G/mod2/lib/"
mkdir -p "$G/mod/system/priv-app/SmartManagerCN" "$G/sys/priv-app/SmartManagerCN"; echo AAA > "$G/mod/system/priv-app/SmartManagerCN/SmartManagerCN.apk"; echo BBB > "$G/sys/priv-app/SmartManagerCN/SmartManagerCN.apk"
G_REGISTERED="com.sec.android.app.firewall" MODDIR="$G/mod" live status >"$G/o13" 2>&1; rc=$?
check "status: mounted APK differs from module APK -> flagged" sh -c "[ $rc = 1 ] && grep -q 'DIFFERS' '$G/o13'"
cp "$G/mod/system/priv-app/SmartManagerCN/SmartManagerCN.apk" "$G/sys/priv-app/SmartManagerCN/SmartManagerCN.apk"
G_REGISTERED="com.sec.android.app.firewall" MODDIR="$G/mod" live status >"$G/o14" 2>&1
check "status: identical APK reported" grep -q 'identical to this module' "$G/o14"
mkdir -p "$G/cache/abc123"; : > "$G/cache/abc123/SmartManagerCN-0"; : > "$G/cache/abc123/Settings-0"
PM_CACHE_ROOT="$G/cache/abc123" live clear-cache >"$G/o15" 2>&1; rc=$?
check "clear-cache: removes only this module's entries" sh -c "[ $rc = 0 ] && [ ! -e '$G/cache/abc123/SmartManagerCN-0' ] && [ -e '$G/cache/abc123/Settings-0' ]"

mkdir -p "$G/sys/priv-app/Firewall"; : > "$G/sys/priv-app/Firewall/Firewall.apk"
RES="com.samsung.android.sm_cn/com.samsung.android.sm.security.ui.SecurityActivity"
G_REGISTERED="com.samsung.android.sm_cn" G_RESOLVE_OUT="$RES" live security >"$G/o20" 2>&1; rc=$?
check "security: action resolves -> rc 0, says component state is not the cause" sh -c "[ $rc = 0 ] && grep -q 'action resolves' '$G/o20'"
G_REGISTERED="com.samsung.android.sm_cn" G_DISABLED_SEC=1 live security >"$G/o21" 2>&1; rc=$?
check "security: unresolved + listed disabled -> suggests enable-security" sh -c "[ $rc = 1 ] && grep -q 'DISABLED' '$G/o21' && grep -q 'enable-security' '$G/o21'"
G_REGISTERED="com.samsung.android.sm_cn" live security >"$G/o22" 2>&1; rc=$?
check "security: unresolved + not disabled -> points to stale data (clear-cache)" sh -c "[ $rc = 1 ] && grep -q 'stale PackageManager data' '$G/o22'"
live security >"$G/o23" 2>&1; rc=$?
check "security: package not registered -> rc 1 with explanation" sh -c "[ $rc = 1 ] && grep -q 'not registered' '$G/o23'"
: > "$G/log"; G_REGISTERED="com.samsung.android.sm_cn" live enable-security >"$G/o24" 2>&1; rc=$?
check "enable-security: runs pm enable on exactly SecurityActivity, rc 0" sh -c "[ $rc = 0 ] && grep -q 'pm enable --user 0 $RES' '$G/log' && [ \$(grep -c 'pm enable' '$G/log') = 1 ]"
G_REGISTERED="com.samsung.android.sm_cn" G_ENABLE_STATE=default live enable-security >"$G/o25" 2>&1; rc=$?
check "enable-security: unconfirmed state is reported as FAILED, rc 1" sh -c "[ $rc = 1 ] && grep -q FAILED '$G/o25'"

# ---- live_apply stock
G_REGISTERED="com.samsung.android.lool" live stock >"$G/o30" 2>&1; rc=$?
echo "pm path stub returns /system/priv-app/x/base.apk" >/dev/null
check "stock: /system copy -> says installer should have hidden it" sh -c "grep -q 'stock copy in /system' '$G/o30'"
live stock >"$G/o31" 2>&1
check "stock: nothing registered -> 'stock copy is gone'" grep -q 'stock copy is gone' "$G/o31"
mkdir -p "$G/mod2/system"; mknod "$G/mod2/system/hidden_node" c 0 0
MODDIR="$G/mod2" live stock >"$G/o32" 2>&1
check "stock: lists whiteout nodes of the module" grep -q 'system/hidden_node' "$G/o32"
G_REGISTERED="com.samsung.android.lool" G_SYSTEM_PKGS="com.samsung.android.lool" G_PM_PATH=/data/app/~~ab/com.samsung.android.lool-x/base.apk live stock >"$G/o33" 2>&1
check "stock: store UPDATE of a system app (SYSTEM flag) -> uninstall-system-updates" sh -c "grep -q 'store UPDATE of a system app' '$G/o33' && grep -q 'uninstall-system-updates com.samsung.android.lool' '$G/o33'"
G_REGISTERED="com.samsung.android.lool" G_PM_PATH=/data/app/~~ab/com.samsung.android.lool-x/base.apk live stock >"$G/o35" 2>&1
check "stock: plain USER app (no SYSTEM flag) -> says module cannot hide it, offers disable-stock, not uninstall-system-updates" sh -c "grep -q 'normal USER app' '$G/o35' && grep -q 'disable-stock' '$G/o35' && ! grep -q 'uninstall-system-updates' '$G/o35'"
G_REGISTERED="com.samsung.android.lool" G_DISABLED_PKGS="com.samsung.android.lool" G_PM_PATH=/data/app/~~ab/com.samsung.android.lool-x/base.apk live stock >"$G/o36" 2>&1
check "stock: disabled user app -> reported as disabled (ok)" grep -q 'DISABLED: not active' "$G/o36"
G_REGISTERED="com.samsung.android.lool" G_PM_PATH=/product/priv-app/DC/DC.apk live stock >"$G/o34" 2>&1
check "stock: separate partition -> says so" grep -q 'separate partition' "$G/o34"

# ---- fixup / disable-stock / restart repair / service.sh
: > "$G/log"; G_REGISTERED="com.samsung.android.sm_cn" G_DISABLED_SEC=1 live fixup >"$G/o40" 2>&1; rc=$?
check "fixup: disabled SecurityActivity -> re-enabled exactly once" sh -c "[ $rc = 0 ] && grep -q 're-enabled' '$G/o40' && [ \$(grep -c 'pm enable' '$G/log') = 1 ]"
: > "$G/log"; G_REGISTERED="com.samsung.android.sm_cn" live fixup >"$G/o41" 2>&1; rc=$?
check "fixup: already enabled -> no pm enable call (no needless state change)" sh -c "[ $rc = 0 ] && ! grep -q 'pm enable' '$G/log'"
live fixup >"$G/o42" 2>&1; rc=$?
check "fixup: package not registered -> rc 2, explained" sh -c "[ $rc = 2 ] && grep -q 'not registered' '$G/o42'"
: > "$G/log"; G_REGISTERED="com.samsung.android.lool com.samsung.android.sm.devicesecurity" G_SYSTEM_PKGS="com.samsung.android.sm.devicesecurity" live disable-stock >"$G/o43" 2>&1; rc=$?
check "disable-stock: user app disabled, undo hint printed, system app left alone" sh -c "[ $rc = 0 ] && grep -q 'pm disable-user --user 0 com.samsung.android.lool' '$G/log' && [ \$(grep -c 'pm disable-user' '$G/log') = 1 ] && grep -q 'Undo: pm enable --user 0 com.samsung.android.lool' '$G/o43' && grep -q 'system app or system-app update, not touched' '$G/o43'"
: > "$G/log"; G_REGISTERED="com.samsung.android.lool" G_DISABLED_PKGS="com.samsung.android.lool" live disable-stock >"$G/o44" 2>&1
check "disable-stock: already disabled -> nothing done" sh -c "grep -q 'already disabled' '$G/o44' && ! grep -q 'pm disable-user' '$G/log'"
live disable-stock >"$G/o45" 2>&1
check "disable-stock: nothing installed -> nothing to do, rc 0" sh -c "grep -q 'nothing to do' '$G/o45'"
G_REGISTERED="com.sec.android.app.firewall com.samsung.android.lool" G_DISABLED_PKGS="com.samsung.android.lool" live status >"$G/o46" 2>&1
check "status: disabled stock package is not reported as STILL ACTIVE" sh -c "grep -q 'disabled      com.samsung.android.lool' '$G/o46' && ! grep -q 'STILL ACTIVE' '$G/o46'"
mkdir -p "$G/sys/priv-app/Firewall"; : > "$G/sys/priv-app/Firewall/Firewall.apk"
: > "$G/log"; G_REGISTERED="com.samsung.android.sm_cn" G_DISABLED_SEC=1 live restart --yes >"$G/o47" 2>&1; rc=$?
n=0; while [ "$n" -lt 30 ] && ! grep -q 'pm enable' "$G/log"; do sleep 0.1; n=$((n+1)); done
check "restart --yes: starts the background repair that re-enables SecurityActivity" sh -c "[ $rc = 0 ] && grep -q 'setprop ctl.restart zygote' '$G/log' && grep -q 'pm enable' '$G/log'"
printf '#!/bin/sh\necho 1\n' > "$G/bin/getprop"; chmod +x "$G/bin/getprop"
rm -rf "$G/base"; : > "$G/log"
PATH="$G/bin:$PATH" G_LOG="$G/log" SM_BASE="$G/base" SM_WAIT=4 G_REGISTERED="com.samsung.android.sm_cn" G_DISABLED_SEC=1 $BB "$REPO/module/service.sh"; rc=$?
n=0; while [ "$n" -lt 40 ] && ! grep -q 'pm enable' "$G/log"; do sleep 0.1; n=$((n+1)); done
check "service.sh WITHOUT debug flag still repairs SecurityActivity at boot, returns immediately" sh -c "[ $rc = 0 ] && grep -q 'pm enable --user 0 com.samsung.android.sm_cn/com.samsung.android.sm.security.ui.SecurityActivity' '$G/log'"
check "service.sh without debug flag creates no log directory (no storage use)" test ! -e "$G/base/logs"
check "fx_wait_registered 0 still checks once and succeeds when registered" sh -c "G_REGISTERED=com.samsung.android.sm_cn PATH='$G/bin:'\$PATH $BB -c '. $REPO/module/lib/fixup.sh; fx_wait_registered 0'"
check "fx_wait_registered 0 times out with rc 1 when not registered" sh -c "PATH='$G/bin:'\$PATH $BB -c '. $REPO/module/lib/fixup.sh; fx_wait_registered 0'; [ \$? = 1 ]"

echo "== H. package-based discovery (pm path), device-independent"
H="$T/H"; mkdir -p "$H/stock/product/priv-app/Firewall" "$H/stock/system_ext/priv-app/Odd_Ext"; : > "$H/stock/product/priv-app/Firewall/Firewall.apk"; : > "$H/stock/system_ext/priv-app/Odd_Ext/ext.apk"
mkdir -p "$H/stock/etc" "$H/stock/priv-app/Odd_SmartMgr/oat" "$H/stock/app/Odd_DevSec" "$H/stock/priv-app/SmartManagerCN/oat" "$H/stock/app/UpdatedViaStore"
cp "$T/A/stock/etc/floating_feature.xml" "$H/stock/etc/"
: > "$H/stock/priv-app/Odd_SmartMgr/lool.apk"; : > "$H/stock/app/Odd_DevSec/ds.apk"
: > "$H/stock/priv-app/SmartManagerCN/SmartManagerCN.apk"; : > "$H/stock/priv-app/SmartManagerCN/stale.txt"
cat > "$H/map" <<'MAP'
com.samsung.android.lool /system/priv-app/Odd_SmartMgr/lool.apk
com.samsung.android.sm.devicesecurity /system/app/Odd_DevSec/ds.apk
com.samsung.android.sm_cn /system/priv-app/SmartManagerCN/SmartManagerCN.apk
com.samsung.android.applock /data/app/~~abc/com.samsung.android.applock-xyz/base.apk
com.sec.android.app.firewall /product/priv-app/Firewall/Firewall.apk
com.samsung.android.sm.devicesecurity.tcm /system_ext/priv-app/Odd_Ext/ext.apk
MAP
rc=$(T_SYSTEM_PKGS="com.samsung.android.applock" T_PM_MAP="$H/map" install_sim H); M="$H/mod"
check "installs" [ "$rc" = 0 ]
check "stock Smart Manager found via pm path (unusual dir name) is hidden" test -c "$M/system/priv-app/Odd_SmartMgr"
check "stock DeviceSecurity found via pm path is hidden" test -c "$M/system/app/Odd_DevSec"
check "re-install over mounted module: shipped APK kept" test -f "$M/system/priv-app/SmartManagerCN/SmartManagerCN.apk"
check "re-install over mounted module: stale leftover hidden" test -c "$M/system/priv-app/SmartManagerCN/stale.txt"
check "store-updated app (/data/app) is not whited out" test ! -e "$M/system/app/UpdatedViaStore"
check "/data/app path produces a visible warning naming the package and path" grep -q 'applock is a store UPDATE of a system app: /data/app' "$H/out.txt"
check "stock app in /product is hidden via system/product/..." test -c "$M/system/product/priv-app/Firewall"
check "stock app in /system_ext is hidden via system/system_ext/..." test -c "$M/system/system_ext/priv-app/Odd_Ext"
check "other-partition hiding is announced with its caveat" grep -q 'separate partition' "$H/out.txt"
check "/data/app system-app update: explained with the fix command" sh -c "grep -q 'UPDATE of a system app' '$H/out.txt' && grep -q 'uninstall-system-updates' '$H/out.txt'"
check "unlisted package is ignored" sh -c "! grep -q 'Settings' '$H/out.txt'"
mkdir -p "$T/H2/stock/etc"; cp "$T/A/stock/etc/floating_feature.xml" "$T/H2/stock/etc/"
mkdir -p "$T/H3/stock/etc"; cp "$T/A/stock/etc/floating_feature.xml" "$T/H3/stock/etc/"
cat > "$T/H3/map" <<'MAP'
com.samsung.android.lool /data/app/~~x/com.samsung.android.lool-y/base.apk
com.samsung.android.sm_cn /system/priv-app/SmartManagerCN/SmartManagerCN.apk
MAP
: > "$T/H3/pmlog"
rc=$(T_DISABLED_SEC=1 T_PM_LOG="$T/H3/pmlog" T_PM_MAP="$T/H3/map" install_sim H3)
check "installs" [ "$rc" = 0 ]
check "plain user-app Device Care: explained (cannot be hidden) with disable-stock and undo" sh -c "grep -q 'normal user app' '$T/H3/out.txt' && grep -q 'disable-stock' '$T/H3/out.txt' && grep -q 'pm enable --user 0 com.samsung.android.lool' '$T/H3/out.txt'"
check "re-install with SecurityActivity disabled: installer re-enables it" sh -c "grep -q 'has been re-enabled' '$T/H3/out.txt' && grep -q 'SecurityActivity' '$T/H3/pmlog'"
check "installer states that the repair also runs at every boot" grep -q 'runs automatically at every boot' "$T/H3/out.txt"

rc=$(install_sim H2); check "pm returns nothing at all: installs, no crash" [ "$rc" = 0 ]

echo "== I. package cache + modification times at install"
mkdir -p "$T/I/stock" "$T/I/cache/h1"; mk_stock "$T/I/stock"
: > "$T/I/cache/h1/SmartManagerCN-0"; : > "$T/I/cache/h1/AppLock-12"; : > "$T/I/cache/h1/Firewall-0"; : > "$T/I/cache/h1/Settings-0"; : > "$T/I/cache/OtherApp-0"
rc=$(PM_CACHE_ROOT="$T/I/cache/h1" install_sim I); M="$T/I/mod"
check "installs" [ "$rc" = 0 ]
check "cache entries of module apps removed" sh -c "[ ! -e '$T/I/cache/h1/SmartManagerCN-0' ] && [ ! -e '$T/I/cache/h1/AppLock-12' ] && [ ! -e '$T/I/cache/h1/Firewall-0' ]"
check "unrelated cache entries untouched" sh -c "[ -e '$T/I/cache/h1/Settings-0' ] && [ -e '$T/I/cache/OtherApp-0' ]"
check "installer reports the count (3)" grep -q 'cache entries removed: 3' "$T/I/out.txt"
check "shipped APK mtime refreshed (newer than the fixed 2026-01-01 stamp)" sh -c "[ \$(stat -c %Y '$M/system/priv-app/SmartManagerCN/SmartManagerCN.apk') -gt 1767312000 ]"
rc=$(PM_CACHE_ROOT="$T/nonexistent" install_sim I); check "no cache dir at all: installs fine" [ "$rc" = 0 ]

echo "== J. update.json generator (root-manager updater) and module.prop"
UJ="$T/update.json"
sh "$REPO/tools/make_update_json.sh" "$ZIP" "$UJ" >/dev/null 2>&1; rc=$?
check "generator succeeds on the built ZIP" [ "$rc" = 0 ]
check "update.json is valid JSON with exactly the 4 standard keys" python3 -c "import json,sys; d=json.load(open('$UJ')); assert sorted(d)==['changelog','version','versionCode','zipUrl'], sorted(d)"
check "versionCode is an integer equal to module.prop" python3 -c "
import json,re; d=json.load(open('$UJ')); c=int(re.search(r'^versionCode=(\d+)',open('$REPO/module/module.prop').read(),re.M).group(1)); assert isinstance(d['versionCode'],int) and d['versionCode']==c"
check "zipUrl points at the release asset named like the ZIP" python3 -c "
import json,os; d=json.load(open('$UJ')); assert d['zipUrl'].startswith('https://github.com/toastinitiatives/smartmanager-cn/releases/download/v') and d['zipUrl'].endswith('/'+os.path.basename('$ZIP'))"
check "changelog and updateJson URLs use raw.githubusercontent.com" sh -c "grep -q 'raw.githubusercontent.com/toastinitiatives/smartmanager-cn/main/CHANGELOG.md' '$UJ' && grep -q '^updateJson=https://raw.githubusercontent.com/toastinitiatives/smartmanager-cn/main/update.json\$' '$REPO/module/module.prop'"
mkdir -p "$T/J" && printf 'id=x\nversion=9.9.9\nversionCode=99\n' > "$T/J/module.prop" && ( cd "$T/J" && zip -q -X bad.zip module.prop )
sh "$REPO/tools/make_update_json.sh" "$T/J/bad.zip" "$T/J/out.json" >/dev/null 2>&1; rc=$?
check "generator refuses a ZIP whose version differs from module.prop" sh -c "[ $rc != 0 ] && [ ! -e '$T/J/out.json' ]"
sh "$REPO/tools/make_update_json.sh" "$T/J/missing.zip" "$T/J/out2.json" >/dev/null 2>&1; rc=$?
check "generator refuses a missing ZIP" [ "$rc" != 0 ]
check "banner.png referenced by module.prop is a 1280x640 PNG in the ZIP" sh -c "unzip -p '$ZIP' banner.png | python3 -c \"import sys,io; from PIL import Image; im=Image.open(io.BytesIO(sys.stdin.buffer.read())); assert im.format=='PNG' and im.size==(1280,640)\""
check "update.json is NOT inside the ZIP" sh -c "! unzip -Z1 '$ZIP' | grep -q '^update.json\$'"

echo "== F. reproducible build"
R2="$T/rebuild"; sh "$REPO/tools/build.sh" "$PAYLOAD_ZIP" "$FIREWALL_APK" "$R2" >/dev/null 2>&1
check "second build byte-identical" cmp -s "$ZIP" "$R2/$(basename "$ZIP")"

echo; echo "RESULT: $PASS passed, $FAILS failed"
[ "$FAILS" = 0 ]
