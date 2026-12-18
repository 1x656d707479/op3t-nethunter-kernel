# Kali NetHunter kernel for OnePlus 3 / 3T — LineageOS 22.2 (Android 15)

> **Read this first.** I did not have the strength or the patience to do all of this by hand, so this whole project was written and done through Claude (an AI assistant).
> I do **not** plan to actively maintain it. I made it first of all for myself, and I'm sharing it in case it helps someone.
> Use everything here **at your own risk**: it can brick your phone and erase your data. No support, no guarantees.


A Kali NetHunter kernel for the **OnePlus 3 / 3T** (`oneplus3` / `oneplus3t`,
msm8996) running **LineageOS 22.2 (Android 15)**, kernel **4.4.302‑perf+**.
There is no official NetHunter kernel for this device on 4.4 / Android 15 — the
bundled NetHunter `los-ten` kernel is 3.18 and **kernel‑panics** on this ROM.
This repo rebuilds the LineageOS `op3-22.2` kernel with the NetHunter options so
it still boots this exact ROM, and adds the glue (helper scripts + docs) to make
the NetHunter features usable.

> **This is kernel sources, patches, config, scripts and docs only.** No
> firmware blobs, no ROM/boot images, no proprietary binaries are committed.
> Nothing here uploads, flashes or logs in anywhere. Build it yourself and test
> with `fastboot boot` (RAM‑only) before you ever flash.

