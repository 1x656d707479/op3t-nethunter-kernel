#!/system/bin/sh
# bluebinder helper: expose the internal Qualcomm QCA6174 (ROME) Bluetooth to
# BlueZ inside the Kali chroot, through Android's HIDL Bluetooth HAL.
#
# Background (verified from the device tree and kernel): the internal BT is a
# QCA6174 on UART /dev/ttyHS0, reached by Android's userspace HAL
# (android.hardware.bluetooth@1.0-service-qti). The kernel BT stack never sees
# this chip, so Kali's BlueZ has no hci0 for it on ANY kernel. bluebinder
# (shipped with NetHunter's Bluetooth Arsenal) bridges the HIDL HAL to
# /dev/vhci; this kernel builds BT_HCIVHCI in, so /dev/vhci exists.
#
# IMPORTANT: Android's own Bluetooth MUST be OFF, otherwise the HAL is already
# claimed and bluebinder cannot attach. This script turns it off, starts
# bluebinder inside the chroot, and brings hci0 up.
#
# Usage:
#   sh 30-nethunter-bluebinder.sh start    # android BT off + bluebinder + hci0 up
#   sh 30-nethunter-bluebinder.sh stop     # reverse
# Not run automatically at boot (it disables Android BT); invoke on demand,
# e.g. from NetHunter's Bluetooth Arsenal, or install and call it yourself.

CHROOT=/data/local/nhsystem/kali-arm64
TAG=nethunter_bluebinder
log() { log -t "$TAG" "$*"; echo "$TAG: $*"; }

# Run a command inside the Kali chroot with a sane PATH.
in_chroot() {
  chroot "$CHROOT" /bin/bash -c "export PATH=/usr/sbin:/usr/bin:/sbin:/bin; $*"
}

start() {
  [ -d "$CHROOT" ] || { log "chroot not found at $CHROOT"; exit 1; }
  log "disabling Android Bluetooth"
  svc bluetooth disable
  sleep 2
  if [ ! -e /dev/vhci ]; then
    log "/dev/vhci missing (need CONFIG_BT_HCIVHCI=y) - aborting"; exit 1
  fi
  log "starting bluebinder in the chroot"
  in_chroot "pgrep -x bluebinder >/dev/null || (bluebinder >/tmp/bluebinder.log 2>&1 &)"
  sleep 3
  in_chroot "hciconfig hci0 up" && log "hci0 up" || log "hciconfig hci0 up failed (check /tmp/bluebinder.log in the chroot)"
  in_chroot "hciconfig -a | head -20"
}

stop() {
  log "stopping bluebinder and re-enabling Android Bluetooth"
  in_chroot "hciconfig hci0 down 2>/dev/null; pkill -x bluebinder 2>/dev/null" 2>/dev/null
  svc bluetooth enable
  log "done"
}

case "$1" in
  start) start ;;
  stop)  stop ;;
  *) echo "usage: $0 {start|stop}"; exit 2 ;;
esac
