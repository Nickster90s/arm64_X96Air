#!/bin/bash
# Live checklist of the Buildroot build: which packages are done, which one is
# running, which are still to come (in build order).
#   tools/build-status.sh          print once
#   tools/build-status.sh --watch  refresh every 10 s (Ctrl+C to stop)
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/output"
LOG="$OUT/build.log"
CACHE="$OUT/.build-status"
HEAVY=" host-llvm host-clang wpewebkit linux mesa3d host-mesa3d icu "

prepare() {
	# Package metadata is static for a given .config: compute it once.
	if [ ! -s "$CACHE.tsv" ] || [ "$OUT/.config" -nt "$CACHE.tsv" ]; then
		make -C "$ROOT/buildroot" O="$OUT" -s show-build-order 2>/dev/null | tr ' ' '\n' | grep . > "$CACHE.order"
		make -C "$ROOT/buildroot" O="$OUT" -s show-info 2>/dev/null > "$CACHE.json"
		# name <TAB> stamp_dir <TAB> final stamp
		while read -r p; do
			jq -r --arg p "$p" --arg out "$OUT" '.[$p] // empty | select(.virtual == false) |
				[$p, ($out + "/" + .stamp_dir),
				 (if .type == "host" then ".stamp_host_installed"
				  elif .install_target then ".stamp_target_installed"
				  elif .install_staging then ".stamp_staging_installed"
				  else ".stamp_images_installed" end)] | @tsv' "$CACHE.json"
		done < "$CACHE.order" > "$CACHE.tsv"
	fi
}

show() {
	local cur step total=0 done=0 rows=() name sdir stamp mark
	cur=$(grep '>>> ' "$LOG" 2>/dev/null | tail -1 | sed 's/\x1b\[[0-9;]*m//g; s/^>>> //')
	step=${cur#* * }
	cur=${cur%% *}
	while IFS=$'\t' read -r name sdir stamp; do
		total=$((total + 1))
		if [ -e "$sdir/$stamp" ]; then
			done=$((done + 1)); mark="✅"
		elif [ "$name" = "$cur" ]; then
			mark="⏳"
		else
			mark="⬜"
		fi
		[[ "$HEAVY" == *" $name "* ]] && name="$name ★"
		rows+=("$mark $name")
	done < "$CACHE.tsv"

	local pct=$((done * 100 / total)) bar
	bar=$(printf '%*s' $((pct / 4)) '' | tr ' ' '#')
	printf 'X96 Air build   %s   [%-25s] %d/%d pakketten (%d%%)\n' "$(date +%H:%M:%S)" "$bar" "$done" "$total" "$pct"
	if grep -q '^EXIT 0' "$LOG" 2>/dev/null; then
		echo "✅ KLAAR: $OUT/images/sdcard.img"
	elif grep -q '^EXIT ' "$LOG" 2>/dev/null; then
		echo "❌ MISLUKT bij: $cur ($step)"
	else
		echo "⏳ Nu: $cur — $step"
	fi
	echo "★ = zwaar pakket   load: $(cut -d' ' -f1-3 /proc/loadavg)"
	echo
	printf '%s\n' "${rows[@]}" | column -c "${COLUMNS:-$(tput cols 2>/dev/null || echo 120)}"
	echo
	if [ -s "$OUT/images/sdcard.img" ] && grep -q '^EXIT 0' "$LOG" 2>/dev/null; then
		echo "✅ SD-image"
	else
		echo "⬜ SD-image (rootfs + genimage)"
	fi
}

prepare
if [ "${1:-}" = "--watch" ]; then
	while true; do
		out=$(show)
		clear
		printf '%s\n' "$out"
		grep -q '^EXIT ' "$LOG" 2>/dev/null && break
		sleep 10
	done
else
	show
fi
