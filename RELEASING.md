# Releasing a new version

The in-manager updater reads `update.json` from the `main` branch. If it is published before the ZIP exists, users are offered an update
that returns 404. Always upload the ZIP first.

1. Bump `version` and `versionCode` in `module/module.prop` (the integer must increase) and add a section to `CHANGELOG.md`.
2. Build and verify:
   ```
   sh tools/build.sh /path/to/system.zip /path/to/Firewall.apk dist
   sh tools/verify.sh dist/SmartManager_CN_OneUI9_v<version>.zip
   ```
3. Create a GitHub release with tag **`v<version>`** (for example `v1.6.0`) and upload `dist/SmartManager_CN_OneUI9_v<version>.zip` under exactly that file name.
   Optionally upload the `.sha256` file as well.
4. Generate the feed and check that the asset is reachable:
   ```
   sh tools/make_update_json.sh --check dist/SmartManager_CN_OneUI9_v<version>.zip
   ```
   It refuses a ZIP whose version differs from `module/module.prop` and fails if the release asset does not answer HTTP 200.
5. Commit `update.json` to `main` (together with `module/module.prop` and `CHANGELOG.md`). Managers pick it up from there.

To pull an update, revert `update.json` to the previous version.

`update.json` has exactly four keys (`version`, `versionCode`, `zipUrl`, `changelog`). Do not add others; not every manager is documented to ignore unknown keys.