## What this is
- A clean, consolidated **patch series** (`patches/0001`–`0016`) on top of
  [`arvedviehweger/android_kernel_oneplus_msm8996`](https://github.com/arvedviehweger/android_kernel_oneplus_msm8996)
  branch **`op3-22.2`** (base commit `96c1bdd7`).
- A **config fragment** (`config/nethunter.config`) with everything NetHunter
  needs (mac80211 + injection, USB‑HID/ACM/EEM gadget, external USB Wi‑Fi/BT/CAN
  drivers as modules, NFS, etc.).
- **Build / package scripts** (`scripts/`) for a Linux / WSL2 host with clang 19.
- An **AnyKernel3** packaging recipe (`anykernel3/`).
- **Magisk `service.d` helper scripts** (`magisk/service.d/`): USB‑HID gadget,
  Kali‑chroot bind‑mount, bluebinder, and adapter module auto‑load.
- **Docs** (`docs/`): NFC, USB Arsenal, Bluetooth/Wi‑Fi, the S1302 touch keys,
  the hotspot fix, and the honest known‑limitations list.

### What the series contains
| # | Patch | Purpose |
|---|-------|---------|
| 0001 | ext4/fscrypt v1 KDF fix | avoids the `cryptd` use‑after‑free panic under heavy `/data` I/O |
| 0002–0011 | NetHunter 4.04 patches | mac80211 monitor/injection, rt2800/ath9k fixes, rtl88xxau 5.6.4.2, rtl8xxxu split driver, UB500 btusb, hci_uart |
| 0012–0013 | `vendor/nethunter/nethunter.config` | the config fragment (+ MediaTek WLAN menu) |
| 0014 | S1302 touch keys | retry a failed probe, log the exact I²C error, fix an unbind UAF |
| 0015 | Bluetooth built‑in | RFCOMM/BNEP/HIDP, btusb, **vhci** (for bluebinder) built in |
| 0016 | **v3** USB serial/CDC‑EEM | broader external‑adapter coverage (modules) |

## Requirements to build
- A **Linux / WSL2** host (Windows cannot build this kernel natively).
- **clang ≥ 19** — this tree needs it. The reference build used AOSP
  `clang-r536225` (clang 19.0.1), the same compiler family as the ROM kernel.
  Build with `LLVM=1 LLVM_IAS=1`.
- `make bc python3 lz4 xz zip cpio device-tree-compiler libssl-dev` etc.

## Build
```bash
# 1. Clone the kernel (public HTTPS; no credential prompt — if it asks, the URL is wrong)
GIT_TERMINAL_PROMPT=0 git clone --depth=1 -b op3-22.2 \
  https://github.com/arvedviehweger/android_kernel_oneplus_msm8996.git kernel

# 2. Apply this repo's series
./scripts/apply-patches.sh "$PWD/kernel"

# 3. Point the environment at your checkout + clang, then build
export KSRC="$PWD/kernel" OUT="$PWD/out" CLANG="$HOME/clang-r536225"
source scripts/env.sh
scripts/build.sh            # defconfig merge + Image.gz-dtb + modules + size check
```
Defconfig chain: `vendor/xiaomi/mi8996_defconfig vendor/oneplus/oneplus3.config
vendor/nethunter/nethunter.config`. Output: `out/arch/arm64/boot/Image.gz-dtb`
and the modules.

**Size budget:** the arm64 `image_size` (Image incl. bss) must stay **below
33,030,144 bytes** (the DTB loads at `0x82000000`); otherwise the phone hangs at
the logo with no log. `build.sh` checks this. The reference v3 build is
`32,231,424` (≈798 KB headroom). **Keep added drivers as modules (`=m`).**

## Package the boot image (replace only the kernel)
The safest approach does **not** rebuild a boot image from scratch — it swaps
the kernel into an existing `boot.img` (stock or Magisk‑patched), keeping the
ramdisk, header, cmdline and load addresses byte‑for‑byte:
```bash
# needs magiskboot (from the Magisk APK). Writes nothing to any device.
scripts/repack-boot.sh  base-boot.img  out/arch/arm64/boot/Image.gz-dtb  new-boot.img
python3 scripts/verify_bootimg.py out/arch/arm64/boot/Image.gz-dtb base-boot.img new-boot.img
```
`verify_bootimg.py` confirms only the kernel section changed and the
`image_size` is under the limit. Use a Magisk‑patched base to keep root.

Alternatively build a flashable **AnyKernel3** zip that repacks the live boot
partition on the device and installs the modules + adapter firmware as a
systemless Magisk helper module — see `anykernel3/README.md` and
`scripts/package-modules.sh`.

## Test safely first (`fastboot boot` — RAM only, never flashes)
```bash
fastboot boot new-boot.img      # loads the kernel into RAM; a bad kernel = just reboot
adb shell uname -a              # expect 4.4.302-perf+ ... op3t-nethunter
adb shell su -c 'dmesg | grep -iE "bug|oops|warn|fscrypt|ext4"'   # should be clean
```
Only flash for real after a clean `fastboot boot`.

## Install Kali NetHunter (on top of this kernel)
NetHunter itself installs as a **Magisk module**, using the official device zip
but **without its kernel** (NOKERNEL):
1. Flash LOS 22.2 → Magisk → boot once.
2. Flash / `fastboot boot` this kernel; then **Magisk → Install → Direct
   Install** to re‑add Magisk on top of it (Magisk patches only the ramdisk and
   keeps this kernel).
3. Install the NetHunter **NOKERNEL** zip as a Magisk module:
   ```
   su -c 'magisk --install-module /sdcard/kali-nethunter-<ver>-oneplus3-3t-los-<...>-nokernel.zip'
   ```
   (or Magisk app → Modules → Install from storage), then reboot. Use the
   NOKERNEL variant so NetHunter does **not** overwrite this kernel; if you only
   have the full zip, flash this kernel again afterwards, or splice our AK3 zip
   in place of its `kernel-nethunter.zip`.
4. Open the NetHunter app; update it + the Store if prompted; finish the chroot
   in Kali Chroot Manager.

### The chroot must be on an UNENCRYPTED path
Because of the fscrypt/`cryptd` crash this kernel works around, keep the Kali
rootfs on an **unencrypted** directory and bind‑mount it to the path NetHunter
expects. Install `magisk/service.d/20-nethunter-chroot-bind.sh` as
`/data/adb/service.d/20-nethunter-chroot-bind.sh` (chmod 0755); it binds
`/data/unencrypted/nhsystem` → `/data/local/nhsystem` at boot. See the script
header for one‑time setup.

### Helper service scripts
Copy these to `/data/adb/service.d/` (chmod 0755):
- `10-nethunter-hid.sh` — sets up the USB‑HID keyboard gadget (`/dev/hidg0`) via
  ConfigFS (`/config/usb_gadget/g1`, UDC `6a00000.dwc3`). Opt‑in auto‑attach at
  boot; `attach` / `detach` on demand. See `docs/usb-arsenal.md`.
- `20-nethunter-chroot-bind.sh` — the unencrypted chroot bind‑mount (above).
- `30-nethunter-bluebinder.sh` — `start`/`stop`: disable Android BT, run
  bluebinder in the chroot, bring `hci0` up (needs `/dev/vhci`, built in).
- `40-nethunter-modules.sh` — auto‑load the external‑adapter modules at boot
  (this ROM has no modalias autoload).

## Rollback
- A bad `fastboot boot` kernel: just **reboot** — you're back on the installed
  kernel; nothing was written.
- A flashed kernel: `fastboot flash boot <stock-or-magisk-boot-backup>.img`
  restores a bootable kernel; `/data` and `/system` are untouched. Keep your
  known‑good `boot-lineage-stock.img` / `boot-magisk-patched.img`.
- Remove a helper script by deleting it from `/data/adb/service.d/`.

## Known limitations (read before expecting a feature to work)
See **`docs/known-limitations.md`**. In short: the S1302 Back/Recents touch keys
don't answer on this unit (likely hardware); the internal Wi‑Fi can't inject
(use a USB adapter with the included modules); internal Bluetooth needs Android
BT off + bluebinder, or a USB dongle; **NFC can't be driven from Kali** (internal
chip is Android‑HAL‑only — use an external USB reader, `docs/nfc.md`); the hotspot
needs the separate fix on the **`hotspot-fix`** branch (`docs/hotspot.md`).

## Status / honesty note
Everything here is **built and size-checked**, and the boot images are verified to differ from their source only in the kernel.
Verified on a real OnePlus 3T with the earlier "nh2" build (patches 0001-0015): the kernel boots, Magisk and the Kali chroot work,
the USB-HID gadget (`/dev/hidg0`) can be created, `/dev/vhci` exists and `bluebinder` brings up `hci0` and scans devices (with Android Bluetooth off),
and the added Wi-Fi/USB modules (e.g. `88XXau`) load.
**NOT tested on the phone:** patch 0016 (new USB serial / CDC-EEM modules), the `service.d` helper scripts as shipped here,
Wi-Fi injection with a real USB adapter, and the hotspot fix beyond the basic SAP start. Follow the test checklist in the `BUILD-NOTES.md`
shipped alongside the release boot images (and always `fastboot boot` first).

## Licensing & credits
The kernel and all patches are **GPL‑2.0** (Linux kernel). NetHunter patches
derive from Kali's public `kali-nethunter-kernel-builder` / `kali-nethunter-kernels`
(GPL‑2.0). AnyKernel3 is by osm0sis. The out‑of‑tree `rtl88xxau` driver carries
its own license. The scripts and docs in this repo are offered under GPL‑2.0 to
match the kernel. This project is not affiliated with OnePlus, LineageOS,
Offensive Security or Kali.
