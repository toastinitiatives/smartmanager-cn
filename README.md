![Smart Manager CN banner](module/banner.png)

# Samsung Smart Manager CN for One UI 9

| | |
|---|---|
| Module | Samsung Smart Manager CN (One UI 9), id `smartmanager_cn_oneui9` |
| Version | 1.7.0 (versionCode 11) |
| Author | `MR.Moslem` |
| Target devices | Samsung devices running One UI 9 (Android API 37+). Developed and tested on the Galaxy S25 Ultra (SM-S938B); other models are intended to work but are not verified |
| One UI / Android | One UI 9, API level 37 (from the device report in the supplied logs). Android version string and firmware build **not independently confirmed** |
| Requirements | Magisk, or KernelSU/APatch with a mount metamodule (Hybrid Mount or NoMount). See below |
| Tested | v1.1 and v1.4.0 were tested on a device by the author (author's report, S25 Ultra). A user reported that v1.4.0 did **not** work on an SM-A366B (KernelSU + NoMount); cause not yet known, see Known issues. v1.5.0 to v1.7.0 changes are verified by host simulation only, see [TESTING.md](TESTING.md) |
| AI usage | AI (Claude, by Anthropic) was used to help write and review the installer and uninstaller scripts, the tests and the documentation, and to analyse the supplied logs and APK manifests. It had no device access. The APKs, permission XMLs and ODEX/VDEX files are supplied firmware files, not AI-generated. The Firewall APK is a separate patched build supplied by the author |
| Description | Systemlessly installs the Chinese (CHC) Samsung Smart Manager package set (SmartManager CN, DeviceSecurity CN, AppLock, patched Firewall), the related permission XMLs and the supplied ARM64 ODEX/VDEX for SmartManager CN. It applies the Smart Manager package-name settings through a systemless `floating_feature.xml` overlay |
| Download / Source | Releases: https://github.com/toastinitiatives/smartmanager-cn/releases. Source: https://github.com/toastinitiatives/smartmanager-cn |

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
4. Reboot. With a temporary root that cannot reboot, see "Temporary root / no reboot" below.

## Updates

The module declares an update feed (`updateJson` in `module.prop`, pointing at `update.json` on this repository's `main` branch).
Magisk, KernelSU and APatch managers read it, show an **Update** button on the module card when a newer `versionCode` exists, download the
ZIP from this repository's GitHub Releases and flash it. Notes:

- It is a notification plus a one-tap download in the manager, not a silent background installer: nothing downloads or runs code without you tapping it.
  This is deliberate, because a module runs as root.
- Versions older than 1.6.0 have no update feed. Install 1.6.0 once by hand; later versions are offered automatically.
- An update still needs a reboot (or `live_apply.sh restart --yes` with temporary root), and it resets the Firewall folder to the shipped patched build.
- How often a manager checks is decided by the manager (typically when you open its Modules tab).
- The module banner (`banner.png`) is shown by managers that support it (KernelSU Next, MMRL); other managers ignore it.

Release steps for the maintainer: [RELEASING.md](RELEASING.md).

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

## Other Samsung models and firmware

The module is meant for any Samsung device on One UI 9. The installer only refuses non-Samsung, non-arm64 devices and Android API below 37
(AppLock needs API 37); it prints the model for information and does not block other models.

Directory names of the stock apps differ between models, so since 1.5.0 the installer asks PackageManager (`pm path`) where the stock
Smart Manager, DeviceSecurity, AppLock and Firewall packages live and hides exactly those directories (`packages.list`).
Every package it looks up is printed in the installer output. If a stock package sits outside `/system/app` or `/system/priv-app`
(for example in `/product`), the installer says so and does **not** hide it.

What no module can change: the CHC apps were built for a specific Samsung framework. If a model's firmware lacks a Samsung API they call,
the app can still crash. A set of logs from a Galaxy S22 (Android 16, user-installed APK) showed that kind of failure: see
[docs/CRASH_ANALYSIS.md](docs/CRASH_ANALYSIS.md).

## Troubleshooting: app crashes at start with `ClassNotFoundException` / PackageManager shows an old version

Seen on an SM-A366B: `sm_cn` crashed at start (`Unable to get provider ...DiagMonProvider`, `ClassNotFoundException`) while PackageManager reported
version 18.0.00.7, although this module ships 18.0.01.5 (which neither declares nor contains that class). Android reuses a saved parse of a system app
when the APK's modification time is older than the saved entry, so a stale record of a different version at the same path can shadow the new APK.
Since 1.5.1 the installer refreshes the modification times of the shipped files and removes the saved entries of this module's app directories.
If you already installed an older version of this module, or any other Smart Manager build, on the same device:

```
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh status'       # compare "PackageManager versionName" with the shipped one
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh clear-cache'
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh restart --yes'   # or simply reboot
```

This is a hypothesis that fits the log; it is not proven. If `status` shows the versionName matches and the mounted APK is identical to the module's, the cause is elsewhere.

## "App protection" does not open (fixed automatically since 1.7.0)

On an S25 Ultra the tap on "App protection" did nothing and nothing crashed: Smart Manager CN starts `com.samsung.android.sm.ACTION_SECURITY`, Android answered
`result code=-91` ("No Activity found") because `SecurityActivity` was marked **disabled** in PackageManager's saved state (which lives in `/data` and survives module updates),
and the app only logs that error. The APK itself declares the activity as enabled, and the app's own code never disables it. Why it was disabled is unknown.
Confirmed by the author on that phone: re-enabling the component made "App protection" open.

Since 1.7.0 no command is needed: the installer re-enables the component when the package is already registered (updates), and `service.sh` checks it at **every boot**
(in the background, after boot completes; it changes nothing when the component is already enabled). With temporary root and no reboot, `live_apply.sh restart --yes` starts the same repair
by itself once Android is back. The manual commands remain for diagnosis:

```
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh security'          # diagnose
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh fixup'             # run the repair now
```

If `security` says the action resolves and the tap still does nothing, send: `adb logcat -d | grep -E 'ACTION_SECURITY|SmIntentLauncher|ActivityNotFound|FATAL'`.
If it says the activity is not disabled yet does not resolve, the cause is stale PackageManager data: `live_apply.sh clear-cache`, then reboot or `restart --yes`.
The repair only touches that one component. Do not blanket-enable every disabled component of the package: Smart Manager disables some on purpose (for example the fast-wireless-charging screen).

## Troubleshooting: Settings search / suggestions crash (`com.android.settings.intelligence`)

A log from an S25 Ultra shows three crashes in 25 seconds, all in Samsung's own **Settings Intelligence** app (not in any APK of this module):
`NullPointerException` in `RecommendManager.needRecommendUpdate`, called from `SuggestionUI.onAppIndexingFinished`. Each one comes within milliseconds of the line
`PreIndexDataCollector: collectIndexableData() unknown Provider: com.samsung.android.lool[null]` (3 of 3; other unknown providers in the same log do not crash).

The same log shows the **stock Device Care (`com.samsung.android.lool`) still active** next to Smart Manager CN (launcher entry "Device care", `FinderActivity`).
On the author's S25 Ultra, `live_apply.sh stock` then showed that this Device Care is a **normal user app** (`/data/app/...`, version 13.8.96.0, flags without `SYSTEM`), not part of the firmware.
A module cannot hide a user-installed app: whiteouts only hide files of the system image. It therefore runs beside Smart Manager CN, and both declare the same provider names
(for example `com.samsung.android.lool.search`, `com.samsung.android.sm`, `com.samsung.android.sm.junk`); Android lets only one package own a name.
Settings looks up search data for the package `lool`, gets no provider (`null`), and Samsung's code then dereferences a null.
This is the most likely explanation; it is a hypothesis, not proven, and the null check itself is a Samsung bug that no module can patch.

To test it, switch the user-installed Device Care off (reversible; its data is kept):

```
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh stock'            # where it lives and what it is
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh disable-stock'    # pm disable-user for user-installed copies only
adb shell pm enable --user 0 com.samsung.android.lool                                          # undo
```

`disable-stock` never touches firmware apps or updates of firmware apps (those show the `SYSTEM` flag); for such an update use `cmd package uninstall-system-updates <package>`.
This is **not applied automatically**: it is unverified that it removes the crash, and anything that still calls the stock package by name stops working while it is disabled.
If it fixes the crash on your phone, tell me and I will make it the default. Since 1.6.2, stock copies inside `/system_ext`, `/product`, `/vendor` or `/odm` are hidden by the installer
(through `system/<partition>/...`; support depends on your root manager or metamodule, unverified).

## Reporting a problem on another device

Please send (as root, after the first full start with the module active):

```
adb shell getprop ro.product.model ; adb shell getprop ro.build.fingerprint
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/live_apply.sh status'
adb shell pm path com.samsung.android.lool com.samsung.android.sm.devicesecurity com.samsung.android.applock
adb shell su -c 'sh /data/adb/modules/smartmanager_cn_oneui9/collect_logs.sh'
```

plus a photo/text of the installer output (the lines starting with "- Looking up stock Smart Manager packages").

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
- Reported not working on an SM-A366B (KernelSU + NoMount, "Stock conflicts hidden: 0" in the v1.4.0 installer output). Exact symptom and logs not yet seen. Possible causes, none confirmed: no reboot/framework restart after install, a stock Smart Manager still active because its directory name was not in the fixed list (addressed in 1.5.0), or a Samsung API missing on that firmware.
- `conflicts.list` is inherited from the previous module, not from the original TWRP script (not supplied).
- The cause of the earlier "laggy, then reboot" boot is **unknown**; neither log contains that boot.
- One supplied crash log comes from a Galaxy Tab (SM-X730) and one from a Galaxy S22, not the S25 Ultra.
- After an OTA, if the overlay hides the stock `floating_feature.xml`, the generated copy may be stale; the log then warns. Disable the module, reboot once, re-enable.
- Hiding the stock Smart Manager changes what Settings and Device Care talk to. Stock apps the framework still needs could cause problems; this is the project's design, not something the preparer could test.

## Sources and licensing

- Scripts, configuration and documentation in this repository: written for this project.
- `*.apk`, `*.odex`, `*.vdex` and the five permission XMLs are **proprietary, firmware-derived inputs from Samsung CHC firmware**. The patched `Firewall.apk` is a **modified Samsung binary** supplied by the author. None of these are source code and none are stored in this repository; see [BUILDING.md](BUILDING.md), `payload.sha256` and `firewall.sha256`.
- `module/META-INF/com/google/android/update-binary` is Magisk's `module_installer.sh` (topjohnwu/Magisk, `scripts/module_installer.sh`, GPL-3.0), SHA-256 `bcf4b1d9913f3af17755569c853e0b5a75b8005f6a18eb3f86dadcc0e968c29d`.

## AI usage disclosure

The scripts, tests and documentation of this release were written with the help of an AI
assistant (Claude, by Anthropic), which also analysed the supplied logs and APK manifests.
It had no access to a device and ran no code on one. The author is responsible for the release.


