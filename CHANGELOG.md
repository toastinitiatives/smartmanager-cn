# Changelog

## v1.1

- Converted the recovery-based installation approach into a systemless Magisk/KernelSU module.
- Uses the four application payload directories present in the supplied CHC `system.zip`.
- Includes the five supplied permission XML files.
- Preserves the supplied ARM64 ODEX/VDEX artifacts for Firewall and SmartManager CN.
- Adds `.replace` markers for the legacy app paths listed in the original TWRP installer.
- Backs up the pre-module `floating_feature.xml` into the module's `backup/` directory before preparing the overlay.
- Uses overlay removal for rollback; does not copy files back to or modify the underlying `/system` partition.

### Known testing observation

A test device experienced severe lag and then rebooted after the first boot with the module enabled. After a subsequent reboot, the user reported that it had started working. The cause was not established and this should remain documented as an unresolved observation, not a confirmed fixed bug.
