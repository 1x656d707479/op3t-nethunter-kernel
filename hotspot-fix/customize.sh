# Sourced by the Magisk module installer.
if [ "$BOOTMODE" = "true" ]; then
  settings put global tether_offload_disabled 1 && \
    ui_print "- tether_offload_disabled=1 applied now (reboot once before testing hotspot)"
else
  ui_print "- Installed from recovery: the setting will be applied on first boot by service.sh"
fi
