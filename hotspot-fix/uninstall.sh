#!/system/bin/sh
# Best effort: restore the AOSP default (offload allowed) once Android is up.
# If this does not run, do it by hand:  adb shell settings delete global tether_offload_disabled
(
  until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
  settings delete global tether_offload_disabled
) &
