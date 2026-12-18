#!/system/bin/sh
# Auto-load the external-adapter kernel modules at boot, so that plugging a
# USB Wi-Fi / Bluetooth / serial adapter "just works" without a manual insmod.
#
# This ROM has no modalias autoload (ueventd does not run modprobe on uevents),
# so USB driver modules are never loaded on their own. The drivers are built as
# modules (to protect the boot-image size budget) and installed by the kernel's
# AnyKernel3 zip / Magisk helper under /system/lib/modules/<uname -r>/ with a
# modules.dep. Loading the USB *driver* modules at boot is cheap: they just
# register a USB driver and sit idle until a matching adapter is attached.
#
# Install as /data/adb/service.d/40-nethunter-modules.sh (chmod 0755).

TAG=nethunter_modules
KREL="$(uname -r)"
MODDIR="/system/lib/modules/$KREL"
log() { log -t "$TAG" "$*"; echo "$TAG: $*"; }

until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done

[ -d "$MODDIR" ] || { log "no module dir $MODDIR (install the kernel AK3 zip / helper module first)"; exit 0; }

# modprobe -d <base> resolves dependencies from modules.dep under <base>.
MP="modprobe -d /system"
# Fallback to bare insmod if modprobe/modules.dep is unavailable.
load() {
  m="$1"
  if $MP "$m" 2>/dev/null; then log "modprobe $m ok"; return; fi
  if [ -f "$MODDIR/$m.ko" ]; then
    insmod "$MODDIR/$m.ko" 2>/dev/null && log "insmod $m ok" || log "load $m FAILED"
  else
    log "module $m not present"
  fi
}

# Load the commonly used external-adapter drivers. mac80211/cfg80211 are built
# in, so these pull in only their own code. Edit the list to taste.
for m in \
    rtl8xxxu 88XXau rtl8187 rtl8192cu \
    rt2800usb rt73usb rt2500usb ath9k_htc carl9170 ar5523 mt7601u zd1211rw \
    rndis_wlan r8152 rndis_host cdc-acm \
    ch341 cp210x ftdi_sio pl2303 usbserial \
    btusb hci_uart ; do
  # skip modules that are built-in on this kernel (btusb/hci_vhci are =y)
  [ -f "$MODDIR/$m.ko" ] && load "$m"
done

log "adapter modules loaded (where present)"
