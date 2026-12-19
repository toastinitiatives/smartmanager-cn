# Samsung Smart Manager CN for One UI 9

| | |
|---|---|
| Module | Samsung Smart Manager CN (One UI 9), id `smartmanager_cn_oneui9` |
| Version | 1.4.0 (versionCode 5) |
| Author | `MR.Moslem` |
| Target device | Samsung Galaxy S25 Ultra (SM-S938B) |
| One UI / Android | One UI 9, API level 37 (from the device report in the supplied logs). Android version string and firmware build **not independently confirmed** |
| Requirements | Magisk, or KernelSU/APatch with a mount metamodule (Hybrid Mount or NoMount). See below |
| Tested | v1.1 was tested by the author on an S25 Ultra (author's report; see Known Issues). **v1.3.0 has not been tested on a device by whoever prepared this release.** Host simulation only, see [TESTING.md](TESTING.md) |
| AI usage | AI (Claude, by Anthropic) was used to help write and review the installer and uninstaller scripts, the tests and the documentation, and to analyse the supplied logs and APK manifests. It had no device access. The APKs, permission XMLs and ODEX/VDEX files are supplied firmware files, not AI-generated. The Firewall APK is a separate patched build supplied by the author |
| Description | Systemlessly installs the Chinese (CHC) Samsung Smart Manager package set (SmartManager CN, DeviceSecurity CN, AppLock, patched Firewall), the related permission XMLs and the supplied ARM64 ODEX/VDEX for SmartManager CN. It applies the Smart Manager package-name settings through a systemless `floating_feature.xml` overlay |
| Download / Source | Releases: _(add URL)_. Source: https://github.com/toastinitiatives/smartmanager-cn |

## What it installs (all systemless)

- `system/priv-app/SmartManagerCN`: `com.samsung.android.sm_cn` 18.0.01.5, with its ARM64 ODEX/VDEX
- `system/app/SmartManager_v6_DeviceSecurity_CN`: `com.samsung.android.sm.devicesecurity.tcm` 10.0.05
- `system/app/AppLock`: `com.samsung.android.applock` 3.0.0
- `system/etc/permissions/*`: five permission XMLs from the CHC firmware (two are for Firewall)
- `system/etc/floating_feature.xml`: generated from the device's own file, three tags changed:
  Smart Manager package to `com.samsung.android.sm_cn`, Device Monitor package to
  `com.samsung.android.sm.devicesecurity.tcm`, and `..._NAL_PRELOADAPP_REGULATION` = `TRUE`
- `system/etc/sysconfig/hiddenapi-package-allowlist-com.sec.android.app.firewall.xml`: hidden-API allowlist entry for the patched Firewall (see below)
- `system/priv-app/Firewall`: `com.sec.android.app.firewall` 16.2.00.6, the author's **patched** build (no ODEX/VDEX)

## Requirements

- Root with **Magisk**, **KernelSU** or **APatch**.
- KernelSU/APatch: a mount metamodule, **Hybrid Mount** or **NoMount**. This module contains no
  mount code; the metamodule mounts it. Use Hybrid Mount's overlay or magic backend, or NoMount.
  NoMount needs kernel/LKM support (its own requirement).
- Magisk: built-in Magic Mount is used.
- arm64, Samsung, Android API 37 or newer (the installer enforces this).

## Install

1. Flash the ZIP from the root manager app (not from recovery).
2. Read the installer output: it lists every stock directory it hid.
3. Optional, **before rebooting**: enable debug logging (below).
4. Reboot.

## Firewall (patched build)

The module ships the author's patched `Firewall.apk` (SHA-256 in `firewall.sha256`). Facts checked
on the file against the original firmware APK:

- Same package (`com.sec.android.app.firewall`) and same version (16.2.00.6, code 1620006000).
- `classes*.dex`, `resources.arsc` and `AndroidManifest.xml` differ from the original.
- The requested permission list is identical (47 entries), so the shipped permission XMLs cover it as they covered the original.
- It is signed with a **different certificate** (subject "Android", `android@android.com`), not Samsung's. No `sharedUserId`.
- The original ODEX/VDEX are **not** shipped: they were built from the unpatched dex files. A missing ART cache does not stop an app from running (ART interprets and JIT-compiles the dex); it only makes the first runs slower. `live_apply.sh compile` can create one on demand.
- **Hidden APIs:** the original Firewall carries the same Samsung certificate as Smart Manager, which Android exempts from hidden-API blocking by default. The patched build does not, and Android only exempts other system apps that are listed in a sysconfig allowlist. The module therefore ships that entry for `com.sec.android.app.firewall`. Without it, calls into hidden framework APIs can fail with `NoSuchMethodError`. This is a hypothesis for why a re-signed Firewall can fail; it is not proven for your device (no log of the patched Firewall running has been seen yet).

What this means, and what is not verified: signature-level permissions may not be granted to a
non-Samsung-signed app, so call screening or blocked-number features might not work; and a
package record from the earlier Samsung-signed install could conflict with the new signature.
I did not run the app, so I cannot confirm the `SettingsFragment` crash is fixed.
Check the Firewall settings screen first (that is where the original crashed).

## Temporary root / no reboot

With a root that does not survive a reboot, the boot-time scripts (`post-fs-data.sh`, `service.sh`) never run,
and Android's PackageManager only scans `/system` when the framework starts. So after the module is mounted
live you need one framework restart before the apps exist for Android. The helper does not mount anything itself.

```
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh status'
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh restart --yes'   # restarts zygote; apps close
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh status'
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh compile'          # ART-compile Firewall
```

Limits: the restart may end your temporary root depending on how it was obtained (not testable here). After a
real reboot the module is not mounted, so the apps vanish again; the compiled files in `/data` are not usable then.
Installing the patched APK with `pm install` instead creates a normal user app: no privileged permissions and hidden
APIs blocked, so it is not a substitute.

## Not supported: other devices and firmware

The module refuses Android API below 37 and non-arm64/non-Samsung devices, and warns on other models. A set of logs from a
Galaxy S22 (Android 16) showed what happens when the CN APK is installed as a normal app instead: see
[docs/CRASH_ANALYSIS.md](docs/CRASH_ANALYSIS.md).

## How stock apps are hidden (no `.replace`)

At install, `customize.sh` compares `conflicts.list` with the real `/system`. For each stock
entry that exists it creates a **whiteout** (character device 0:0) inside the module.
If the module ships the same directory (for example `AppLock`), only the stock children the
module does not provide (such as an old `oat/`) are hidden, so the two payloads never merge.
Nothing is written to `/system`; the nodes live in the module directory and vanish with it.

Support for this mechanism, as documented by the projects themselves: Magisk's module guide
and KernelSU's module guide both describe `mknod <name> c 0 0`; Hybrid Mount lists whiteout
support for Magic Mount (and OverlayFS whiteouts are native). **NoMount documents only the
`.replace` and `.remove` markers**, not 0:0 device nodes, so whether NoMount honours them is
unverified. See TESTING.md for the check.

## Debug logging (optional, off by default)

```
adb shell su -c 'mkdir -p /data/adb/smartmanager_cn && touch /data/adb/smartmanager_cn/debug'
```
After the next boot the module records logcat (all buffers, rotating, about 8 MB per boot),
a package/ART/mount snapshot, `dmesg` and `/sys/fs/pstore` if present. It keeps the current and
the two previous boots, so a reboot loop does not erase earlier evidence. It runs in the
background and never delays boot. Turn it off by deleting the `debug` file.

Collect everything:

```
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/collect_logs.sh'
adb pull /data/local/tmp/<archive printed above>.tar.gz
```

## Remove / recover

- Remove the module in the root manager and reboot. Nothing needs restoring, since `/system` was never modified.
- Bootloop or crash: boot to safe mode, or from adb/recovery create
  `/data/adb/modules/smartmanager_cn_oneui9/disable` (Magisk and KernelSU both honour it), then reboot.
- Data of the added apps stays under `/data/data` after removal; this is normal Android behaviour.

## Known issues

- The original `Firewall.apk` crashed with a NullPointerException in `SettingsFragment` ([crash analysis](docs/CRASH_ANALYSIS.md)). The patched replacement is untested by the preparer and uses a non-Samsung signature (see Firewall above).
- `conflicts.list` is inherited from the previous module, not from the original TWRP script (not supplied).
- The cause of the earlier "laggy, then reboot" boot is **unknown**; neither log contains that boot.
- One supplied crash log comes from a Galaxy Tab (SM-X730), not the target phone.
- After an OTA, if the overlay hides the stock `floating_feature.xml`, the generated copy may be stale; the log then warns. Disable the module, reboot once, re-enable.
- Hiding the stock Smart Manager changes what Settings and Device Care talk to. Stock apps the framework still needs could cause problems; this is the project's design, not something the preparer could test.

## Sources and licensing

- Scripts, configuration and documentation in this repository: written for this project. **No licence has been chosen yet.** Add one before publishing.
- `*.apk`, `*.odex`, `*.vdex` and the five permission XMLs are **proprietary, firmware-derived inputs from Samsung CHC firmware**. The patched `Firewall.apk` is a **modified Samsung binary** supplied by the author. None of these are source code and none are stored in this repository; see [BUILDING.md](BUILDING.md), `payload.sha256` and `firewall.sha256`.
- `module/META-INF/com/google/android/update-binary` is Magisk's `module_installer.sh` (topjohnwu/Magisk, `scripts/module_installer.sh`, GPL-3.0), SHA-256 `bcf4b1d9913f3af17755569c853e0b5a75b8005f6a18eb3f86dadcc0e968c29d`.

## AI usage disclosure

The scripts, tests and documentation of this release were written with the help of an AI
assistant (Claude, by Anthropic), which also analysed the supplied logs and APK manifests.
It had no access to a device and ran no code on one. The author is responsible for the release.

## Links

- Download: _(add release URL after publishing)_
- Source: _(add repository URL after publishing)_
