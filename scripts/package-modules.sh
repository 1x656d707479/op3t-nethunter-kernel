#!/bin/bash
# Install + flatten the built kernel modules into a layout the AnyKernel3 zip
# (and the Kali chroot) can use, and build the module tarball.
# Usage:  source scripts/env.sh; scripts/package-modules.sh <stage-dir>
set -e
[ -n "$OUT" ] || { echo "source scripts/env.sh first"; exit 1; }
STAGE="${1:?usage: package-modules.sh <stage-dir>}"
KREL="$(cat "$OUT/include/config/kernel.release")"
echo "kernel release: $KREL"

rm -rf "$STAGE"; mkdir -p "$STAGE"
MODSTAGE="$STAGE/modstage"
kmake INSTALL_MOD_PATH="$MODSTAGE" INSTALL_MOD_STRIP=1 DEPMOD=/usr/sbin/depmod modules_install
rm -f "$MODSTAGE/lib/modules/$KREL/build" "$MODSTAGE/lib/modules/$KREL/source"

# Flat layout: every .ko directly in lib/modules/<release>/ so that on-device
#   insmod   /system/lib/modules/<release>/88XXau.ko
#   modprobe -d /system 88XXau       (toybox, inside the chroot)
# both work.
FLAT="$STAGE/flat/lib/modules/$KREL"
mkdir -p "$FLAT"
find "$MODSTAGE/lib/modules/$KREL" -name '*.ko' -exec cp {} "$FLAT/" \;
dupes=$(find "$MODSTAGE/lib/modules/$KREL" -name '*.ko' -printf '%f\n' | sort | uniq -d)
[ -z "$dupes" ] || { echo "duplicate module names: $dupes"; exit 1; }
cp "$MODSTAGE/lib/modules/$KREL/modules.builtin" "$MODSTAGE/lib/modules/$KREL/modules.order" "$FLAT/" 2>/dev/null || true
sed -i 's#^.*/##' "$FLAT/modules.order" 2>/dev/null || true
/usr/sbin/depmod -b "$STAGE/flat" "$KREL"

nmod=$(ls "$FLAT"/*.ko | wc -l)
echo "modules: $nmod, size $(du -sh "$FLAT" | cut -f1)"
modinfo -F vermagic "$FLAT"/*.ko | sort -u | head
tar -C "$STAGE/flat/lib/modules" -czf "$STAGE/modules-$KREL.tar.gz" "$KREL"
echo "wrote $STAGE/modules-$KREL.tar.gz"
echo "FLAT=$FLAT"
