# Changelog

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
