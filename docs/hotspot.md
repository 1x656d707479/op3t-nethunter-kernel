# Wi-Fi hotspot / USB tethering hang on LineageOS 22.2 (OP3/3T) — fix

This is a **ROM-side** issue, independent of the kernel, but it matters for
NetHunter (USB tethering shares the same code path). The ready-to-use Magisk
module lives on this repo's **`hotspot-fix`** branch.

## Symptom
On LOS 22.2 for the OP3/3T, turning the hotspot on hangs: tethering never comes
up, Wi-Fi can't be re-enabled, after turning it off Wi-Fi connects "with no
internet", and the hotspot page/QS tile shows a black screen or crashes
Settings. A reboot clears it.

## Root cause (high confidence, ~80-85 %; verified from sources + the ROM zip)
The vendor manifest declares `android.hardware.tetheroffload.control` at
**@1.0**, but the `ipacm` shipped in LOS 22.2 (legacy-um) implements only
**@1.1**. With VINTF enforcement on, `ipacm` can't register the control HAL. On
first tether, the Tethering module looks up `IOffloadControl@1.0` with
`retry=true` and waits forever, blocking the Tethering handler thread → all the
symptoms above. The full evidence chain and source links are kept with the
build artifacts (the standalone `hotspot-fix.md` analysis), not in this repo.

## Fix (recommended): disable tethering hardware offload
`OffloadController.start()` checks `Settings.Global.tether_offload_disabled`
before it ever looks up the HAL. Setting it to 1 makes Tethering skip the HAL
entirely; forwarding falls back to in-kernel NAT (iptables), which is what most
custom ROMs effectively do anyway. Cost: no IPA hardware offload (slightly more
CPU at high throughput); no functional loss. Covers Wi-Fi, USB and BT tethering.

```
adb shell settings put global tether_offload_disabled 1
adb reboot
```
Or the same toggle: Settings → System → Developer options → "Tethering hardware
acceleration" → OFF. Re-apply after a data wipe.

## Magisk module (persists the setting across boots)
On the **`hotspot-fix`** branch: `module.prop`, `customize.sh`, `service.sh`,
`uninstall.sh`, and the standard Magisk `META-INF` installer. It only writes the
`tether_offload_disabled=1` setting on each boot; it changes nothing on
`/system` or `/vendor`. Install with the Magisk app (Modules → Install from
storage) or `su -c 'magisk --install-module <zip>'`, then reboot.

## Rollback
`adb shell settings delete global tether_offload_disabled; adb reboot`, or remove
the Magisk module. Once a ROM build ships `@1.1::IOffloadControl` in the vendor
manifest, the workaround is no longer needed and IPA offload returns.
