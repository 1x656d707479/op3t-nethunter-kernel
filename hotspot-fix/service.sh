#!/system/bin/sh
# late_start service stage: wait until system_server and the settings provider are up.
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
sleep 5
cur="$(settings get global tether_offload_disabled 2>/dev/null)"
if [ "$cur" != "1" ]; then
  settings put global tether_offload_disabled 1
fi
log -t op3_hotspot_fix "tether_offload_disabled: was '$cur', now '$(settings get global tether_offload_disabled 2>/dev/null)'"
