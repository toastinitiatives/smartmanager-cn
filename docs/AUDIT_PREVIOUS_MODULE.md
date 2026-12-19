# Audit of the previous module (`SmartManager_CN_OneUI9_Magisk_KernelSU.zip`, v1.1 / code 2)

All items were read from the supplied ZIP. "Impact" says whether the effect was observed or is only possible.

| # | Defect | Evidence | Fix in v1.2.0 |
|---|---|---|---|
| 1 | Backup feature: copies `floating_feature.xml` to `backup/`, ships `backup/README.txt` | `customize.sh`, zip listing | Removed entirely |
| 2 | Eight `.replace` markers, six of them on directories that contain nothing else (`SmartManager_v6_DeviceSecurity`, `SAppLock`, `SmartManager_v5`, three `..._CN`/DeviceSecurity dirs) | zip listing | Character-device whiteouts created at install (see README "How stock apps are hidden") |
| 3 | `.replace` on directories the module also fills (`AppLock`, `SmartManager_v6_DeviceSecurity_CN`, `Firewall`, `SmartManagerCN`) | zip listing | Stock children the module does not provide are hidden individually, so old and new payloads are never merged |
| 4 | Ships the crashing `Firewall.apk` plus its ODEX/VDEX; installer aborts if they are missing | `customize.sh` `required_files` | Firewall payload removed; folder created empty; installer checks it is empty |
| 5 | No `META-INF/com/google/android/update-binary` / `updater-script` | zip listing | Standard Magisk `module_installer.sh` added. Without it some root-manager versions cannot flash the zip (impact not observed; you did get it installed) |
| 6 | Permissions set with `chmod`/`chown` only; no `set_perm_recursive`, no SELinux label | `customize.sh` | `set_perm_recursive ... u:object_r:system_file:s0` on `system/` |
| 7 | `floating_feature.xml` copied once at install. After an OTA the copy is stale firmware data | design | `post-fs-data.sh` regenerates it from the visible stock file (when it is visible), and warns when it cannot |
| 8 | A second install (update) would copy the *already patched* overlay as the "stock" source | design | Install and boot scripts detect an already patched file |
| 9 | No device, ABI or API checks. AppLock requires API 37 | AppLock manifest `minSdk=37` | Aborts on non-Samsung, non-arm64, API < 37; warns on other models |
| 10 | Installer messages claimed "Four new application directories verified" while Firewall was included and the ODEX files were never checked against APKs | `customize.sh` | Messages describe what is actually done |
| 11 | `module.prop` description advertised Firewall | `module.prop` | Updated |
| 12 | `uninstall.sh` was an empty stub | `uninstall.sh` | Removes only the optional debug logs |
| 13 | No logging, no collection command | zip listing | Optional logging and `collect_logs.sh` |

Not verifiable from the supplied files: the stock directory names on your firmware. The list in
`conflicts.list` is inherited from the old `.replace` set. The original TWRP installer
(`android(1).zip`) was not supplied, so its removal list, its exact `floating_feature.xml`
edits and the old-vs-new file listings were not compared. `SmartManager_CN_Logging_Patch.zip`
was not supplied either.
