# arm64_X96Air — minimal kiosk Linux for the X96 Air

A small, read-only Linux image for the **X96 Air** Android TV box
(Amlogic **S905X3**, 4× Cortex-A55, Mali-G31) that boots straight into a
full-screen web page. Built with [Buildroot](https://buildroot.org).

Intended use: a wall screen / dashboard on a TV, showing one web page all day.

## Status (2026-12-08)

**Works on real hardware** (X96 Air, gigabit-ethernet variant, booting from a USB stick):

| | |
|---|---|
| ✅ Boot | vendor U-Boot → `s905_autoscript` → mainline kernel (Route B, no chainload needed) |
| ✅ Boot media | USB stick tested; SD card uses the same image |
| ✅ Display | HDMI at 1920×1080 @ 60 Hz (capped; a 4K TV would otherwise get 3840×2160 @ 30 Hz) |
| ✅ GPU | Panfrost (Mesa) on the Mali-G31 |
| ✅ Network | gigabit ethernet (RTL8211F, `meson-sm1-x96-air-gbit.dtb`), DHCP, DNS, NTP |
| ✅ Browser | WPE WebKit 2.50 / Cog 0.18, HTTPS pages load |
| ✅ Input | USB keyboard and mouse; visible mouse pointer with `CURSOR=1` (see below) |
| ✅ Maintenance | SSH (key-only), login on tty2, debug logs written to the boot partition |
| ⬜ Not tested | SD card boot, 100 Mbit variant, Route A (mainline U-Boot chainload), touch screens |
| ⬜ Planned | audio over HDMI, smaller image (squashfs, trimmed kernel), installing to eMMC |

**Performance:** fine for a mostly static wall screen. Interactive use (scrolling,
typing) feels sluggish: the Mali-G31 in the S905X3 has a single shader core and runs
at its maximum clock while rendering a 1080p page. 1280×720 (`SCREEN=1280x720@60`)
takes about half the GPU work. This SoC is built for video decoding, not for fast
web rendering; for a snappy interactive screen, a small x86 PC is a better fit.

## Features

- **No X11, no systemd.** BusyBox init; the browser
  ([Cog](https://github.com/Igalia/cog) / [WPE WebKit](https://wpewebkit.org))
  runs either straight on DRM/KMS, or inside the tiny
  [cage](https://github.com/cage-kiosk/cage) compositor when a mouse pointer is wanted.
- **GPU accelerated:** Mesa 26 with the open-source **Panfrost** driver.
- **Power-cut safe:** the root filesystem is mounted read-only; runtime state
  lives in RAM.
- **Android untouched:** the image runs from an SD card or USB stick. Without it the
  box boots Android from eMMC as before.
- **Per-box settings in a text file** (`kiosk.txt`) on the FAT partition,
  editable from Windows, macOS or Linux.
- **Self-healing:** the browser is restarted if it exits; the clock is set over NTP
  at boot (the box has no RTC battery, and HTTPS needs the right time).

| Component | Version |
|---|---|
| Buildroot | 2026.11 |
| Linux (mainline) | 6.18.15 (`meson-sm1-x96-air-gbit.dtb` default, `meson-sm1-x96-air.dtb`) |
| Mesa | 26.2 (Panfrost) |
| WPE WebKit / Cog | 2.50 / 0.18 |
| cage / wlroots | 0.3.1 / 0.20 (only with `CURSOR=1`) |
| U-Boot (optional chainload) | 2026.01, `sei610` |
| Toolchain | Bootlin aarch64 glibc (prebuilt) |

## Quick start

Requirements: a Linux x86_64 build machine with the
[usual Buildroot dependencies](https://buildroot.org/downloads/manual/manual.html#requirement),
~30 GB free disk space, and time: the first build compiles LLVM/Clang (host tools for
Mesa) and WebKit, several hours on a laptop.

**RAM:** WebKit and LLVM compile units take up to ~3 GB each. The defconfig runs 8
jobs, but only 4 for those packages (`x96-kiosk/external.mk`). With 16 GB RAM, add
swap before the first build.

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

The result is `output/images/sdcard.img` (900 MiB, mostly empty partition space).
`tools/build-status.sh --watch` shows a live per-package checklist during the build.

### Write the SD card or USB stick

The same image works on an SD card and on a USB stick (≥ 1 GB).

```sh
lsblk                       # find your card/stick, e.g. /dev/sdX — double-check!
sudo dd if=output/images/sdcard.img of=/dev/sdX bs=4M conv=fsync status=progress
```

Or use a GUI: GNOME Disks → select the device → ⋮ → *Restore Disk Image…*,
balenaEtcher, or Raspberry Pi Imager (*Use custom*). Don't copy the `.img` as a file.

Then open the `X96BOOT` partition and edit `kiosk.txt` (see [Settings](#settings)).

### First boot (once per box)

The Android bootloader has to be told once to look at the SD card / USB stick:

1. Unplug the power and insert the card or stick.
2. Press and hold the reset button inside the AV jack with a toothpick.
3. Plug in the power, keep holding for ~5–10 s until the logo changes, then release.
4. The box runs `aml_autoscript`, stores the new boot order and reboots by itself.

After that the box boots from SD or USB whenever one is inserted (SD first).
Whether the vendor bootloader reads `aml_autoscript` from USB during activation
differs per box; if it doesn't, activate once with an SD card.

## Settings

`kiosk.txt` on the `X96BOOT` partition:

| Key | Default | Meaning |
|---|---|---|
| `URL` | — | Page to show |
| `NTP` | `pool.ntp.org` | Time server |
| `SCREEN` | `1920x1080@60` | Highest video mode. Empty = the TV's preferred mode (4K TVs: 3840×2160 @ 30 Hz, sluggish) |
| `CURSOR` | `0` | `1`: run inside cage, with a visible mouse pointer. `0`: Cog straight on DRM, a bit faster, mouse works but is invisible |
| `COG_ARGS` | empty | Extra Cog options, e.g. `--ignore-tls-errors` for a self-signed certificate |
| `DEBUG` | `0` | `1`: write logs to `debug/` on this partition every 10 s for 5 minutes |

`uEnv.txt` on the same partition holds the device tree and kernel command line.
The default is the gigabit-ethernet variant; for the 100 Mbit variant set
`FDT=meson-sm1-x96-air.dtb`. To see kernel messages on the TV, replace
`quiet loglevel=3` by `console=tty1 loglevel=7`.

**Why no pointer without cage:** the meson display engine has no hardware cursor
plane (its overlay plane only takes YUV video formats), so Cog's DRM platform cannot
show a pointer. cage (wlroots) draws a software cursor instead.

## How it boots

```
vendor U-Boot (eMMC, untouched)
  └─ s905_autoscript (SD, else USB)
       ├─ Route A: u-boot.ext present → mainline U-Boot → extlinux/extlinux.conf
       └─ Route B (default): uEnv.txt → booti Image + DTB
            └─ Linux 6.18 (root=PARTUUID=58393641-02, read-only, net.ifnames=0)
                 └─ BusyBox init → eudev → network (DHCP on eth0) → S90kiosk
                      ├─ mount X96BOOT on /boot, read kiosk.txt
                      ├─ NTP
                      └─ CURSOR=0: cog -P drm (renderer=gles)          ┐ restarted
                         CURSOR=1: cage → wlr-randr → cog -P wl        ┘ on exit
```

## Troubleshooting

- **Boots Android:** redo the toothpick activation (with an SD card if a USB stick
  does nothing); make sure the card/stick is in before power-on.
- **Stuck at the logo:** try Route A: rename `u-boot.ext.off` to `u-boot.ext`
  on the `X96BOOT` partition.
- **Only a blinking cursor:** Linux runs but the browser shows nothing. Set
  `DEBUG=1` in `kiosk.txt`, boot, wait 2 minutes, then read `debug/` on a PC
  (`cog.log`, `dmesg.txt`, `messages.txt`, `status.txt`).
- **No network:** check the device tree (gigabit vs 100 Mbit variant, see above).
  `status.txt` in the debug logs shows whether `eth0` has a carrier and an address.
- **On the box:** log in on tty2 (Ctrl+Alt+F2, `root`, no password; with `CURSOR=1`
  only) or over SSH. Browser log `/tmp/kiosk/cog.log`, restart with
  `/etc/init.d/S90kiosk restart`, temporary changes after `mount -o remount,rw /`.
- **Serial console:** 3.3 V USB-UART on the board's pads, 115200 8N1, `ttyAML0`.

> **Security note:** root has no password (tty2 and serial). Fine on a test bench;
> lock it down before putting a box where others can plug in a keyboard.

## Repository layout

```
x96-kiosk/                       BR2_EXTERNAL tree (all project files)
├── configs/x96air_kiosk_defconfig
├── external.mk                  per-package job limits for heavy C++ packages
├── board/x96air/
│   ├── boot/                    files for the FAT boot partition
│   ├── rootfs-overlay/          /etc/init.d/S90kiosk, /usr/libexec/kiosk-cage-session
│   ├── busybox.fragment
│   ├── post-build.sh
│   ├── post-image.sh
│   └── genimage.cfg
├── local/                       (gitignored) authorized_keys
└── README.md                    short usage notes
tools/
├── build-status.sh              live build checklist
└── build-alert.sh               sound + spoken message when the build ends
CLAUDE.md                        notes for Claude Code (AI assistant) working on this repo
```

`buildroot/` and `output/` are not part of the repository.
