# Changelog

## 1.5.1
- Fix (hypothesis, see README troubleshooting): a stale PackageManager parse cache could shadow the shipped APK, because the reproducible ZIP stamps every file with a fixed 2026-01-01 date and Android treats an APK older than its cache entry as unchanged. The installer now refreshes the modification time of all shipped files and removes the saved cache entries of this module's app directories (`lib/pm_cache.sh`).
- `live_apply.sh`: new `clear-cache` command; `status` compares PackageManager's `versionName` with the shipped one and checks that the mounted APK is identical to the module's.
- Tests extended (80 checks).

## 1.5.0
- The module is now documented and behaves as universal for Samsung One UI 9 devices: the "not the target device" warning is gone; the model is printed as information only.
- Stock apps are found through PackageManager (`pm path`, list in `packages.list`) instead of fixed directory names, so unusual directory names on other models are handled. Packages outside `/system/app` / `/system/priv-app` are reported, not hidden. `conflicts.list` stays as a fallback.
- `live_apply.sh status` reports stock Smart Manager / DeviceSecurity packages that are still active.
- Tests extended (69 checks), including package discovery and any-model install.

## 1.4.0
- Added a hidden-API allowlist entry (`system/etc/sysconfig/...`) for the patched Firewall, which no longer has Samsung's platform certificate.
- Added `live_apply.sh` for temporary-root setups without reboot: `status`, `compile` (ART), `restart --yes` (framework restart so PackageManager scans the module).
- Installer prints a note for no-reboot setups; the allowlist file is part of the required payload.
- Tests extended (57 checks); `verify.sh` checks the allowlist.

## 1.3.0
- Firewall is now included: the author's patched `Firewall.apk` (same package and version as the original, re-signed with a different certificate). No ODEX/VDEX is shipped for it; the original ones belong to the unpatched dex files.
- Installer requires `Firewall.apk` and aborts if the Firewall package contains `oat/`.
- Build takes the patched APK as a second input and verifies it against `firewall.sha256`.
- Tests extended (47 checks).

## 1.2.0
- Removed all backup functionality (no `backup/`, no copy of `floating_feature.xml`, no restore logic).
- Removed every `.replace` marker and the marker-only directories. Stock conflicts are now hidden with install-time whiteouts (character device 0:0), driven by `conflicts.list`.
- Old and new payloads are no longer merged: stock children not provided by the module are hidden individually.
- Firewall: payload (APK, ODEX, VDEX) removed; `priv-app/Firewall` is created empty. Firewall permission XMLs kept for the patched APK.
- Added `META-INF` (Magisk `module_installer.sh`, `#MAGISK`) so the ZIP is a standard module installer.
- Added SELinux labels via `set_perm_recursive ... u:object_r:system_file:s0`.
- Added device, ABI and API checks (AppLock needs API 37).
- `floating_feature.xml` generation moved to a shared, atomic, validated routine; regenerated at boot when the stock file is visible.
- Added optional debug logging (`service.sh`), `collect_logs.sh`, and `uninstall.sh` cleanup of those logs only.
- Added reproducible build, verification script, simulation tests and documentation.

## 1.1
- Previous module (audited in `docs/AUDIT_PREVIOUS_MODULE.md`).
