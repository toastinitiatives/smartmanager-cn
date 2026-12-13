# Building

Requirements: POSIX shell, `unzip`, `zip`, `sha256sum`, `find`, `sort`, `sed`.

Inputs:

1. This repository.
2. The firmware payload archive `system.zip` (CHC firmware files; Samsung proprietary, not in this repository).
   `payload.sha256` lists the ten files that are used and their expected SHA-256. The build stops if any differs.

```
sh tools/build.sh /path/to/system.zip dist
sh tools/verify.sh dist/SmartManager_CN_OneUI9_v1.2.0.zip
```

Output: `dist/SmartManager_CN_OneUI9_v<version>.zip` and a `.sha256` file.

Properties of the build:

- Deterministic: fixed timestamps, sorted file order, no extra attributes. Two builds give identical bytes (tested).
- Only the files listed in `payload.sha256` are taken from `system.zip`. `Firewall/*` is never copied.
- The build fails if the staged tree contains `.replace`, `.remove`, a `backup` directory, a Firewall directory or any empty directory.
- `priv-app/Firewall` and `system/etc/floating_feature.xml` do not exist in the ZIP; the installer creates them on the device.

Bumping the version: edit `module/module.prop` (`version`, `versionCode`) and `CHANGELOG.md`.
