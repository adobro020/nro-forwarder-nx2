#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# NRO-Forwarder-NX2 — Phase 0: full file-level backup of the Switch 2 SD card to this Mac.
#
# Usage:  scripts/backup-sd.sh /Volumes/<SD_NAME> [dest_root]
#
# Reads the SD card only; it never writes to it. Copies every file to
# <dest_root>/<timestamp>/ (default dest_root: ./sd-backup, which is git-ignored), writes a SHA-256
# manifest of the SD contents, then verifies the copy against that manifest.
#
# Restore (any SD-only change in Phases 1-3): copy the affected files from the backup back onto the
# SD card, or for a full restore copy the whole backup folder's contents onto the card's root.
set -eu

usage() { echo "usage: $0 /Volumes/<SD_NAME> [dest_root]" >&2; exit 2; }
if [ $# -lt 1 ] || [ $# -gt 2 ]; then usage; fi

src=${1%/}
dest_root=${2:-sd-backup}

[ -d "$src" ] || { echo "error: '$src' is not a directory" >&2; exit 1; }
# Guard against backing up the wrong disk: a kaiHEN SD card has a kaihen/ folder at its root.
[ -d "$src/kaihen" ] || {
	echo "error: '$src/kaihen' not found; this does not look like the kaiHEN SD card" >&2; exit 1; }

stamp=$(date +%Y%m%d-%H%M%S)
dest="$dest_root/$stamp"
manifest="$dest_root/$stamp.SHA256SUMS"
mkdir -p "$dest"

# Free-space check (KiB).
need=$(du -sk "$src" 2>/dev/null | awk '{print $1}')
have=$(df -k "$dest" | awk 'NR==2 {print $4}')
if [ "$need" -ge "$have" ]; then
	echo "error: need ~${need} KiB, only ${have} KiB free at '$dest_root'" >&2; exit 1
fi

# macOS-managed metadata folders are skipped; they are not part of the card's real contents.
excludes="--exclude=/.Spotlight-V100 --exclude=/.fseventsd --exclude=/.Trashes --exclude=/.TemporaryItems"

echo "[1/3] copying $src -> $dest"
# shellcheck disable=SC2086
rsync -a $excludes "$src/" "$dest/"

echo "[2/3] hashing SD contents -> $manifest"
( cd "$src" && find . \( -path ./.Spotlight-V100 -o -path ./.fseventsd -o -path ./.Trashes \
	-o -path ./.TemporaryItems \) -prune -o -type f -print0 | sort -z |
	xargs -0 shasum -a 256 ) > "$manifest"

echo "[3/3] verifying backup against manifest"
manifest_abs=$(cd "$(dirname "$manifest")" && pwd)/$(basename "$manifest")
( cd "$dest" && shasum -a 256 --quiet -c "$manifest_abs" ) || {
	echo "error: backup does NOT match the SD card; do not rely on it" >&2; exit 1; }

files=$(wc -l < "$manifest" | tr -d ' ')
echo "OK: $files files backed up and verified."
echo "    backup:   $dest"
echo "    manifest: $manifest"
