#!/bin/sh
# Assembles the boot files and writes images/sdcard.img
set -e
BOARD_DIR="$(dirname "$0")"
BOOT_SRC="$BOARD_DIR/boot"

# Vendor U-Boot script images (comment lines stripped: old hush dislikes them)
for s in aml_autoscript s905_autoscript; do
	grep -v '^[[:space:]]*#' "$BOOT_SRC/$s.txt" > "$BINARIES_DIR/$s.cmd"
	"$HOST_DIR/bin/mkimage" -A arm -O linux -T script -C none -n "$s" \
		-d "$BINARIES_DIR/$s.cmd" "$BINARIES_DIR/$s" >/dev/null
done

cp "$BOOT_SRC/uEnv.txt" "$BOOT_SRC/kiosk.txt" "$BINARIES_DIR/"
rm -rf "$BINARIES_DIR/extlinux"
cp -r "$BOOT_SRC/extlinux" "$BINARIES_DIR/"

# Mainline U-Boot ships disabled; rename to u-boot.ext on the card to use it.
cp "$BINARIES_DIR/u-boot.bin" "$BINARIES_DIR/u-boot.ext.off"

support/scripts/genimage.sh -c "$BOARD_DIR/genimage.cfg"
