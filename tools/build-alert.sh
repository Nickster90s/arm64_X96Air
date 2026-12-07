#!/bin/bash
# Waits until the Buildroot build writes its "EXIT <code>" line, then alerts.
LOG="$(cd "$(dirname "$0")/.." && pwd)/output/build.log"
S=/usr/share/sounds/freedesktop/stereo

until grep -q '^EXIT ' "$LOG" 2>/dev/null; do sleep 30; done
code=$(grep '^EXIT ' "$LOG" | tail -1 | awk '{print $2}')

if [ "$code" = 0 ]; then
	notify-send -u critical "X96 Air build klaar" "output/images/sdcard.img staat klaar"
	for i in 1 2; do pw-play "$S/complete.oga"; done
	spd-say -l nl -w "De build voor de X96 Air is klaar"
else
	pkg=$(grep '>>> ' "$LOG" | tail -1 | sed 's/\x1b\[[0-9;]*m//g')
	notify-send -u critical "X96 Air build MISLUKT" "$pkg"
	for i in 1 2 3; do pw-play "$S/dialog-error.oga"; done
	spd-say -l nl -w "Let op, de build voor de X96 Air is mislukt"
fi
echo "alert done (exit $code)"
