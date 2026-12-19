#!/system/bin/sh
# Runs when the module is removed. The module never touched /system, so there is nothing to
# restore; this only deletes the optional debug logs it may have created.
rm -rf /data/adb/smartmanager_cn
exit 0
