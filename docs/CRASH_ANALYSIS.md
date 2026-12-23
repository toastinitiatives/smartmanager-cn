# Crash analysis

Scope: the two diagnostic archives supplied with the project. "Confirmed" means it is
visible in the log text. "Hypothesis" means it is a plausible explanation that the logs
do not prove.

## Archive 1: `09_12-23-21-03_766.zip`

| Item | Value |
|---|---|
| Device (from `device_*.txt`) | SM-S938B, `pa3q`, SDK 37 |
| Window covered | 2026-12-09 19:51:03Z to 19:51:16Z (about 13 s of runtime logcat, 23,045 lines) |
| Contains a boot? | **No.** `ensureBootCompleted booting:false` appears at 19:51:09, so the system was already running |
| Contains a reboot? | **No.** No shutdown or reboot event in the window |

### Confirmed findings

1. **Firewall crash (fatal, twice).** `com.sec.android.app.firewall`, uid 10374, at 19:51:09 and 19:51:11.
   ```
   FATAL EXCEPTION: main
   java.lang.NullPointerException: Attempt to invoke virtual method
     'void android.widget.AbsSpinner.setSelection(int, boolean)' on a null object reference
     at com.sec.android.app.firewall.ui.settings.SettingsFragment.k
     at com.sec.android.app.firewall.ui.settings.SettingsFragment.onCreatePreferences
     at androidx.preference.PreferenceFragmentCompat.onCreate
   ```
   The fragment looks up a Spinner view and the lookup returns null. This is an application
   or resource bug inside `Firewall.apk` (a layout that does not contain the expected view
   id). It is not a permission, signature or package-manager error. This matches your
   decision to patch the APK, and is why this module no longer ships the original Firewall.
2. **SmartManager CN launches an intent that nothing handles, 10 times in 1.6 s.**
   ```
   START u0 {act=com.samsung.android.sm.ACTION_SECURITY pkg=com.samsung.android.sm_cn ...} result code=-91
   Dc.SmIntentLauncher: android.content.ActivityNotFoundException: No Activity found to handle Intent
   ```
   `SecurityActivity` does exist in `SmartManagerCN.apk` (exported, declares this action), so
   the component is not resolvable on that device at that moment.
3. `Force finishing activity .../CScoreBoardActivity` (SmartManager CN) happens in the same
   millisecond as the Firewall crash. The log shows they were in the same activity task; it
   does not show that one caused the other.
4. No `avc:` denials, no dex2oat/dexopt lines, no package-manager errors in this window.

### Hypotheses (not proven)

- Finding 2: the component may be disabled at runtime, or the DeviceSecurity side it relies
  on may not be fully registered. A `dumpsys package com.samsung.android.sm_cn` taken while
  the problem is present would settle it (the debug snapshot collects this).
- The retry storm in finding 2 may contribute to UI jank. Unproven.

### What this log cannot explain

The "very laggy, then unexpected reboot, then fine" sequence is **not in this log**. It
happened at boot; this capture starts after boot. Candidate causes, none confirmed:

- First-boot dexopt of the 91 MB `SmartManagerCN.apk` if ART rejects the bundled ODEX
  (see "ODEX/VDEX" below).
- A package-manager rescan after the first boot with new system apps.

To find out, enable debug logging **before** the first reboot after installing (README).

## Archive 2: `crash-com-samsung-android-sm_cn-10_12-00-15-39_785.zip`

| Item | Value |
|---|---|
| Device (from `device_*.txt`) | **SM-X730 (`gts11wifi`)**, SDK 37. **Not the S25 Ultra** |
| App | `com.samsung.android.sm_cn` 18.0.01.5 (versionCode 1800105200) |
| Time | 2026-12-09 21:15:39Z |

### Confirmed

```
FATAL EXCEPTION: SmartManager-TaskRunner-5   (pid 7403, uid 1000)
java.lang.SecurityException: Failed to find provider
  com.samsung.android.sm.security.devicesecurityprovider for user 0;
  expected to find a valid ContentProvider for this authority
  at android.content.ContentResolver.registerContentObserver
  at com.qihoo.cleandroid.sdk.utils.a.run
```

- SmartManager CN calls `registerContentObserver` on that authority and does not catch the exception.
- Verified from the APK manifests: that authority is declared by
  `SmartManager_v6_DeviceSecurity_CN.apk` (package `com.samsung.android.sm.devicesecurity.tcm`,
  shared UID `android.uid.smds`). It is **not** declared by SmartManagerCN.

