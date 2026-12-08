# X96 Air kiosk (Buildroot + WPE WebKit)

Minimal Linux for the X96 Air (Amlogic S905X3) that boots straight into a
full-screen browser (Cog / WPE WebKit on DRM/KMS, no X11 or Wayland).
Made for a read-only wall screen / dashboard page.

- Read-only root filesystem: pulling the power plug is safe.
- Android stays on the eMMC: without the SD card the box still boots Android.
- Settings per box in `kiosk.txt` on the SD card (FAT, readable on Windows/Mac).

## Build

```sh
cd ~/claude/arm64
make -C buildroot BR2_EXTERNAL=$PWD/x96-kiosk O=$PWD/output x96air_kiosk_defconfig   # once
make -C buildroot O=$PWD/output                                                       # build
```

Result: `output/images/sdcard.img`.

## Write the SD card (or USB stick)

The same image works on an SD card and a USB stick (≥ 1 GB). GUI alternative:
GNOME Disks → ⋮ → *Restore Disk Image…*.

```sh
lsblk                                    # find the card, e.g. /dev/sdX
sudo dd if=output/images/sdcard.img of=/dev/sdX bs=4M conv=fsync status=progress
```

Then edit `kiosk.txt` on the `X96BOOT` partition and set `URL=` to the page to show.

## First boot on a box (once per box)

The Android bootloader must first be told to look at the SD card:

1. Unplug power. Insert the SD card.
2. Press and hold the reset button inside the AV jack hole with a toothpick.
3. Plug in power, keep holding ~5–10 s until the logo changes, then release.
4. The box runs `aml_autoscript`, saves its settings and reboots by itself.

From then on it boots from SD (or else USB) when one is in, otherwise Android.
If activation from a USB stick does nothing, activate once with an SD card.

## Settings (`kiosk.txt` on X96BOOT)

| Key | Meaning |
|---|---|
| `URL` | Page to show |
| `NTP` | Time server (TLS needs the right time; the box has no clock battery) |
| `COG_ARGS` | Extra Cog options, e.g. `--platform-params=rotation=1` |

`uEnv.txt` on the same partition holds the device tree and kernel command line:
use `FDT=meson-sm1-x96-air-gbit.dtb` for the gigabit-ethernet version of the box.

## If it does not boot

- **Route B (default):** the Android U-Boot boots the kernel directly (`booti`).
- **Route A:** rename `u-boot.ext.off` to `u-boot.ext` on the card. The Android
  U-Boot then chainloads mainline U-Boot (built for `sei610`, also S905X3),
  which reads `extlinux/extlinux.conf`.
- A USB-serial adapter (3.3 V) on the board's UART pads shows the boot log
  (115200 baud); there is a login on `ttyAML0` (root, no password).

## Maintenance

- SSH as root with the keys from `x96-kiosk/local/authorized_keys` (gitignored, put your
  own public keys there before building; password login is off). Host keys are new on every boot (read-only root).
- Browser log: `/tmp/kiosk/cog.log`. Restart: `/etc/init.d/S90kiosk restart`.
- Root is read-only; for a quick change: `mount -o remount,rw /`.
