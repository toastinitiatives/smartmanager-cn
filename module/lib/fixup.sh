#!/system/bin/sh
# Runtime repairs of PackageManager state that lives in /data and therefore survives module updates.
# Sourced by customize.sh (install), service.sh (every boot) and live_apply.sh. Needs: pm, dumpsys.

SM=com.samsung.android.sm_cn
SEC_ACT=com.samsung.android.sm.security.ui.SecurityActivity

fx_registered() { pm path "${1:-$SM}" 2>/dev/null | grep -q '^package:'; }

# fx_wait_registered [seconds] : wait until PackageManager knows Smart Manager CN
fx_wait_registered() {
  _i=0
  while :; do
    fx_registered && return 0
    [ "$_i" -ge "${1:-120}" ] && return 1
    sleep 2; _i=$((_i + 2))
  done
}

# true when Android lists SecurityActivity among the package's disabled components
fx_sec_disabled() {
  dumpsys package "$SM" 2>/dev/null | sed -n '/disabledComponents:/,/enabledComponents:/p' | grep -q 'SecurityActivity'
}

# fx_enable_security_if_disabled : prints one line when it acts.
# Return 0 = nothing to do or fixed, 1 = tried and failed, 2 = Smart Manager CN not registered (yet).
# "App protection" does nothing while this component is disabled (Android answers
# START_INTENT_NOT_RESOLVED for ACTION_SECURITY and the app swallows the error).
fx_enable_security_if_disabled() {
  fx_registered "$SM" || return 2
  fx_sec_disabled || return 0
  _out=$(pm enable --user 0 "$SM/$SEC_ACT" 2>&1)
  case "$_out" in
    *'new state: enabled'*) echo "SecurityActivity was disabled and has been re-enabled"; return 0 ;;
  esac
  echo "could not re-enable SecurityActivity: $_out"
  return 1
}

# fx_is_system_app PKG : true when the package carries the SYSTEM flag (firmware app or update of one)
fx_is_system_app() {
  dumpsys package "$1" 2>/dev/null | grep -E '^ *flags=\[' | grep -q 'SYSTEM'
}

# fx_is_disabled PKG : true when the package is disabled for the user
fx_is_disabled() {
  pm list packages -d 2>/dev/null | grep -qx "package:$1"
}
