#!/system/bin/sh
# shellcheck disable=SC2034
# Shared by customize.sh (install time) and post-fs-data.sh (boot time).
# POSIX sh / busybox ash / toybox sh compatible. Sourced, never executed.

FF_STOCK="${STOCK_ROOT:-/system}/etc/floating_feature.xml"

FF_TAG_SM=SEC_FLOATING_FEATURE_SMARTMANAGER_CONFIG_PACKAGE_NAME
FF_VAL_SM=com.samsung.android.sm_cn
FF_TAG_DM=SEC_FLOATING_FEATURE_SECURITY_CONFIG_DEVICEMONITOR_PACKAGE_NAME
FF_VAL_DM=com.samsung.android.sm.devicesecurity.tcm
FF_TAG_NAL=SEC_FLOATING_FEATURE_COMMON_SUPPORT_NAL_PRELOADAPP_REGULATION
FF_VAL_NAL=TRUE

# ff_set FILE TAG VALUE : replace the value of TAG, or insert TAG before the closing element.
ff_set() {
  _f=$1; _t=$2; _v=$3
  if grep -q "<${_t}>" "$_f"; then
    sed -i "s#<${_t}>[^<]*</${_t}>#<${_t}>${_v}</${_t}>#g" "$_f"
  elif grep -q "<${_t} */>" "$_f"; then
    sed -i "s#<${_t} */>#<${_t}>${_v}</${_t}>#g" "$_f"
  else
    sed -i "s#</SecFloatingFeatureSet>#    <${_t}>${_v}</${_t}>\n</SecFloatingFeatureSet>#" "$_f"
  fi
}

# ff_is_patched FILE : true when FILE already carries the sm_cn Smart Manager package.
ff_is_patched() {
  grep -q "<${FF_TAG_SM}>${FF_VAL_SM}</${FF_TAG_SM}>" "$1" 2>/dev/null
}

# ff_generate SRC DST : write a patched copy of SRC to DST atomically.
# Returns non-zero and leaves any existing DST untouched on every failure.
ff_generate() {
  _src=$1; _dst=$2; _tmp="${_dst}.tmp.$$"
  [ -s "$_src" ] || return 1
  grep -q '</SecFloatingFeatureSet>' "$_src" || return 2
  mkdir -p "${_dst%/*}" || return 3
  cp "$_src" "$_tmp" || return 3
  if ! { ff_set "$_tmp" "$FF_TAG_SM" "$FF_VAL_SM" &&
         ff_set "$_tmp" "$FF_TAG_DM" "$FF_VAL_DM" &&
         ff_set "$_tmp" "$FF_TAG_NAL" "$FF_VAL_NAL"; }; then
    rm -f "$_tmp"; return 4
  fi
  if [ ! -s "$_tmp" ] ||
     ! grep -q "<${FF_TAG_SM}>${FF_VAL_SM}</${FF_TAG_SM}>" "$_tmp" ||
     ! grep -q "<${FF_TAG_DM}>${FF_VAL_DM}</${FF_TAG_DM}>" "$_tmp" ||
     ! grep -q "<${FF_TAG_NAL}>${FF_VAL_NAL}</${FF_TAG_NAL}>" "$_tmp" ||
     ! grep -q '</SecFloatingFeatureSet>' "$_tmp"; then
    rm -f "$_tmp"; return 5
  fi
  chmod 0644 "$_tmp" 2>/dev/null
  chcon u:object_r:system_file:s0 "$_tmp" 2>/dev/null
  mv -f "$_tmp" "$_dst" || { rm -f "$_tmp"; return 6; }
  return 0
}
