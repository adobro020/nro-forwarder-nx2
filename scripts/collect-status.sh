#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# NRO-Forwarder-NX2 — copy the stack's on-SD diagnostic files to the Mac after a hardware test.
#
# Usage:  scripts/collect-status.sh /Volumes/<SD_NAME> [label]
#
# Reads the SD card only. Copies whichever known status/log files exist into
# device-logs/<timestamp>[-label]/ (git-ignored) and lists which ones were missing. Run it after
# every on-console test so the result note can quote exact device output.
set -eu

if [ $# -lt 1 ] || [ $# -gt 2 ]; then echo "usage: $0 /Volumes/<SD_NAME> [label]" >&2; exit 2; fi
src=${1%/}
label=${2:+-$2}
[ -d "$src/kaihen" ] || {
	echo "error: '$src/kaihen' not found; this does not look like the kaiHEN SD card" >&2; exit 1; }

out="device-logs/$(date +%Y%m%d-%H%M%S)$label"
mkdir -p "$out"

# path on SD                          what writes it
for f in \
	kaihen/layeredfs/status.txt \
	kaihen/forward-status.txt \
	kaihen/nro-cleanup.txt \
	kaihen/seedswap-sig-status.txt \
	kaihen/config/seedswap-sig.txt \
	kaihen/config/kaihen.ini \
	kaihen/forward.ini \
	config/seedswap/log.txt
do
	if [ -f "$src/$f" ]; then
		mkdir -p "$out/$(dirname "$f")"
		cp -p "$src/$f" "$out/$f"
		echo "  found    $f"
	else
		echo "  missing  $f"
	fi
done
echo "saved to $out"
