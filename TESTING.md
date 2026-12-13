# Testing

## Done (host simulation, `tests/run_tests.sh`, 45 checks)

Run with busybox `ash` on a Linux host. The real `customize.sh`, `post-fs-data.sh` and
`lib/floating_feature.sh` were executed against a **synthetic** firmware tree and a
**synthetic** `floating_feature.xml` (not Samsung's real file).

- Whiteouts are created for stock conflicts; shipped files are not whited out; unrelated stock apps are untouched.
- The stock tree is byte-for-byte unchanged by the installer.
- `floating_feature.xml`: three tags set/inserted, idempotent, self-closing form handled, malformed or empty input rejected with the previous file kept, no temp files left.
- Failure paths abort: API 36, non-Samsung, non-arm64, missing payload file, missing stock `floating_feature.xml`.
- Boot script: generates when stock is visible, leaves files alone under an active overlay, always exits 0.
- Static: `shellcheck`, `dash -n`, `busybox sh -n`, `xmllint` on the permission XMLs, ZIP integrity, SHA-256 of payload, no `.replace`/`.remove`/backup/Firewall payload/empty dirs.
- Reproducible build: two builds identical.

## NOT done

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

NoMount users: also run `nm rule list` and confirm the hidden stock paths appear as whiteouts.
If they do not, send the output; the fallback would be NoMount's documented `.remove` marker,
which is a deliberate deviation from the "no markers" rule and needs your decision.

Then `collect_logs.sh` (see README) and send the archive.
