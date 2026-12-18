# NFC from the Kali chroot on the OnePlus 3T — investigation and conclusion

**Short answer:** the phone's built-in NFC chip **cannot** be driven by Kali's
`libnfc` tools (`nfc-list`, `mfoc`, `mfcuk`, `libfreefare`, …), and **no kernel
change** in this series would make it so. The internal controller is reachable
only through Android's own NFC HAL. For NetHunter NFC work, use an **external
USB NFC reader** (ACR122U, or a PN532 board on a USB-serial adapter). This
section explains why, so the decision is auditable. The kernel ships **no NFC
change**.

## What the hardware is (verified this session)

From the device tree (`arch/arm/boot/dts/qcom/15801/msm8996-mtp.dtsi`, node
`nq@28`):
- Chip: **NXP PN544 / PN65T**, I²C address `0x28`, on the same I²C bus as the
  S1302 touch-key chip.
- `compatible = "nxp,pn544"`; GPIOs: IRQ `tlmm 9`, VEN (enable) `tlmm 94`,
  FW-download `tlmm 12`, eSE power `pm8994 gpio7`, CLK `pm8994 gpio10`; clock
  `BBCLK2`; supply `pm8994 s4`.

Kernel driver (`drivers/nfc/pn544_op/pn544.c`, `CONFIG_NFC_PN544_OP=y`):
- It is **not** a Linux NFC-subsystem driver (not `NFC_NCI` / `NFC_HCI`, no
  netlink interface). It registers a **misc character device named
  `/dev/nq-nci`** with raw `read`/`write` and a single `PN544_SET_PWR` ioctl
  that toggles the VEN/FW-download GPIOs (power off / power on / reset +
  firmware-download). ueventd assigns `/dev/nq-nci` to `nfc:nfc`, mode 0660.
- **All NCI protocol framing happens in the chip firmware and in userspace.**
  The kernel is only a dumb I²C conduit plus power/reset control.

Userspace (from the device `device.mk`): Android drives it with
`android.hardware.nfc@1.2-service` + `libnfc-nci` (configs `libnfc-nci.conf`,
`libnfc-nxp.conf`). That HAL opens `/dev/nq-nci` and speaks **NCI**.

## Why Kali's NFC tools can't use it

- NetHunter's NFC tooling is built on **`libnfc`**. `libnfc`'s drivers are
  `pn53x_usb`, `pn532_uart`, `pn532_i2c`, `pn532_spi`, `acr122_usb`,
  `acr122_pcsc`, `arygon` — every one of them speaks the **PN53x proprietary /
  HCI command set**, and none of them knows the Android `/dev/nq-nci`
  char-device transport.
- The PN544/PN65T here runs in **NCI mode** (that is what `libnfc-nci`
  expects). `libnfc` has **no NCI backend**. So even if you bind-mount
  `/dev/nq-nci` into the chroot, `libnfc` has nothing it can drive on it.
- The in-kernel Linux NFC subsystem (`CONFIG_NFC_NCI` + an NCI I²C driver such
  as `nxp-nci`/`nq-nci`) exposes NFC over a **netlink socket used by `neard`**,
  not by `libnfc`. `mfoc`/`mfcuk` use `libnfc`, not `neard`. Switching the
  kernel to the NFC-subsystem driver would therefore (a) break Android's NFC
  HAL, which needs the raw `/dev/nq-nci` char device, **and** (b) still not help
  the NetHunter tools. That is a net loss, so it is **not** done.

Conclusion: implementing anything in the kernel for internal NFC is not
realistic — it would break Android NFC and still leave `libnfc` unable to talk
to the chip.

## The realistic path: an external USB NFC reader

The phone acts as USB host (OTG). These work with the modules this kernel
already builds:

1. **ACR122U** (the standard NetHunter reader; PN532 behind a CCID bridge).
   `libnfc` drives it with the `acr122_usb` driver over **libusb/usbfs** — no
   special kernel driver is needed (usbfs is always present). Alternatively via
   `pcscd` + `libnfc`'s `acr122_pcsc`.
2. **PN532 breakout on a USB-serial adapter** → `libnfc` `pn532_uart` on
   `/dev/ttyUSB0`. The v3 kernel builds `ch341`, `cp210x`, `ftdi_sio`,
   `pl2303`, plus `usbserial`/generic and `usb_serial_simple`, so the adapter
   enumerates and `libnfc` can open it.
3. **PN533-class USB readers** (SCL3711, ACR122U in PN53x mode) → `libnfc`
   `pn53x_usb` over usbfs.

Set `libnfc` up in the chroot, e.g. `/etc/nfc/libnfc.conf` with
`device.connstring = "acr122_usb"` (or `pn532_uart:/dev/ttyUSB0`), then
`nfc-list`, `mfoc`, `mfcuk`, etc.

The built-in NFC keeps working for ordinary **Android** NFC (tag reading, card
emulation/HCE) through the HAL — that is the Android app layer, not Kali.

## Confidence

High on the mechanism: the driver, the `/dev/nq-nci` char device, the device
tree node and the Android HAL wiring were all read directly from the sources
this session. Not tested on the device (offline). The exact I²C bus number does
not change the conclusion.
