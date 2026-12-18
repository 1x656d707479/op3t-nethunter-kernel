# NetHunter USB Arsenal ("Set USB Function") on this device

This explains what the NetHunter app needs for USB-gadget attacks (HID /
DuckHunter / BadUSB), why the control may appear greyed out / unusable, and how
this kernel + the helper script make it work.

## What the app actually does (read from the app source)

Source: the public GitLab app `kalilinux/nethunter/apps/kali-nethunter-app`
(branch `main`), screen `USBArsenalFragment.java`, layout `usbarsenal.xml`, and
the shipped shell script `assets/scripts/usbarsenal`.

- The button is labelled **"Set USB Function"** in the current app (there is no
  "Set USB Config" string in `main` — that label is from an older build). The
  button has **no sysfs/property probe that disables it**; it is only disabled
  while a "set function" job is in flight and re-enabled when the job returns.
- The app's `usbarsenal` script is **ConfigFS-only** and matches this device:
  - **Guard:** it aborts only if `/config/usb_gadget` is missing **or** the
    legacy `/sys/devices/virtual/android_usb/android0/enable` node exists. The
    OP3T on LOS 22.2 is ConfigFS-only (`sys.usb.configfs=1`, controller
    `6a00000.dwc3`, no `android0`), so the guard **passes**.
  - **UDC:** it reads `getprop sys.usb.controller` (→ `6a00000.dwc3` here) and
    writes it to `/config/usb_gadget/g1/UDC` to (re)bind; `none` to detach.
  - **Config:** functions are linked into `/config/usb_gadget/g1/configs/b.1`.
  - **HID keyboard** (function `hid.0`): `protocol=1`, `subclass=1`,
    `report_length=8`, standard boot-keyboard `report_desc`. **HID mouse**
    (`hid.1`): `protocol=2`, `subclass=2`, `report_length=4`. It then requires
    `/dev/hidg0` **and** `/dev/hidg1`, `chmod 666`s them, and otherwise reverts
    to adb and exits with an error.
  - Error text on an unsupported kernel: *"You device doesn't support usb
    configfs. Make sure your kernel is using ConfigFS Composite Gadget but not
    GadgetFS."*
- The app also checks for `/init.nethunter.rc` (`is_init_exists`). If that file
  exists, it takes a legacy `setprop sys.usb.config <functions>` path instead of
  the script. On this device there is no `android_usb` back-end for that legacy
  path, so you want the **script** path — do not ship `/init.nethunter.rc`.

## Why the control looked unusable before, and the fix

Nothing in the current app greys the button from a probe, so the realistic
causes are:
1. **Running on a kernel without `CONFIG_USB_CONFIGFS_F_HID`.** Then
   `mkdir /config/usb_gadget/g1/functions/hid.0` fails, `/dev/hidg0`/`hidg1`
   never appear, and the script reverts to adb and errors — which looks like the
   feature "doesn't work". The **stock LineageOS kernel has no F_HID**. This
   NetHunter kernel (nh/nh2/**v3**) sets `CONFIG_USB_CONFIGFS_F_HID=y`, so the
   HID functions can be created. **This is the main fix.**
2. **An older app build** (the "Set USB Config" label) whose detection predates
   ConfigFS. Fix: update the NetHunter app from the NetHunter Store.
3. **A stuck in-flight job** leaving the button disabled. Fix: reopen the
   screen / restart the app.

## Reliable manual path (independent of the app)

`magisk/service.d/10-nethunter-hid.sh` sets up a boot-keyboard HID gadget
directly via ConfigFS on this device (gadget `/config/usb_gadget/g1`, UDC
`6a00000.dwc3`), giving you a working **`/dev/hidg0`** regardless of the app:

```
su -c 'sh /data/adb/service.d/10-nethunter-hid.sh attach'   # add HID + rebind UDC
# ... now /dev/hidg0 exists; send keystrokes from the chroot or with a DuckHunter payload
su -c 'sh /data/adb/service.d/10-nethunter-hid.sh detach'   # remove HID, restore
```

It adds `hid.usb0` to the **currently active** config (the one that already has
`ffs.adb`), so ADB survives. NetHunter's own script instead uses `hid.0`/`hid.1`
for keyboard+mouse; both are valid — the app path gives `/dev/hidg0`+`/dev/hidg1`,
the helper gives `/dev/hidg0`.

> If Android's USB HAL later rewrites the gadget (e.g. you switch USB mode to
> "File transfer"), the HID function is dropped; re-run `attach` or re-press
> "Set USB Function" in the app.

Prerequisites, all satisfied by this build: `CONFIG_USB_CONFIGFS_F_HID=y`,
`/config/usb_gadget/g1` present (created by init), `sys.usb.controller` set.
USB **raw-gadget** does not exist in Linux 4.4 (added in 5.0), so the
configfs/legacy f_hid route is the one used for USB-HID here.
