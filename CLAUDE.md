# X96 Air kiosk — Buildroot

## ⛔ RULE #1 — Git remotes and privacy

- **The only repo for this project is `git@github.com:Nickster90s/arm64_X96Air.git`** (`origin`).
  Never push, commit or open PRs/issues anywhere else. `CLAUDE.local.md` names repos that
  are strictly off-limits.
- **This repo is PUBLIC.** Never commit personal or company details: names, e-mail
  addresses, SSH keys, internal hostnames/IPs, tokens, URLs of private services, or the
  names of other (private) repos. Private things go in gitignored files:
  `CLAUDE.local.md`, `.claude/settings.local.json`, `.claude/local/`, `x96-kiosk/local/`.
  Check `git diff --cached` for such details before every commit.
- Commits use the GitHub noreply identity (repo-local git config):
  `Nickster90s <76211945+Nickster90s@users.noreply.github.com>`.
- Guards (local, untracked — do not remove or weaken them):
  1. PreToolUse hook `.claude/local/guard-repo.sh`, wired in `.claude/settings.local.json`
  2. `permissions.deny` rules in `.claude/settings.local.json`
  3. `.git/hooks/pre-push` refuses every push target except `Nickster90s/arm64_X96Air`
- Commit/push only when the user asks.

> NL: Alleen pushen naar `Nickster90s/arm64_X96Air`. De repo is openbaar: geen persoonlijke
> of bedrijfsgegevens committen.

## What this is

Minimal Linux for the **X96 Air** TV box (Amlogic **S905X3**, 4× Cortex-A55, Mali-G31)
that boots straight into a full-screen browser, showing a read-only **wall screen**
web page (Tailwind v4 + socket.io; details of the actual page in `CLAUDE.local.md`).

Goals, in order: boots reliably → boots fast → minimal → survives power cuts.

Stack (Buildroot **2026.11**):
- Kernel mainline **6.18.15**, arm64 defconfig, DTBs `amlogic/meson-sm1-x96-air` and `-gbit`
- Mesa **26.2** with **Panfrost** (GPU), meson DRM for HDMI
- **Cog 0.18 / WPE WebKit 2.50**, no X11. Two display paths (`CURSOR=` in `kiosk.txt`):
  straight on DRM (`cog -P drm`, default) or inside **cage 0.3 / wlroots 0.20** (`cog -P wl`)
  for a visible mouse pointer
- BusyBox init, eudev, glibc (Bootlin external toolchain), dropbear (key-only SSH)
- **Read-only root** (ext4). Writable state only in tmpfs (`/tmp`, `/run`)
- Chromium was considered and rejected: heavier, slower to boot, not needed for the board page.
  Camera barcode scanning (`BarcodeDetector`, used on `/station`) does not exist on Linux anyway.

## Layout

```
arm64/
├── CLAUDE.md
├── buildroot/            # Buildroot 2026.11 checkout (gitignored, see "Setup")
├── output/               # O= build dir (gitignored); images in output/images/
├── x96-kiosk/            # BR2_EXTERNAL tree (name X96KIOSK) — all our work lives here
│   ├── README.md         # user-facing: flashing, first boot, settings
│   ├── external.mk       # per-package job limits for heavy C++ packages
│   ├── configs/x96air_kiosk_defconfig
│   └── board/x96air/
│       ├── boot/         # files for the FAT boot partition (source form)
│       │   ├── aml_autoscript.txt   # one-time activation (toothpick method)
│       │   ├── s905_autoscript.txt  # every boot: chainload u-boot.ext or booti directly
│       │   ├── uEnv.txt             # FDT= and APPEND= (kernel cmdline)
│       │   ├── extlinux/extlinux.conf  # only used by chainloaded mainline U-Boot
│       │   └── kiosk.txt            # URL=, NTP=, COG_ARGS= (edited per box by the user)
│       ├── rootfs-overlay/
│       │   └── etc/init.d/S90kiosk  # mounts /boot, sets clock, runs cog in a restart loop
│       ├── busybox.fragment  # enables ntpd, timeout
│       ├── post-build.sh     # writes /etc/build-time, installs local/authorized_keys
│       ├── post-image.sh     # mkimage the scripts, copy boot files, genimage
│       └── genimage.cfg      # sdcard.img: MBR, disk-signature 0x58393641
├── x96-kiosk/local/      # gitignored: authorized_keys (SSH public keys baked into the image)
├── CLAUDE.local.md       # gitignored: private notes (forbidden repos, real URLs)
└── .claude/              # gitignored local/ + settings.local.json (repo guard hook)
```

