# Testing

## Done (host simulation, `tests/run_tests.sh`, 121 checks)

Run with busybox `ash` on a Linux host. The real `customize.sh`, `post-fs-data.sh` and
`lib/floating_feature.sh` were executed against a **synthetic** firmware tree and a
**synthetic** `floating_feature.xml` (not Samsung's real file).

- Whiteouts are created for stock conflicts; shipped files are not whited out; unrelated stock apps are untouched.
- The stock tree is byte-for-byte unchanged by the installer.
- `floating_feature.xml`: three tags set/inserted, idempotent, self-closing form handled, malformed or empty input rejected with the previous file kept, no temp files left.
- Failure paths abort: API 36, non-Samsung, non-arm64, missing payload file, missing stock `floating_feature.xml`, missing `Firewall.apk`, Firewall package containing `oat/`.
- Firewall: the shipped APK is not hidden, stale stock children (`oat/`) are. A wrong APK is rejected by the build (hash).
- Boot script: generates when stock is visible, leaves files alone under an active overlay, always exits 0.
- Static: `shellcheck`, `dash -n`, `busybox sh -n`, `xmllint` on the permission XMLs, ZIP integrity, SHA-256 of payload, no `.replace`/`.remove`/backup, Firewall holds only `Firewall.apk`, no empty dirs.
- Package discovery with a stubbed `pm`: stock apps in unusual directories hidden, `/data/app` and other-partition paths warned about and left alone, re-install over a mounted module keeps shipped files and hides stale ones, any Samsung model installs.
- Boot/installer repair: SecurityActivity re-enabled exactly once when disabled, no state change when already enabled, rc 2 when the package is unregistered; `service.sh` repairs without the debug flag, returns immediately and creates no log directory; `restart --yes` starts the background repair; installer re-enables on re-install and tells user apps from system-app updates; `disable-stock` touches only user-installed copies.
- Hiding stock apps found in `/product` and `/system_ext` (module path `system/<partition>/...`), `/data/app` update explanation, `live_apply.sh stock` for each location class.
- `live_apply.sh security` / `enable-security` with stubbed `cmd`/`pm`/`dumpsys`: resolves, disabled-component and stale-data verdicts, unregistered package, exactly one `pm enable` on SecurityActivity, unconfirmed state reported as failure.
- `update.json` generator: valid JSON with the 4 standard keys, integer `versionCode` equal to `module.prop`, release-asset URL shape, refusal of a mismatching or missing ZIP; banner is a 1280x640 PNG inside the ZIP; `update.json` itself is not shipped in the ZIP.
- Package cache: only this module's entries are removed (others untouched), shipped files get a fresh mtime, a missing cache directory is fine; `live_apply.sh clear-cache` and the version/APK-identity checks in `status`.
- `live_apply.sh` with stubbed `pm`/`cmd`/`setprop`: status verdicts, compile success/failure reporting, restart refused without `--yes` or without a mount.
- Reproducible build: two builds identical.

## NOT done

- Whether a real root manager (Magisk, KernelSU, KernelSU Next, APatch) fetches this `update.json`, shows the update and downloads the asset. The format follows the documented fields, but no manager was run here.
- Whether a given manager draws `banner.png`.

- Nothing was run on a phone: no real Magisk, KernelSU, APatch, Hybrid Mount or NoMount, no real `/system`, no boot.
- Whether Samsung's PackageManager accepts the apps in this layout, whether ODEX is used, whether Smart Manager works.
- Whether NoMount honours 0:0 whiteout nodes (its documentation names only `.replace` / `.remove`).

## On-device checklist (please run and report)

Before rebooting: `adb shell su -c 'mkdir -p /data/adb/smartmanager_cn && touch /data/adb/smartmanager_cn/debug'`

After the first boot:

```
adb shell su -c 'find /data/adb/modules/smartmanager_cn_oneui9 -name .replace'     # expect: nothing
adb shell su -c 'find /data/adb/modules/smartmanager_cn_oneui9/system -type c'    # whiteouts created
adb shell pm path com.samsung.android.sm_cn com.samsung.android.sm.devicesecurity.tcm com.samsung.android.applock
adb shell pm path com.samsung.android.lool                                          # expect: not found (stock hidden)
adb shell getprop ro.boot.verifiedbootstate
adb shell su -c 'grep -E "SMARTMANAGER_CONFIG|DEVICEMONITOR|NAL_PRELOAD" /system/etc/floating_feature.xml'
adb shell dumpsys package dexopt | grep -A4 sm_cn                                   # is the bundled ODEX used?
```

Patched Firewall:

```
adb shell pm path com.sec.android.app.firewall
adb shell dumpsys package com.sec.android.app.firewall | grep -E "versionCode|codePath|flags=|signatures|Packages:"
adb shell su -c 'logcat -d | grep -i -E "firewall.*(signature|INSTALL_FAILED|Skipping|FATAL)"'
```
Then open Firewall settings (where the original crashed), and try call/SMS blocking.
If the package is missing or the log mentions a signature mismatch, send `collect_logs.sh` output.

No-reboot (temporary root) flow: see README. Useful evidence to send if Firewall still fails:

```
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh status'
adb shell su -c 'logcat -d' | grep -i -E "firewall|NoSuchMethodError|linking: denied|FATAL"
```

NoMount users: also run `nm rule list` and confirm the hidden stock paths appear as whiteouts.
If they do not, send the output; the fallback would be NoMount's documented `.remove` marker,
which is a deliberate deviation from the "no markers" rule and needs your decision.

Then `collect_logs.sh` (see README) and send the archive.
