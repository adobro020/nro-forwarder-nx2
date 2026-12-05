#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# NRO-Forwarder-NX2 — host-side tests for scripts/backup-sd.sh and scripts/collect-status.sh,
# run against a fake SD card in a temp directory. No console or real SD card involved.
set -eu

repo=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

# Fake kaiHEN SD card, including a filename with spaces and a macOS metadata folder.
mkdir -p "$t/SD/kaihen/layeredfs" "$t/SD/kaihen/config" "$t/SD/switch/my app" "$t/SD/.fseventsd" "$t/notsd"
echo "level 3" > "$t/SD/kaihen/layeredfs/status.txt"
echo "[layeredfs]" > "$t/SD/kaihen/config/kaihen.ini"
head -c 100000 /dev/urandom > "$t/SD/switch/my app/a b.nro"
echo junk > "$t/SD/.fseventsd/junk"

echo "== backup succeeds and verifies"
out=$("$repo/scripts/backup-sd.sh" "$t/SD" "$t/bk")
echo "$out"
echo "$out" | grep -q "OK: 3 files backed up and verified." || fail "expected 3 verified files"
b=$(find "$t/bk" -mindepth 1 -maxdepth 1 -type d)
cmp "$t/SD/switch/my app/a b.nro" "$b/switch/my app/a b.nro" || fail "copy differs"
[ ! -e "$b/.fseventsd" ] || fail "macOS metadata folder was copied"

echo "== corrupted backup fails verification"
echo corrupt >> "$b/switch/my app/a b.nro"
if (cd "$b" && shasum -a 256 --quiet -c "$t"/bk/*.SHA256SUMS) >/dev/null 2>&1; then
	fail "corrupted backup passed verification"
fi

echo "== non-kaiHEN disk is refused"
if "$repo/scripts/backup-sd.sh" "$t/notsd" "$t/bk2" 2>/dev/null; then fail "wrong disk accepted"; fi
[ ! -e "$t/bk2" ] || fail "wrong disk run created output"

echo "== backup never writes to the SD card"
before=$(cd "$t/SD" && find . | sort | shasum -a 256)
"$repo/scripts/backup-sd.sh" "$t/SD" "$t/bk3" >/dev/null
after=$(cd "$t/SD" && find . | sort | shasum -a 256)
[ "$before" = "$after" ] || fail "SD card tree changed"

echo "== collect-status copies present files"
(cd "$t" && "$repo/scripts/collect-status.sh" "$t/SD" ci)
logs=$(find "$t/device-logs" -mindepth 1 -maxdepth 1 -type d -name '*-ci')
[ -f "$logs/kaihen/layeredfs/status.txt" ] || fail "status.txt not collected"
[ -f "$logs/kaihen/config/kaihen.ini" ] || fail "kaihen.ini not collected"

echo "ALL TESTS PASSED"
