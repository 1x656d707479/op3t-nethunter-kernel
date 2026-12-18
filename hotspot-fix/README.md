# OP3/3T LineageOS 22.2 — Wi-Fi hotspot / USB-tethering fix (Magisk module)

> **Read this first.** This was written and done through Claude (an AI assistant); I do not plan to actively maintain it and made it mainly for myself. Use at your own risk, no support, no guarantees.


This branch (`hotspot-fix`) carries a small Magisk module that fixes the
LineageOS 22.2 hotspot/tethering hang on the OnePlus 3/3T. The hang is a
**ROM-side** HAL version mismatch, not a kernel bug — see `docs/hotspot.md` on
the `main` branch for the full root-cause analysis.

## What it does
It sets `Settings.Global.tether_offload_disabled = 1` on every boot, so the
Tethering module never looks up the broken `tetheroffload.control` HIDL HAL
(declared `@1.0` in the vendor manifest while `ipacm` only provides `@1.1`),
which is what blocks the Tethering thread forever. Forwarding falls back to
in-kernel NAT (iptables). It changes **nothing** on `/system` or `/vendor`.

This fixes the hotspot **and** USB/Bluetooth tethering, which share the same
code path (relevant for NetHunter over USB).

## Build the zip
```
cd hotspot-fix
zip -r9 ../op3-hotspot-fix.zip module.prop customize.sh service.sh uninstall.sh META-INF
```

## Install
- Magisk app → Modules → Install from storage → pick the zip → reboot, or
- `su -c 'magisk --install-module /sdcard/op3-hotspot-fix.zip'` → reboot.

Or skip the module entirely and just run (no root needed):
```
adb shell settings put global tether_offload_disabled 1
adb reboot
```

## Verify
```
adb shell settings get global tether_offload_disabled   # -> 1
adb shell dumpsys tethering | grep -i offload           # -> Offload disabled
```
Turn the hotspot on from Quick Settings; a second device should get an IP and
internet. No black screen / no Settings crash.

## Rollback
```
adb shell settings delete global tether_offload_disabled ; adb reboot
```
or remove the module in the Magisk app. Harmless to leave enabled. Once a ROM
build ships `@1.1::IOffloadControl` in its vendor manifest, the workaround is no
longer needed.

## Files
- `module.prop` — module metadata.
- `customize.sh` — applies the setting at install time when installed from the app.
- `service.sh` — late_start service: waits for boot, ensures the setting is 1.
- `uninstall.sh` — best-effort restore of the AOSP default on removal.
- `META-INF/com/google/android/{update-binary,updater-script}` — standard
  Magisk module installer (v20.4+).
