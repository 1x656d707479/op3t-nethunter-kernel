### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers
## NetHunter kernel for OnePlus 3/3T, LineageOS 22.2 (op3-22.2, Linux 4.4.302)

### AnyKernel setup
# global properties
properties() { '
kernel.string=NetHunter kernel for OnePlus 3/3T - LineageOS 22.2 (op3-22.2, 4.4.302) + ext4 v1 KDF fix
do.devicecheck=1
do.modules=1
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=oneplus3
device.name2=OnePlus3
device.name3=oneplus3t
device.name4=OnePlus3T
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties


### AnyKernel install
## boot files attributes
boot_attributes() {
set_perm_recursive 0 0 755 644 $RAMDISK/*;
set_perm_recursive 0 0 750 750 $RAMDISK/init* $RAMDISK/sbin;
} # end attributes

# boot shell variables
BLOCK=/dev/block/bootdevice/by-name/boot;
IS_SLOT_DEVICE=0;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;


# boot install
# Only the kernel (Image.gz-dtb = Image.gz + appended DTBs) is replaced.
# The ramdisk (LineageOS first-stage init, or the Magisk-patched one) and
# the v0 header/cmdline are kept as they are on the device.
split_boot;
flash_boot;
## end boot install

# Modules + adapter firmware go into the systemless "ak3-helper" Magisk
# module (overlay on /system/lib/modules and /system/etc/firmware).  That
# needs a Magisk-patched boot image and /data access.  Without Magisk,
# fall back to copying them straight into /system (needs a writable /system).
if [ ! -f $AKHOME/magisk_patched -o ! -d /data/adb/magisk ]; then
  ui_print " " "Magisk not found on this boot image: modules will be pushed to /system directly.";
  sed -i 's/^do.systemless=1/do.systemless=0/' $AKHOME/anykernel.sh;
fi;
