#!/system/bin/sh
# NetHunter USB-HID gadget for the OnePlus 3/3T (msm8996) on LineageOS 22.2.
#
# Install as a Magisk service.d script (/data/adb/service.d/10-nethunter-hid.sh,
# chmod 0755). It runs as root at the late_start "service" stage.
#
# This device uses the Qualcomm ConfigFS gadget scheme:
#   gadget dir : /config/usb_gadget/g1   (owner shell:shell, created by init)
#   UDC name   : 6a00000.dwc3            (sys.usb.controller, in /sys/class/udc)
# so the HID function is created under that gadget and the HID keyboard it
# exposes is what NetHunter's "HID / DuckHunter" attacks drive via /dev/hidg0.
#
# What it does: create functions/hid.usb0 (boot-protocol keyboard, 8-byte
# report), add it to the CURRENTLY ACTIVE config (the one that already holds
# ffs.adb etc.), then rebind the UDC so the new composite is enumerated.
# Adding HID to the existing config keeps ADB/MTP working alongside /dev/hidg0.
#
# Requires CONFIG_USB_CONFIGFS_F_HID=y (present in this NetHunter kernel).
# Set USB mode to "File transfer" or "USB tethering" in Android afterwards if
# the Android USB HAL later rewrites the gadget and drops /dev/hidg0; then
# re-run this script, or use NetHunter's USB Arsenal.
#
# Opt-in: this runs at every boot only if the flag file below exists, because
# rebinding the UDC briefly drops the USB connection. Create it once with:
#   su -c 'touch /data/local/nethunter/hid_at_boot'
# Without the flag the HID function is still prepared but the UDC is NOT
# rebound at boot; attach it on demand with: sh 10-nethunter-hid.sh attach

GADGET=/config/usb_gadget/g1
UDC_NAME=6a00000.dwc3
FLAG=/data/local/nethunter/hid_at_boot
TAG=nethunter_hid
# Boot-protocol (8-byte) US keyboard report descriptor.
REPORT_DESC='\x05\x01\x09\x06\xa1\x01\x05\x07\x19\xe0\x29\xe7\x15\x00\x25\x01\x75\x01\x95\x08\x81\x02\x95\x01\x75\x08\x81\x03\x95\x05\x75\x01\x05\x08\x19\x01\x29\x05\x91\x02\x95\x01\x75\x03\x91\x03\x95\x06\x75\x08\x15\x00\x25\x65\x05\x07\x19\x00\x29\x65\x81\x00\xc0'

log() { log -t "$TAG" "$*"; echo "$TAG: $*"; }

wait_ready() {
  # Wait up to ~60 s for the gadget and a bound UDC to exist.
  i=0
  while [ $i -lt 60 ]; do
    [ -d "$GADGET/functions" ] && [ -e "/sys/class/udc/$UDC_NAME" ] && return 0
    i=$((i + 1)); sleep 1
  done
  return 1
}

active_config() {
  # Echo the config dir that currently owns function symlinks, else configs/b.1.
  for c in "$GADGET"/configs/*; do
    [ -d "$c" ] || continue
    if ls "$c"/*.0 "$c"/*.gs* "$c"/ffs.* "$c"/hid.* >/dev/null 2>&1; then
      echo "$c"; return 0
    fi
  done
  [ -d "$GADGET/configs/b.1" ] && echo "$GADGET/configs/b.1"
}

make_hid_func() {
  [ -d "$GADGET/functions/hid.usb0" ] || mkdir "$GADGET/functions/hid.usb0" || {
    log "cannot create hid.usb0 (is CONFIG_USB_CONFIGFS_F_HID=y?)"; return 1; }
  echo 1 > "$GADGET/functions/hid.usb0/protocol"
  echo 1 > "$GADGET/functions/hid.usb0/subclass"
  echo 8 > "$GADGET/functions/hid.usb0/report_length"
  printf "$REPORT_DESC" > "$GADGET/functions/hid.usb0/report_desc"
  log "hid.usb0 ready (protocol 1, subclass 1, report_length 8)"
}

attach() {
  cfg="$(active_config)"
  [ -n "$cfg" ] || { log "no usable config under $GADGET/configs"; return 1; }
  cur_udc="$(cat "$GADGET/UDC" 2>/dev/null)"
  # Unbind, link HID into the active config (keeps ADB/MTP), rebind.
  echo "" > "$GADGET/UDC" 2>/dev/null
  [ -e "$cfg/hid.usb0" ] || ln -s "$GADGET/functions/hid.usb0" "$cfg/hid.usb0"
  echo "$UDC_NAME" > "$GADGET/UDC" 2>/dev/null || echo "$cur_udc" > "$GADGET/UDC" 2>/dev/null
  if [ -e /dev/hidg0 ]; then
    chmod 0660 /dev/hidg0 2>/dev/null
    log "attached: /dev/hidg0 present, config $(basename "$cfg"), UDC $(cat "$GADGET/UDC" 2>/dev/null)"
  else
    log "attach done but /dev/hidg0 missing; check dmesg and the UDC bind"
  fi
}

detach() {
  cfg="$(active_config)"
  echo "" > "$GADGET/UDC" 2>/dev/null
  [ -n "$cfg" ] && [ -e "$cfg/hid.usb0" ] && rm -f "$cfg/hid.usb0"
  echo "$UDC_NAME" > "$GADGET/UDC" 2>/dev/null
  log "detached hid.usb0; UDC $(cat "$GADGET/UDC" 2>/dev/null)"
}

case "$1" in
  attach) wait_ready && make_hid_func && attach ;;
  detach) detach ;;
  *)
    # service.d boot path
    until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
    wait_ready || { log "gadget/UDC not ready, giving up"; exit 0; }
    make_hid_func || exit 0
    if [ -f "$FLAG" ]; then
      attach
    else
      log "hid.usb0 prepared; not bound at boot (create $FLAG to auto-attach, or run: $0 attach)"
    fi
    ;;
esac
