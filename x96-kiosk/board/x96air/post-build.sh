#!/bin/sh
# $1 = target dir
set -e
TARGET_DIR="$1"
EXTERNAL_DIR="$(dirname "$0")/../.."

# Lower bound for the clock (no RTC battery); see S90kiosk.
date +%s > "$TARGET_DIR/etc/build-time"

chmod 0755 "$TARGET_DIR/etc/init.d/S90kiosk" "$TARGET_DIR/usr/libexec/kiosk-cage-session"

# Mount point for the FAT boot partition (root is read-only at runtime).
mkdir -p "$TARGET_DIR/boot"

# Keep the kernel's interface names (eth0): eudev would rename the NIC to
# enx<MAC>, and /etc/network/interfaces only configures eth0. Also set
# net.ifnames=0 on the kernel command line; this mask covers both.
mkdir -p "$TARGET_DIR/etc/udev/rules.d"
ln -sf /dev/null "$TARGET_DIR/etc/udev/rules.d/80-net-name-slot.rules"

# Login on tty2 (Ctrl+Alt+F2 with a USB keyboard) for debugging on the box.
# NOTE: root has no password; lock this down before real deployment.
grep -q '^tty2::' "$TARGET_DIR/etc/inittab" ||
	sed -i '/GENERIC_SERIAL$/a tty2::respawn:/sbin/getty 0 tty2 linux # X96KIOSK_TTY2' "$TARGET_DIR/etc/inittab"

# SSH keys are private to the builder: x96-kiosk/local/authorized_keys
# (gitignored). Without it, SSH login is impossible (password login is off).
if [ -f "$EXTERNAL_DIR/local/authorized_keys" ]; then
	install -d -m 0700 "$TARGET_DIR/root/.ssh"
	install -m 0600 "$EXTERNAL_DIR/local/authorized_keys" "$TARGET_DIR/root/.ssh/authorized_keys"
else
	echo "post-build: no x96-kiosk/local/authorized_keys, image has no SSH keys" >&2
	rm -f "$TARGET_DIR/root/.ssh/authorized_keys"
fi
