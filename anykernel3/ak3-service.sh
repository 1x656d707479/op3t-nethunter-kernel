#!/system/bin/sh
# ak3-helper (NetHunter kernel op3-22.2): make the kernel modules visible to
# kmod/modprobe inside the Kali chroot (NetHunter bind-mounts /system there).
KREL=$(uname -r)
for root in /data/local/nhsystem/*; do
  [ -d "$root/lib" ] || continue
  mkdir -p "$root/lib/modules"
  [ -e "$root/lib/modules/$KREL" ] || ln -s "/system/lib/modules/$KREL" "$root/lib/modules/$KREL"
done
