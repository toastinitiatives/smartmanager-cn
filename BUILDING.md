# Building

Requirements: POSIX shell, `unzip`, `zip`, `sha256sum`, `find`, `sort`, `sed`.

Inputs:

1. This repository.
2. The firmware payload archive `system.zip` (CHC firmware files; Samsung proprietary, not in this repository).
   `payload.sha256` lists the ten files that are used and their expected SHA-256. The build stops if any differs.
3. The patched `Firewall.apk` (modified Samsung binary supplied by the author, not in this repository).
   `firewall.sha256` holds its expected SHA-256. The build stops if it differs.

```
sh tools/build.sh /path/to/system.zip /path/to/Firewall.apk dist
sh tools/verify.sh dist/SmartManager_CN_OneUI9_v1.3.0.zip
sh tests/run_tests.sh        # needs busybox, root; see TESTING.md
```

Output: `dist/SmartManager_CN_OneUI9_v<version>.zip` and a `.sha256` file.

Properties of the build:

- Deterministic: fixed timestamps, sorted file order, no extra attributes. Two builds give identical bytes (tested).
- Only the files listed in `payload.sha256` are taken from `system.zip`. The original `Firewall/*` (APK, ODEX, VDEX) is never copied; the patched APK comes from the separate input.
- The build fails if the staged tree contains `.replace`, `.remove`, a `backup` directory, anything in `Firewall/` other than `Firewall.apk` (for example `oat/`), or any empty directory.
- `system/etc/floating_feature.xml` does not exist in the ZIP; the installer generates it on the device from the device's own file.

If the patched Firewall changes, update `firewall.sha256` (`sha256sum Firewall.apk`) in the same commit.

Bumping the version: edit `module/module.prop` (`version`, `versionCode`) and `CHANGELOG.md`.
