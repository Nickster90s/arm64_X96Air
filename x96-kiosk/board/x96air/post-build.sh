#!/bin/sh
# $1 = target dir
set -e
TARGET_DIR="$1"
EXTERNAL_DIR="$(dirname "$0")/../.."

# Lower bound for the clock (no RTC battery); see S90kiosk.
date +%s > "$TARGET_DIR/etc/build-time"

chmod 0755 "$TARGET_DIR/etc/init.d/S90kiosk"

# SSH keys are private to the builder: x96-kiosk/local/authorized_keys
# (gitignored). Without it, SSH login is impossible (password login is off).
if [ -f "$EXTERNAL_DIR/local/authorized_keys" ]; then
	install -d -m 0700 "$TARGET_DIR/root/.ssh"
	install -m 0600 "$EXTERNAL_DIR/local/authorized_keys" "$TARGET_DIR/root/.ssh/authorized_keys"
else
	echo "post-build: no x96-kiosk/local/authorized_keys, image has no SSH keys" >&2
	rm -f "$TARGET_DIR/root/.ssh/authorized_keys"
fi
