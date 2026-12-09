# Samsung Smart Manager CN for One UI 9

📌 **Module:** Samsung Smart Manager CN v1.1  
👤 **Author:** `@YOUR_GITHUB_USERNAME` (replace this placeholder before publishing)  
📱 **Tested On:** Samsung Galaxy S25 Ultra (SM-S938B) | One UI 9 | Android version not independently confirmed  
⚙️ **Requirements:** Magisk or KernelSU with module support  
🤖 **AI Usage:** AI was used to help write/review the installer and uninstaller scripts and prepare the documentation. The APKs, permission XMLs, and ODEX/VDEX files are supplied firmware files, not AI-generated.  
ℹ️ **Description:** Systemlessly installs the Chinese (CHC) Samsung Smart Manager package set, including SmartManager CN, DeviceSecurity CN, AppLock, Firewall, related permission XML files, and supplied ARM64 ODEX/VDEX artifacts. It also applies the Smart Manager package-name settings through a systemless `floating_feature.xml` overlay.  
⚠️ **Known Issues:** One test report described severe lag followed by a reboot after the first boot; the device subsequently started working after another reboot. The cause has not been identified. Compatibility with other devices, firmware builds, CSCs, and Android versions is unverified.  
⬇️ **Download / Source:** Add your GitHub Releases URL here. The flashable ZIP contains the installer scripts and firmware payload; keep the source files and documentation in this repository.

## Features

- Installs four application payload directories from the supplied CHC firmware package:
  - `system/app/AppLock`
  - `system/app/SmartManager_v6_DeviceSecurity_CN`
  - `system/priv-app/Firewall`
  - `system/priv-app/SmartManagerCN`
- Includes five permission XML files from the supplied firmware package.
- Retains the supplied ARM64 ODEX/VDEX files for Firewall and SmartManager CN.
- Adds systemless `.replace` markers for the legacy paths masked by the original recovery installer.
- Creates a modified `floating_feature.xml` inside the module overlay.
- Keeps the original firmware files on the underlying system partition.

## Backup and uninstall behavior

This module is designed to be systemless. During installation, `customize.sh` copies the current `/system/etc/floating_feature.xml` into the module's `backup/` directory and prepares the modified overlay copy.

The module does **not** delete or overwrite the underlying firmware apps or permission files. Disabling or uninstalling the module removes its overlay, allowing the original firmware files to become visible again. The backup copy is retained inside the module while it remains installed, but uninstall does not need to copy files back to `/system`.

## Installation

1. Make sure you have a working way to disable or remove a module if Android fails to boot.
2. Install the ZIP from the Magisk or KernelSU app. The installer checks for boot-mode installation and required payload files.
3. Reboot and allow Android time to complete package scanning and any ART work.
4. If the device becomes unstable, disable the module from the manager or remove it using a supported recovery/ADB method.

Do not flash this ZIP from custom recovery; the installer explicitly requires installation from the manager app's boot mode.

## Compatibility and limitations

- Intended for Samsung firmware with a compatible One UI 9 / CHC Smart Manager package environment.
- Tested evidence is limited to the device and software combination listed above.
- CHC framework or service dependencies may be missing on non-CHC firmware.
- ODEX/VDEX artifacts are firmware-build-specific. If they do not match the target firmware, they may cause package/ART issues. The current ZIP preserves them exactly as supplied; it does not validate runtime compatibility.
- This is not a universal Samsung Smart Manager port.

## Repository source

The shell installer and uninstaller are included in the module ZIP as `customize.sh` and `uninstall.sh`; `module.prop` describes the module. The `system/` directory contains firmware-derived binary payloads and XML files.

The APKs and precompiled ODEX/VDEX files are not source code and cannot be rebuilt from this repository. They were extracted from the CHC firmware package supplied for this project. Do not claim that those proprietary binaries are independently reproducible from source.

## Credits and provenance

- CHC firmware payload: supplied by the project maintainer.
- Original recovery installer logic: adapted from the legacy TWRP installer supplied for this project.
- Installer conversion and documentation: AI-assisted.

## Disclaimer

Use at your own risk. Make a full backup before installing. Samsung firmware components may depend on exact firmware versions, CSC configuration, signatures, framework APIs, and privileged permission declarations. No guarantee is made for devices or firmware builds that have not been tested.
