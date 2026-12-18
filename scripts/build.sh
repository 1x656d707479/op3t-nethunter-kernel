#!/bin/bash
# Build the NetHunter v3 kernel + modules for the OnePlus 3/3T (op3-22.2).
# Usage:  source scripts/env.sh   (set KSRC/OUT/CLANG first); then  scripts/build.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
[ -n "$KSRC" ] || { echo "source scripts/env.sh first"; exit 1; }

cd "$KSRC"
# Defconfig chain: base Xiaomi msm8996 defconfig + OnePlus 3 fragment +
# this repo's NetHunter fragment (copied into the tree by apply-patches, or
# place config/nethunter.config at arch/arm64/configs/vendor/nethunter/).
kmake vendor/xiaomi/mi8996_defconfig vendor/oneplus/oneplus3.config \
      vendor/nethunter/nethunter.config

# Report any fragment option that did not take.
python3 -I - "$KSRC/arch/arm64/configs/vendor/nethunter/nethunter.config" "$OUT/.config" <<'PY'
import sys, re
want = {}
for l in open(sys.argv[1]):
    m = re.match(r'(CONFIG_\w+)=(.*)', l.strip())
    if m: want[m.group(1)] = m.group(2)
have = {}
for l in open(sys.argv[2]):
    m = re.match(r'(CONFIG_\w+)=(.*)', l.strip())
    if m: have[m.group(1)] = m.group(2)
bad = [(k, v, have.get(k, 'unset')) for k, v in want.items() if have.get(k) != v]
for k, v, h in bad:
    print("CONFIG MISMATCH: %s want %s got %s" % (k, v, h))
print("fragment check: %d/%d as requested" % (len(want) - len(bad), len(want)))
PY

kmake -j"$(nproc)" Image.gz-dtb modules

# Boot-image size budget: the arm64 Image incl. bss (header image_size) must
# stay below 33,030,144 B (the DTB is loaded at 0x82000000) or the phone
# hangs at the logo with no log.
python3 -I -c "
import struct
k=open('$OUT/arch/arm64/boot/Image','rb').read(64)
s=struct.unpack('<Q',k[16:24])[0]; lim=33030144
print('image_size', s, 'limit', lim, 'headroom', lim-s, 'OK' if s<lim else 'TOO BIG')
assert s < lim, 'kernel image too big'
"
ls -la "$OUT/arch/arm64/boot/"
echo "built: $OUT/arch/arm64/boot/Image.gz-dtb"