## Setup (fresh clone)

```sh
git clone --depth 1 --branch 2026.11 https://gitlab.com/buildroot.org/buildroot.git buildroot
make -C buildroot BR2_EXTERNAL=$PWD/x96-kiosk O=$PWD/output x96air_kiosk_defconfig
git config user.name Nickster90s
git config user.email 76211945+Nickster90s@users.noreply.github.com
# put SSH public keys in x96-kiosk/local/authorized_keys
# re-create the local guards (see Rule #1)
```

## Build

```sh
make -C buildroot O=$PWD/output                 # full build; first run ~1–2 h (WebKit)
make -C buildroot O=$PWD/output > output/build.log 2>&1   # what Claude uses (run in background)
```

- Run long builds with `run_in_background`, log to `output/build.log`; never poll in a loop.
- **Memory limits parallelism.** The build machine has 12 threads but only 16 GB RAM.
  WebKit and LLVM/Clang C++ units take up to ~3 GB each: `-j13` swapped the machine to a
  crawl and `-j6` still ran out of memory late in WebKit. So:
  - `BR2_JLEVEL=8` (defconfig) for everything else;
  - `X96_HEAVY_JOBS = 4` in `x96-kiosk/external.mk` for wpewebkit, host-llvm and host-clang
    (appended as a native `-j` after `--`; ninja and make use the last `-j`).
  Don't raise these. A new heavy C++ package gets added to `external.mk` the same way
  (ninja backend: `<PKG>_BUILD_OPTS += -- -jN`; make backend: `<PKG>_MAKE_OPTS += -jN`).
- If memory runs low during a build, Claude Code kills the background build: stop
  (SIGINT to the make process group) and resume with `make ... BR2_JLEVEL=<n>`; nothing is lost.
- `tools/build-status.sh [--watch]` shows a live checklist of the build (✅/⏳/⬜ per package).
- After changing only files under `board/x96air/boot/` or `post-image.sh`: just re-run `make` (post-image runs every time).
- After changing `rootfs-overlay/` or `post-build.sh`: re-run `make` (target is re-assembled).
- After changing the defconfig: `make ... x96air_kiosk_defconfig` again, then `make`.
  Package option changes usually need `make <pkg>-dirclean` first.
- Save menuconfig changes back with `make -C buildroot O=$PWD/output savedefconfig`.
- Never `make clean` without asking: it throws away hours of WebKit build (ccache helps but not fully).

Output: `output/images/sdcard.img`. Flashing (`dd` to an SD card) is done by the user:
never run `dd`/`wipefs`/`mkfs` on a block device yourself.

## Boot chain (the risky part)

The box keeps its **Android vendor U-Boot** on eMMC; we never touch the eMMC.

1. **Activation, once per box:** hold the reset button in the AV jack while powering on →
   vendor U-Boot runs `aml_autoscript` from SD → rewrites its env so it tries
   `s905_autoscript` on SD/USB first, then falls back to Android.
2. **Every boot:** `s905_autoscript`
   - **Route A:** if `u-boot.ext` exists → load at `0x1000000`, `go` → mainline U-Boot
     (`sei610_defconfig`, also S905X3) → `extlinux/extlinux.conf`.
   - **Route B (default):** read `uEnv.txt` from SD (`mmc 0`), else USB (`usb 0-3`), load `Image` @ `0x08000000` and `$FDT` @ `0x04000000`, `booti`.
   - Mainline U-Boot ships as `u-boot.ext.off`; the user renames it to try Route A.
3. Script files are compiled with `mkimage -T script` in `post-image.sh`;
   comment lines are stripped first (old vendor hush).
4. Root is found by `root=PARTUUID=58393641-02` (MBR disk signature from `genimage.cfg`).
   Keep the disk signature, `uEnv.txt`, `extlinux.conf` and `S90kiosk` in sync.

Status (2026-12-08): **works on hardware.** Tested on one X96 Air, gigabit variant,
booting from a USB stick via Route B. Not tested: SD card, 100M variant, Route A.

Lessons from the first hardware test (all fixed in the image):
- The box is the **gbit variant** (RTL8211F): with the non-gbit DTB the internal PHY
  never gets a carrier. Default DTB is now `-gbit`.
- eudev renamed `eth0` to `enx<MAC>` → no DHCP. Fixed with `net.ifnames=0` +
  `/etc/udev/rules.d/80-net-name-slot.rules -> /dev/null`.
