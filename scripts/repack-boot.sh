#!/bin/bash
# Make a test/flashable boot image by replacing ONLY the kernel section of an
# existing boot.img with the freshly built Image.gz-dtb. The ramdisk, header,
# cmdline and load addresses are kept byte-for-byte, so the result boots this
# exact ROM. Works for both a stock boot.img and a Magisk-patched one.
#
# Usage:
#   scripts/repack-boot.sh <base-boot.img> <Image.gz-dtb> <out.img> [magiskboot]
#
# Needs `magiskboot` (from the Magisk APK: unzip Magisk-v*.apk, take
# lib/x86_64/libmagiskboot.so -> magiskboot, or use the arm64 one on-device).
# This script writes nothing to any device.
set -e
BASE="${1:?base boot.img}"
KIMG="${2:?Image.gz-dtb}"
OUT="${3:?output image}"
MB="${4:-magiskboot}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp "$BASE" "$WORK/orig.img"
cd "$WORK"

# -n: keep each component in its on-disk format. The kernel section of this v0
# image is Image.gz + appended DTBs (= Image.gz-dtb).
"$MB" unpack -n orig.img
rm -f kernel kernel_dtb
cp "$KIMG" kernel
"$MB" repack -n orig.img new.img
cd - >/dev/null
cp "$WORK/new.img" "$OUT"
echo "wrote $OUT"
echo "Verify with: python3 scripts/verify_bootimg.py '$KIMG' '$BASE' '$OUT'"
