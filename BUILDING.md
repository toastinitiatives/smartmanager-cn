# Building from the repository

## Requirements

- A Linux, macOS, or Windows environment with a ZIP utility.
- The complete module source tree, including `module.prop`, `customize.sh`, `uninstall.sh`, `system/`, and `backup/`.
- The firmware-derived payload files already included in the source tree.

No external download is required to assemble the module if the complete payload is present in the repository.

## Expected source tree

```text
SmartManager_CN/
├── module.prop
├── customize.sh
├── uninstall.sh
├── system/
│   ├── app/
│   ├── etc/permissions/
│   └── priv-app/
└── backup/
    └── README.txt
```

The `system/` tree must contain all APK, XML, ODEX, VDEX, and `.replace` files from the released module. Preserve their relative paths.

## Build

Run from the directory containing `module.prop`:

```sh
zip -r9 ../SmartManager_CN_OneUI9_v1.1.zip . \
  -x '*.git*' '*.DS_Store' 'README.md' 'BUILDING.md' 'CHANGELOG.md' 'TESTING.md'
```

The ZIP root must contain `module.prop`, `customize.sh`, `uninstall.sh`, `system/`, and `backup/` directly. Do not place the module contents inside an extra enclosing directory.

## Validate the archive

```sh
unzip -t ../SmartManager_CN_OneUI9_v1.1.zip
unzip -l ../SmartManager_CN_OneUI9_v1.1.zip
```

Check that the required files exist:

```sh
unzip -l ../SmartManager_CN_OneUI9_v1.1.zip | grep -E \
'module.prop|customize.sh|uninstall.sh|SmartManagerCN.apk|Firewall.apk|AppLock.apk|SmartManager_v6_DeviceSecurity_CN.apk'
```

## Important binary provenance note

This build process packages the supplied APK, XML, ODEX, and VDEX files; it does not compile those Samsung components. They are firmware-derived binary artifacts. The shell scripts are inspectable source, but the proprietary firmware binaries are not independently buildable from this repository.
