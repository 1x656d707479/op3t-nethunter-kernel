# Known limitations (OnePlus 3T, LineageOS 22.2, this NetHunter kernel)

These are the things that do **not** work, or only work with caveats, on this
specific setup. Verified status is stated honestly: most of the kernel side is
built and size-checked, but **nothing in this series has been tested on the
phone yet** — testing is done with `fastboot boot` first (see the README).

## Capacitive Back / Recents touch keys (S1302) — hardware, likely unfixable
- On this unit the S1302 touch-key chip (NXP/Synaptics at I²C `0x20`) **does not
  answer on the bus**. The kernel driver, device-tree node, regulators (L13
  2.95 V, S4 1.8 V), reset GPIO76 and pinctrl are **identical to OxygenOS**, so
  no software setting explains it. Most likely the key flex/connector, the chip,
  or a shorted reset line — i.e. **hardware** (~85 % confidence; see
  `docs/touch-keys-s1302.md`).
- This kernel (patch 0014) only **retries** the probe at +5/+15/+45 s, logs the
  exact I²C error and a `diag:` line, and fixes an unbind use-after-free. It
  cannot make a non-answering chip work. Use the on-screen navigation bar.
- If the chip ever does answer, turn the on-screen nav bar **off** (Settings →
  System → Buttons/Navigation) or the pads stay muted by the KeyDisabler HAL.

## Internal Wi-Fi (qcacld-2.0) — no injection
- The internal chip is a Qualcomm full-MAC device (`qcacld-2.0`, module `wlan`,
  built in). It **cannot inject** packets — normal for this chip and consistent
  with the sailfish/marlin precedent. Monitor mode exists only as the qcacld
  `con_mode=4` path and is **unverified**.
- For monitor+injection use an **external USB Wi-Fi adapter** with the provided
  modules (`88XXau`, `rtl8xxxu`, `ath9k_htc`, `rt2800usb`, `mt7601u`, …). Load
  them at boot with `magisk/service.d/40-nethunter-modules.sh`, or `modprobe`
  on demand. `mac80211`/`cfg80211 WEXT` are built in; they do **not** conflict
  with `qcacld`.

## Bluetooth — needs Android BT off (bluebinder) or a USB dongle
- Internal BT is a QCA6174 (ROME) on UART `/dev/ttyHS0`, reached by Android's
  **userspace HIDL HAL**. The kernel BT stack never sees it, so Kali's BlueZ has
  **no `hci0` for the internal radio on any kernel**.
- Two ways to get `hci0` in the chroot:
  1. **bluebinder** (NetHunter Bluetooth Arsenal) bridges the HAL to
     `/dev/vhci` (built in: `BT_HCIVHCI=y`). **Android Bluetooth must be OFF**
     first. Use `magisk/service.d/30-nethunter-bluebinder.sh start`.
  2. A **USB BT dongle** on OTG (`BT_HCIBTUSB=y`, BCM/RTL helpers built in;
     Realtek dongles need `rtl_bt/*` firmware, shipped by the AK3 zip).
- RFCOMM/BNEP/HIDP are built in, so bluetoothd/PAN/HID work in the chroot.

## Kali chroot must live on an UNENCRYPTED path
- This kernel works around a `cryptd` use-after-free panic by deriving
  ext4/fscrypt v1 per-file keys with a single-block cipher (patch 0001). The
  original crash was triggered by heavy chroot I/O on the encrypted `/data`.
  Keep the Kali rootfs on an **unencrypted** directory and bind-mount it to the
  NetHunter path with `magisk/service.d/20-nethunter-chroot-bind.sh`. The
  underlying slab issue may still exist elsewhere (undiagnosed).

## USB-HID gadget vs Android USB HAL
- HID works (`CONFIG_USB_CONFIGFS_F_HID=y`), but if you change the Android USB
  mode (e.g. to "File transfer") the HAL rewrites the gadget and drops
  `/dev/hidg0`. Re-attach with `10-nethunter-hid.sh attach` or re-press "Set USB
  Function" in the app. USB **raw-gadget** is not available (Linux 4.4).

## NFC — no Kali/libnfc access to the internal chip
- The internal NXP PN544/PN65T is reachable **only through Android's NFC HAL**;
  Kali's `libnfc`/`mfoc`/`mfcuk` cannot drive it, and no kernel change helps.
  Use an **external USB NFC reader** (ACR122U, or a PN532 on a USB-serial
  adapter). Full reasoning in `docs/nfc.md`.

## Wi-Fi hotspot / tethering (separate issue, fix available)
- LineageOS 22.2 on the OP3/3T has a tethering HAL version mismatch that hangs
  the hotspot and USB tethering. It is unrelated to the kernel. A fix (disable
  tethering HW offload) is on the **`hotspot-fix`** branch of this repo and in
  `docs/hotspot.md`.

## Boot-image size
- The arm64 `image_size` is **32,231,424 B**, under the **33,030,144 B** limit
  (≈798 KB headroom). Adding more **built-in** options can exceed it → the phone
  hangs at the logo with no log. Keep new drivers as modules (`=m`).