### Hypothesis

On that tablet the DeviceSecurity CN package was not installed, not enabled, or lost a
provider-authority conflict with a stock DeviceSecurity package at the time. The log does not
say which. It is consistent with the old module not hiding stock DeviceSecurity directories
reliably, but that is not proven. Because this is a different device, it should not be used
as evidence about the S25 Ultra.

## ODEX/VDEX compatibility (checked on the files, not on a device)

| Check | Result |
|---|---|
| VDEX dex checksums vs `SmartManagerCN.apk` (`classes.dex`, `classes2.dex`) | **Match** |
| ODEX compiler filter | `verify` (verification only, no AOT code) |
| ODEX OAT version | 279 |
| Boot classpath recorded in ODEX | ART apex jars plus `/system/framework/*` of the CHC build |

Unknown without the device: whether the boot-classpath checksums match the S25 Ultra's
framework. If they do not, ART silently ignores the ODEX and the app is dexopted on the device,
which costs CPU time once. Keeping the files is harmless, and was requested. Firewall's
ODEX/VDEX are deliberately not shipped.

## Permission XML review

| File | Package | Notes |
|---|---|---|
| `privapp-permissions-...sm_cn.xml` | sm_cn | Required: sm_cn lives in `priv-app` |
| `signature-permissions-...sm_cn.xml` | sm_cn | Superset of the above (adds `READ_SM_DATA`, `WRITE_SM_DATA`, ...). Root tag is `privapp-permissions`. Kept, matches firmware |
| `privapp-permissions-...applock.xml` | applock | AppLock is shipped in `/system/app`, not `priv-app`. AOSP's privapp allowlist only applies to privileged apps, so this file is probably inert. Kept for firmware parity |
| `privapp-permissions-...firewall.xml` | firewall | Kept for your patched APK |
| `signature-permissions-...firewall.xml` | firewall | Uses a `signature-permissions` root tag, which is not in AOSP's documented set. May be Samsung-specific. Kept as shipped |

Caution for the patched Firewall: if it is re-signed, it no longer holds Samsung's platform
signature, so signature-level permissions in that list may not be granted. Also, a privileged
permission requested by a `priv-app` but missing from the allowlist can fail the privapp check.

## Patched Firewall.apk (supplied after the analysis)

| Property | Original (firmware) | Patched (supplied) |
|---|---|---|
| Package / version | `com.sec.android.app.firewall` 16.2.00.6 (1620006000) | identical |
| Size | 37,864,905 bytes | 39,950,863 bytes |
| Signer | Samsung (`android.os@samsung.com`) | `android@android.com`, CN "Android" |
| Dex / resources / manifest | | `classes.dex`, `classes2.dex`, `classes3.dex`, `resources.arsc`, `AndroidManifest.xml` differ |
| Requested permissions | 47 | the same 47 |

Not verified: that the `SettingsFragment` NullPointerException is gone (the app was not run), and
how PackageManager treats the changed signature against any earlier package record.

## Report: SM-A366B (installer screenshot only)

A user installed v1.4.0 on an SM-A366B with KernelSU and NoMount. The screenshot shows a successful install, API check passed, and
`Stock conflicts hidden: 0`. No logs were supplied, so the failure itself is unknown. What the screenshot establishes: the v1.4.0 installer
found none of its fixed stock directory names on that device, which means either the stock apps use other names or are absent.
It does not show whether the stock Smart Manager was still active, or whether the framework was restarted. v1.5.0 resolves stock packages by
package name and prints each result, and `live_apply.sh status` reports leftover stock packages.

## Archive 6: `22_12-17-41-42_542.zip` (SM-S938B, 22 Dec, 28 s, 77,036 lines)

Confirmed:
- 3 fatal exceptions, all in `com.android.settings.intelligence` (pids 5783, 5989, 6502), each `RuntimeException` caused by `NullPointerException: ... Object.getClass() on a null object reference`
  at `RecommendManager.needRecommendUpdate` ← `SuggestionUI.onAppIndexingFinished` ← `SearchFragment.onAppIndexingFinished` ← `AppDatabaseIndexingManager.onAppIndexingFinished`. No Smart Manager frame is in any stack.
