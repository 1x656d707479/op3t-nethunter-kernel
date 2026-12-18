# Capacitive Back / Recents keys (Synaptics S1302)

**Status: most likely a hardware fault on this specific unit (~85 % confidence).
No kernel change can fix a chip that does not answer on the bus. This series
(patch 0014) only retries the probe and logs the exact failure.**

## What the driver does (`drivers/input/touchscreen/synaptics_driver_s1302.c`)
1. `oem_synaptics_ts_probe` binds immediately and returns 0; the real
   `synaptics_ts_probe` runs from a work item ~300 ms later ("probe: not normal
   end" while the device stays bound).
2. `tc_hw_pwron` enables `vdd_2v8` = pm8994 **L13** (2.95 V) and `vcc_i2c_1v8` =
   pm8994 **S4** (1.8 V), drives reset **GPIO76** high, waits 500 ms.
3. It writes RMI page-select `[0xFF,0x00]` to **0x20** on **i2c-8** (BLSP2 QUP2,
   400 kHz). The write fails, the retry fails, "synaptics is no exist!".
   `synaptics_hard_reset()` is a no-op (`//WAR 1302 hw error[RST short issue]`).
   OxygenOS behaves identically.

## Why it is judged hardware
Compared statically against OnePlusOSS `oneplus/QC8996_P_9.0` (OxygenOS 9) and
LineageOS 18.1: the probe/power/I²C/reset code and the device-tree node
(regulators L13/S4, reset GPIO76, IRQ GPIO132, pinctrl, i2c-8 @ 0x20) are
**identical** to OxygenOS. No regulator, GPIO, pinctrl, delay or bus setting
differs. That leaves: (a) a broken/unseated Back-Recents key flex (common after
a screen/sub-board repair or with aftermarket screens), (b) a dead S1302 or
shorted RST line, or (c) a missing supply (unlikely — the fingerprint sensor
shares the LDO and works).

The NFC chip (PN544 @ 0x28) is on the **same** I²C bus, so if NFC works at all
the bus itself is fine, pointing further at the key chip / its flex.

## What patch 0014 changes (no effect when the chip answers)
- On `-ENXIO` the probe is retried at +5/+15/+45 s; supplies and reset GPIO are
  taken once and stay on.
- Before each attempt the shared LDO-enable GPIO14 (new DT property
  `oem,en3v-shared-gpio`) is asserted and released, so fpc1020 can still claim it.
- The real `i2c_transfer()` error is logged (-107 ENOTCONN = NACK/no chip/no
  power; -110 ETIMEDOUT = bus held), plus a `diag:` line with GPIO76/132/14 and
  L13/S4 state. A shorted RST shows reset reading 0 while driven 1.
- clientdata is cleared on failure; a sysfs `unbind`/`bind` now safely restarts
  the probe (this was a use-after-free before).

## If the chip ever probes
The S1302 input device is named `synaptics`; it uses
`/vendor/usr/keylayout/synaptics.kl` (`key 580 APP_SWITCH`, `key 158 BACK`).
Turn the on-screen navigation bar **off** (Settings → System → Buttons /
Navigation) or the KeyDisabler HAL (writing `/proc/s1302/virtual_key`) keeps the
pads muted. Home is the fingerprint sensor (fpc1020).

See `..\kernel-build2\BUILD-NOTES.md` for the full on-device diagnostic
checklist (i2cget/i2cdetect, GPIO/regulator dumps, the safe unbind/bind retry).
