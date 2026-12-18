#!/system/bin/sh
# Bind-mount the Kali chroot from an UNENCRYPTED path into the place NetHunter
# expects it.
#
# Why: this kernel derives fscrypt/ext4 v1 per-file keys with a single-block
# cipher to avoid the cryptd use-after-free panic (see patch 0001 / docs). The
# Kali chroot does heavy I/O; keeping its rootfs on the encrypted /data has
# been the trigger for the original cryptd crash on this unit. Putting the
# chroot on an UNENCRYPTED directory and bind-mounting it to the standard
# NetHunter path keeps the chroot off the fscrypt hot path.
#
# Prepare once (needs an unencrypted dir; /data/unencrypted exists on this ROM
# as the metadata-encryption staging dir, or make your own and exclude it from
# fscrypt). Move the chroot there and leave the real path empty:
#   su -c 'mkdir -p /data/unencrypted/nhsystem /data/local/nhsystem'
#   # install / extract the Kali rootfs under /data/unencrypted/nhsystem/kali-arm64
#
# Install as /data/adb/service.d/20-nethunter-chroot-bind.sh (chmod 0755).

SRC=/data/unencrypted/nhsystem
DST=/data/local/nhsystem
TAG=nethunter_bind

log() { log -t "$TAG" "$*"; echo "$TAG: $*"; }

until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done

[ -d "$SRC" ] || { log "$SRC does not exist; nothing to bind (chroot still on $DST)"; exit 0; }
mkdir -p "$DST"

# Already bound?
if mountpoint -q "$DST" 2>/dev/null; then
  log "$DST already a mountpoint; leaving as is"; exit 0
fi

mount -o bind "$SRC" "$DST" && log "bind $SRC -> $DST OK" || log "bind mount FAILED"
# Make sure the chroot's dirs are reachable by the NetHunter app (root-owned).
chmod 0771 "$DST" 2>/dev/null