- Each crash is preceded within milliseconds by `PreIndexDataCollector: collectIndexableData() unknown Provider: com.samsung.android.lool[null]` (lines 10235/10240, 19528/19529, 68599/68602).
  Another unknown provider in the same log (`sbrowserx...`) is followed by no crash.
- In the same log the launcher and Settings search show `com.samsung.android.lool` / `com.samsung.android.sm.ui.FinderActivity` as the active "Device care". `com.samsung.android.sm_cn` does not appear at all in this 28 s window.
- The patched Firewall's search provider (`com.sec.android.app.firewall.settings`) is indexed normally.
- `SmartManagerCN.apk` declares providers with the same names as the stock Device Care, including `com.samsung.android.lool.search`, `com.samsung.android.sm`, `com.samsung.android.sm.junk`, `...sm.security.bridge`.

Assessment: the stock Device Care is still installed beside Smart Manager CN, and two packages cannot own the same provider name, so Settings finds no provider for `lool` (`null`) and a Samsung null-handling bug follows.
Follow-up from the author's `live_apply.sh stock` output: `com.samsung.android.lool` is at `/data/app/~~.../com.samsung.android.lool-.../base.apk`, versionName 13.8.96.0, `flags=[ HAS_CODE ALLOW_CLEAR_USER_DATA ]` with **no `SYSTEM` flag**:
a normal user-installed app, not part of the firmware and not an update of a system app. That is why no whiteout could hide it (the module found nothing to hide; the stock `com.samsung.android.sm.devicesecurity` is not registered). My 1.6.2 hint to use `uninstall-system-updates` was wrong for this case; 1.7.0 distinguishes the cases.
Still not proven: that disabling this user app removes the Settings Intelligence crash. `disable-stock` exists to test that.

## "App protection" does not open (S25 Ultra log `766`, re-read)

On that log the failing tap is visible end to end: `View.performClick` → `SmIntentLauncher` → `START u0 {act=com.samsung.android.sm.ACTION_SECURITY pkg=com.samsung.android.sm_cn (has extras)} ... result code=-91`
(`START_INTENT_NOT_RESOLVED`) → `ActivityNotFoundException` logged by the app, repeated 10 times in 1.6 s. No crash follows because the app catches it.

Static findings on `SmartManagerCN.apk` 18.0.01.5:
- Manifest declares `com.samsung.android.sm.security.ui.SecurityActivity`: `exported=true`, no `enabled` attribute (default enabled), no `permission`, filter = action `ACTION_SECURITY` + `DEFAULT`.
- The only runtime component-enable helper in the app (`d7/h.a`) is used for WorkManager internals; nothing in the app disables `SecurityActivity`.
- The same action is also used for app shortcuts and Settings-search entries (`SmApplication.onCreate`, `SettingsSearchProvider`).

Conclusion: Android's runtime state for `sm_cn` does not match the APK's manifest. Whether the cause is a disabled-component record or stale package data is **not determinable from the log**.
`live_apply.sh security` distinguishes them on the device. Not verified: that this tap is the item labelled "App protection" in your UI (the activity has no label in the manifest); it is the only security entry point the log shows.

## Archive 5: `crash-com-samsung-android-sm_cn-20_12-17-21-58_003.zip` (SM-A366B)

| Item | Value |
|---|---|
| Device | SM-A366B (`a36xq`, board `bengal`), SDK 37, arm64 |
| App | `com.samsung.android.sm_cn` **18.0.00.7** (code 1800007200), loaded from `/system/priv-app/SmartManagerCN/SmartManagerCN.apk` as uid 1000 |
| Time | 2026-12-20 10:21:58Z |

### Confirmed

```
FATAL EXCEPTION: main   (Process: com.samsung.android.sm_cn, PID 22828)
java.lang.RuntimeException: Unable to get provider com.sec.android.diagmonagent.log.provider.DiagMonProvider
  at android.app.ActivityThread.installProvider
Caused by: java.lang.ClassNotFoundException: Didn't find class "com.sec.android.diagmonagent.log.provider.DiagMonProvider"
  on path: DexPathList[[zip file "/system/priv-app/SmartManagerCN/SmartManagerCN.apk"] ...
```

- The crash happens while the process starts and installs its content providers, before any UI. The manifest the system is using declares that provider; the dex files in the APK that was opened do not contain the class.
- The APK path shows the module is mounted and the app is running as a system app on that phone, so mounting worked.
- Version 18.0.00.7 is **not** the version in this module's payload. The payload `SmartManagerCN.apk` (and the one in the old v1.1 module) is 18.0.01.5; in both, the manifest declares no `DiagMonProvider` and no dex contains the class.

