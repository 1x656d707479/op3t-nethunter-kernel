# AnyKernel3 packaging

This folder holds the AnyKernel3 mod script and the on-device helper used to
package the built kernel into a flashable zip. **No binaries, firmware or ROM
images are committed here** — you supply them at package time.

## What you provide
- `AnyKernel3/` from [osm0sis/AnyKernel3](https://github.com/osm0sis/AnyKernel3)
  (the reference build used commit `41f04bdb`). Copy its `META-INF/`, `tools/`,
  and `LICENSE` into your packaging tree.
- `Image.gz-dtb` from your build (`$OUT/arch/arm64/boot/Image.gz-dtb`).
- The flattened modules dir from `scripts/package-modules.sh`.
- Adapter firmware: take `boot-patcher/system/etc/firmware/` from the official
  NetHunter device zip for the OP3/3T (e.g.
  `kali-nethunter-<ver>-oneplus3-3t-los-ten-full.zip`). This is **not** in this
  repo (it is third-party firmware). The kernel sources here are kernel-only.

## Layout to build the zip
```
AnyKernel3/
├── anykernel.sh                 # from this folder (device check, flash kernel)
├── Image.gz-dtb                 # your build
├── META-INF/  tools/  LICENSE   # from osm0sis/AnyKernel3
└── modules/
    ├── service.sh               # = anykernel3/ak3-service.sh (symlinks modules into the chroot)
    ├── system/lib/modules/<uname -r>/*.ko   # from package-modules.sh (flat)
    └── system/etc/firmware/     # adapter firmware from the NetHunter device zip
```
Then:
```
cd AnyKernel3
zip -r9 -X ../nethunter-kernel-op3t-22.2-v3.zip . -x '.git*'
```

## What the zip does
- `anykernel.sh` replaces **only** the kernel (`Image.gz-dtb`) in the live boot
  partition and keeps the existing ramdisk/header, so it works on a
  Magisk-patched boot too. Device check: `oneplus3` / `OnePlus3` / `oneplus3t`
  / `OnePlus3T`.
- With Magisk present it installs the modules + firmware as a systemless
  `ak3-helper` module (`/system/lib/modules/...`, `/system/etc/firmware`); the
  included `service.sh` symlinks the module dir into the Kali chroot so
  `modprobe` works there. Without Magisk it copies the `.ko` files straight to
  `/system` (needs a writable `/system`).
- The helper removes itself when the running kernel changes.

> Note on injecting the kernel into an existing boot image instead of flashing:
> for a RAM-only test use `scripts/repack-boot.sh` + `fastboot boot`, which is
> safer than flashing the AK3 zip the first time.
