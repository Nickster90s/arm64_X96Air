# arm64_X96Air — minimal kiosk Linux for the X96 Air

A tiny, read-only Linux image for the **X96 Air** Android TV box
(Amlogic **S905X3**, 4× Cortex-A55, Mali-G31) that boots straight into a
full-screen web page. Built with [Buildroot](https://buildroot.org).

Intended use: a wall screen / dashboard on a TV, showing one web page all day.

> **Status:** work in progress, **not yet tested on hardware**. Expect the boot chain to
> need tuning on the first box; see [Troubleshooting](#troubleshooting).

## Features

- **Fast and small:** no X11, no Wayland compositor, no systemd. The browser
  ([Cog](https://github.com/Igalia/cog) / [WPE WebKit](https://wpewebkit.org) 2.50)
  draws directly on the HDMI output via DRM/KMS.
- **GPU accelerated:** Mesa 26 with the open-source **Panfrost** driver.
- **Power-cut safe:** the root filesystem is mounted read-only; runtime state
  lives in RAM.
- **Android untouched:** the image runs from an SD card. Without the card the box
  boots Android from eMMC as before.
- **Per-box settings in a text file** (`kiosk.txt`) on the SD card's FAT
  partition, editable from Windows, macOS or Linux.
- **Self-healing:** the browser is restarted if it crashes; the clock is set
  over NTP at boot (the box has no RTC battery, and HTTPS needs the right time).
- **Maintenance over SSH** (key-only, optional).

| Component | Version |
|---|---|
| Buildroot | 2026.11 |
| Linux (mainline) | 6.18.15 (`meson-sm1-x96-air.dtb`, `meson-sm1-x96-air-gbit.dtb`) |
| Mesa | 26.2 (Panfrost) |
| WPE WebKit / Cog | 2.50 / 0.18 |
| U-Boot (optional chainload) | 2026.01, `sei610` |
| Toolchain | Bootlin aarch64 glibc (prebuilt) |

## Quick start

Requirements: a Linux x86_64 build machine with the
[usual Buildroot dependencies](https://buildroot.org/downloads/manual/manual.html#requirement),
~30 GB free disk space and time: the first build compiles WebKit (1–2 h on 12 cores).

```sh
git clone git@github.com:Nickster90s/arm64_X96Air.git
cd arm64_X96Air
git clone --depth 1 --branch 2026.11 https://gitlab.com/buildroot.org/buildroot.git buildroot

# Optional: SSH public keys to bake into the image (gitignored)
mkdir -p x96-kiosk/local
cat ~/.ssh/id_ed25519.pub > x96-kiosk/local/authorized_keys

make -C buildroot BR2_EXTERNAL=$PWD/x96-kiosk O=$PWD/output x96air_kiosk_defconfig
make -C buildroot O=$PWD/output
```

The result is `output/images/sdcard.img`.

### Write the SD card or USB stick

The same image works on an SD card and on a USB stick (≥ 1 GB).

```sh
lsblk                       # find your card/stick, e.g. /dev/sdX — double-check!
sudo dd if=output/images/sdcard.img of=/dev/sdX bs=4M conv=fsync status=progress
```

Or use a GUI: GNOME Disks → select the device → ⋮ → *Restore Disk Image…*,
balenaEtcher, or Raspberry Pi Imager (*Use custom*). Don't copy the `.img` as a file.

Open the `X96BOOT` partition and edit `kiosk.txt`:

```ini
URL=https://your-server.lan/your/page
NTP=pool.ntp.org
COG_ARGS=""
```

For the gigabit-ethernet variant of the box, set
`FDT=meson-sm1-x96-air-gbit.dtb` in `uEnv.txt`.

### First boot (once per box)

The Android bootloader has to be told once to look at the SD card:

1. Unplug the power and insert the SD card.
2. Press and hold the reset button inside the AV jack with a toothpick.
3. Plug in the power, keep holding for ~5–10 s until the logo changes, then release.
4. The box runs `aml_autoscript`, stores the new boot order and reboots by itself.

After that the box boots from SD or USB whenever one is inserted (SD first).
Whether the vendor bootloader reads `aml_autoscript` from USB during activation
differs per box; if it doesn't, activate once with an SD card.

## How it boots

```
vendor U-Boot (eMMC, untouched)
  └─ s905_autoscript (SD, else USB)
       ├─ Route A: u-boot.ext present → mainline U-Boot → extlinux/extlinux.conf
       └─ Route B (default): uEnv.txt → booti Image + DTB
            └─ Linux 6.18 (root=PARTUUID=58393641-02, read-only)
                 └─ BusyBox init → eudev → network (DHCP) → S90kiosk
                      └─ NTP → cog -P drm "$URL"   (restarted on exit)
```

## Troubleshooting

- **Nothing happens / boots Android:** redo the toothpick activation; try another
  SD card (some boxes are picky); make sure the card is in before power-on.
- **Stuck at the logo:** try Route A: rename `u-boot.ext.off` to `u-boot.ext`
  on the `X96BOOT` partition.
- **See what is going on:** connect a 3.3 V USB-UART to the board's serial pads
  (115200 8N1). Console is `ttyAML0`; log in as `root` (no password, serial only).
- **On the box:** browser log in `/tmp/kiosk/cog.log`, restart with
  `/etc/init.d/S90kiosk restart`, temporary changes after `mount -o remount,rw /`.

## Repository layout

```
x96-kiosk/                       BR2_EXTERNAL tree (all project files)
├── configs/x96air_kiosk_defconfig
├── board/x96air/
│   ├── boot/                    files for the FAT boot partition
│   ├── rootfs-overlay/          /etc/init.d/S90kiosk
│   ├── busybox.fragment
│   ├── post-build.sh
│   ├── post-image.sh
│   └── genimage.cfg
├── local/                       (gitignored) authorized_keys
└── README.md                    detailed usage notes
CLAUDE.md                        notes for Claude Code (AI assistant) working on this repo
```

`buildroot/` and `output/` are not part of the repository.