### Assessment

The manifest Android is using and the APK on disk are from different builds. Two explanations fit the log; the log cannot choose between them:

1. **Stale PackageManager cache (hypothesis, fits best).** Android reuses its saved parse of an app when the APK's mtime is older than the saved entry (AOSP `PackageCacher`). A record of an earlier 18.0.00.7 at the same path would then keep supplying its manifest, while the new 18.0.01.5 file is what ART opens. The old v1.5.0 ZIP stamps every file 2026-01-01, which makes this more likely. Fixed in 1.5.1 (fresh mtimes, cache entries removed).
2. **A different APK is being served**, for example another Smart Manager CN build or module installed earlier on that phone. Then the fault is in that build (manifest declares a provider whose class is missing), not in this module.

Decisive check: `live_apply.sh status` prints PackageManager's versionName and whether the mounted APK is byte-identical to the module's APK. Matching APK plus wrong versionName means explanation 1.

## Archives 3 and 4: `crash_now_1.txt`, `crash_now__2_.txt` (sent by a third party)

| Item | Value |
|---|---|
| Device (build fingerprint in the log) | **Galaxy S22, `samsung/r0q`, S901E, Android 16** (`BP2A.250605.031.A3`). Not the S25 Ultra, not One UI 9 |
| Window | 2026-12-17 21:26 to 22:41 (`_1`: 5 minutes, 3 fatals; `_2`: 75 minutes, 18 fatals, which contains `_1`) |
| How Smart Manager was installed | `/data/app/~~.../com.samsung.android.sm_cn-.../base.apk`, i.e. a **normal user install**, not a system app and not this module. `PACKAGE_REPLACED` for it appears repeatedly, so it was re-installed several times |

### Confirmed

All 18 fatal exceptions are `NoSuchMethodError` in `com.samsung.android.sm_cn` (or its second process `com.samsung.android.sm.provider`). None involves Firewall, an ART cache or a missing odex:

| Count | Missing method | Where |
|---|---|---|
| 6 | `TelephonyManager.from(Context)` (static) | `DataUsageNetworkManager.<init>` |
| 6 | `Formatter.formatFileSize(Context, long, int)` | `FormatterWrapper.formatFileSize` |
| 4 | `SemAppRestrictionManager.canRestrictWithReason(int, String, int)` | `BgMgmtSettingsDetailFragment` |
| 2 | `IDeviceIdleController.isPowerSaveWhitelistApp(String)` | `PowerAllowListBackend.isInAllowList` |

ART's own messages for this package say, 697 times, `(domain=app, TargetSdkVersion=37) using linking: denied` for hidden framework
methods and classes (`TelephonyManager.from`, `NetworkTemplate$Builder`, `TetheringManager`, `Formatter$BytesResult`, ...).
The dex2oat compile **did run** (22:01:12), and the crashes happened anyway.

### Assessment

- Strongly indicated, not proven for the crashing process: hidden-API blocking. Three of the four missing methods
  (`TelephonyManager.from`, `Formatter.formatFileSize(Context,long,int)`, `IDeviceIdleController.*`) are hidden framework APIs rather than
  methods one would expect to be absent, and ART logs "linking: denied" for the same app. The log shows the denial from the compile step (dex2oat), not from
  the running process.
- Unknown: `SemAppRestrictionManager.canRestrictWithReason` is a Samsung API; One UI 8 (S22) may simply not have it, or it may be blocked the same way.
- A build made for API 37 on an API 36 firmware may also lack other newer Samsung APIs. The logs cannot show how many.
- Other noise in these logs (`ellipi.messenger` notifications, audio `sm6150_platform`, SQLite `no such table`) is unrelated to this module.

### What this means for the module

- These crashes come from running the CN APKs as ordinary apps on a different phone and firmware. The module installs them as system apps
  (`priv-app`, shared UID `android.uid.system`, Samsung platform certificate), and refuses API < 37, so this combination cannot occur through it.
- Nothing in the module can fix a user-installed copy. Installing it via the module on the S22 is not supported.
- **These logs do not support the idea that a missing ART cache caused the failures**: compilation happened, and the errors are linking errors.