- `/boot` must exist in the rootfs (read-only root, mkdir fails at runtime).
- Cog DRM `renderer=modeset` fails on meson ("failed to create framebuffer: Invalid
  argument"); `renderer=gles` works.
- A 4K TV prefers 3840x2160@30 → sluggish. `COG_PLATFORM_DRM_MODE_MAX` (DRM path) /
  `wlr-randr` (cage path) cap it; `COG_PLATFORM_DRM_VIDEO_MODE` doesn't take `@60`.
- WebKit needs `glib-networking` for HTTPS ("TLS support is not available") and
  `xkeyboard-config` for keyboard input.
- **No hardware cursor:** meson has no cursor plane, the overlay plane is YUV-only and
  below the primary. Visible pointer only via cage (wlroots software cursor).
- Performance: Mali-G31 MP1 (one shader core) runs at max clock while rendering 1080p;
  interactive use feels sluggish, a static wall screen is fine. 720p halves GPU work.

## Runtime (on the box)

- `S90kiosk`: mounts the FAT partition read-only at `/boot`, reads `kiosk.txt`
  (CRLF tolerated; it is sourced as shell), sets clock ≥ build time then NTP (TLS needs
  it, there is no RTC battery), then runs the browser in a restart loop:
  - `CURSOR=0`: `cog -P drm --platform-params=renderer=gles`, `COG_PLATFORM_DRM_MODE_MAX=$SCREEN`
  - `CURSOR=1`: `cage -d -s -- /usr/libexec/kiosk-cage-session` (sets the mode with
    `wlr-randr`, then `cog -P wl`); `LIBSEAT_BACKEND=builtin`, `WLR_NO_HARDWARE_CURSORS=1`
  - `DEBUG=1`: copies `cog.log`, `dmesg`, `/var/log/messages`, status to `/boot/debug/`
    every 10 s for 5 min (remounts `/boot` rw for that).
- Logs: `/tmp/kiosk/cog.log`. Restart: `/etc/init.d/S90kiosk restart`.
- SSH: root, key-only (dropbear). Host keys regenerate every boot (read-only root):
  use `-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null`.
- Inspect a running cage session: `XDG_RUNTIME_DIR=/tmp/kiosk/xdg WAYLAND_DISPLAY=wayland-0 wlr-randr`.
- DRM state: `mount -t debugfs none /sys/kernel/debug; cat /sys/kernel/debug/dri/*/state`.
- tty2 login (Ctrl+Alt+F2), root without password: test only, lock down before deployment.
- Temporary changes on a box: `mount -o remount,rw /`. Lasting changes go in this repo.
- Editing files on the user's stick: back up first (`cp -p f f.bak`), change only the
  needed line, show the diff, `sync`, then `udisksctl unmount` + `power-off`. Never
  delete files on it (rename instead), never `dd` to it (the user flashes).

## Planned

- **Audio over HDMI** for sound effects and notification sounds from the page (Web Audio
  / `AudioContext`, `<audio>`). The kernel side is already in the X96 Air DTB (TDM-B →
  tohdmitx → HDMI). Needed: `BR2_PACKAGE_WPEWEBKIT_MULTIMEDIA` (GStreamer + ALSA sink),
  `alsa-utils` for testing (`speaker-test -D hw:0`). Verify `CONFIG_SND_MESON_G12A_TOHDMITX`
  in the built kernel config.
- Analog AV jack: not wired in the mainline X96 Air DTB. Would need a DTS patch
  (enable `acodec` + `toacodec`, template: `meson-sm1-bananapi-m5.dts`); an amp/mute
  GPIO may exist and is unknown. Low priority: HDMI audio is enough for now.
- **Smaller image:** squashfs root (~300 → ~60 MB), drop the udev hwdb (18 MB), smaller
  boot partition, own kernel config for SM1 only (kernel 39 → ~12 MB, modules 80 → ~5 MB,
  faster boot). Do the low-risk steps first; test each on the box.
- **Install to eMMC** (like Armbian's `install-aml.sh`): keep the vendor bootloader and
  its env area, back up the whole eMMC first; `aml_autoscript` already tries
  `emmc_autoscript`.
- Root password / tty2 lockdown before deployment.

## Conventions

- All project changes go into `x96-kiosk/`; **never modify files inside `buildroot/`**
  (use BR2_EXTERNAL, fragments, overlays, patches dirs instead).
- Shell scripts on the target are POSIX `sh` (BusyBox ash): no bashisms.
- The user speaks Dutch; reply in Dutch. Code, comments and commit messages in English.
- Keep `x96-kiosk/README.md` (user-facing) in step with behaviour changes.
