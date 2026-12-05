# Phase 0 — Pre-flight, safety net, and backups

Nothing on the console changes in this phase. It sets up the recovery path and backups that every later
phase's rollback depends on. **All items are done by you on the real console or Mac; record the results
in the table at the bottom.** Phase 1 does not start until every required box is ticked.

Labels: **VERIFIED** = read in source or seen on your device · **ASSUMED** = not yet confirmed.

---

## 1. Console state: firmware, kaiHEN, offline

- [ ] **Firmware is 23.0.1.** Read it from System Settings → System. **Do not select System Update.**
- [ ] **kaiHEN is 20261201.1.** Check the release you installed from. Cross-check after booting kaiHEN:
      `SD:/kaihen/layeredfs/status.txt` should report LayeredFS **level 3** (level 3 = 20261201+, per
      SeedSwap's `klfs.h`). Copy it off with `scripts/collect-status.sh` and quote it below.
- [ ] **Entry tool recorded**: seedsow-semi-untethered (rushinz), ns2jb (kurumuz), or CivSwitch-based.
- [ ] **Offline and staying offline.** Airplane mode on, no saved Wi-Fi networks that could auto-connect,
      no system update. This holds for the rest of the project.

## 2. Recovery baseline: hold-R → hbmenu

This is the escape hatch. Every later phase must leave it working, and Phases 2–5 re-test it.

- [ ] Boot kaiHEN with your entry tool.
- [ ] Start a native game while **holding R** → **hbmenu opens**.
      (`hen/README.md`: the second launch onward goes to hbmenu. If the first try opens the game normally,
      close it and try again holding R.)
- [ ] Note which game you used. It doesn't have to be the host title from §4.

## 3. Backups

### 3a. SD card → Mac (required now)

Makes every SD-only change in Phases 1–3 trivially reversible.

1. Power the console off fully, then put the SD card in the Mac. Note its volume name under `/Volumes`.
2. From the repo root:
   ```bash
   scripts/backup-sd.sh /Volumes/<SD_NAME>
   ```
   It only reads the card. It copies every file to `sd-backup/<timestamp>/` (git-ignored), writes
   `sd-backup/<timestamp>.SHA256SUMS`, and verifies the copy against the card. It stops if the card has
   no `kaihen/` folder (wrong disk) or there isn't enough free space.
3. It must end with `OK: N files backed up and verified.` Record N and the folder name below.
4. Eject properly (Finder eject, or `diskutil eject /Volumes/<SD_NAME>`) before removing the card.
5. Keep a second copy off this Mac (external drive) if you can.

### 3b. Full NAND/eMMC backup (required before Phase 4)

kaiHEN gives full NAND access, so a bad ns/ncm write in Phase 4 can brick the console permanently. A
full NAND backup stored off the console is the last-resort restore.

- **Which tool: not yet decided (ASSUMED/unknown).** The project docs don't name a verified
  Switch 2 / fw 23.0.1 / kaiHEN 20261201.1 NAND-backup tool, and I won't guess one. Tell me which tool you
  plan to use and I'll write the exact steps from its own documentation.
- You may defer this until just before Phase 4. **Phases 1–3 never write NAND regardless.**
- When done, record: tool + version, file names, total size, SHA-256 of each file, where the copies are
  stored. **Never commit NAND backups to git** (`nand/`, `nand-backup/`, `*.bin.emmc` are git-ignored).

## 4. Host title (`<hostId>`)

A title **you own** that will act as the LayeredFS host from Phase 3. Its on-card files are never
modified. LayeredFS only overlays it in memory, at launch.

- [ ] Record the title name and its **16-hex-digit program ID**.
- [ ] Note whether the ID starts with **`04`** (Switch 2 game/Edition) or **`01`** (Switch 1 game).
      kaiHEN 20261201.1 serves both (per `klfs.h`).
- Know beforehand: while the Phase 3 overlay is on the SD card, tapping this title runs the forwarder
  instead of the game. Deleting `SD:/kaihen/contents/<hostId>/` restores it.
- Constraint E (Phase 3) depends partly on the host's signed NPDM permissions, which can't be known yet.
  If a host fails, trying a different host is an expected next step, so having a second candidate helps.

## 5. Test target (`<target>.nro`)

- [ ] Pick a trivial homebrew `.nro` you own (any simple app you already have, or the `ounce-examples`
      build produced in Phase 1).
- [ ] Confirm it **runs and exits cleanly inside hbmenu** (launched through hold-R). It must work there
      before it is ever forwarded.
- [ ] Record its SD path (e.g. `sdmc:/switch/<target>.nro`) and SHA-256 (`shasum -a 256 <file>`).

## 6. Debugging files to know

Copy them off after each test with `scripts/collect-status.sh /Volumes/<SD_NAME> <label>` (saved under
`device-logs/`, git-ignored; quote the relevant lines into result notes).

| File on SD | Written by | Tells you |
|---|---|---|
| `kaihen/layeredfs/status.txt` | kaiHEN LayeredFS | on/off, level, why off |
| `kaihen/forward-status.txt` | our hbloader (added in Phase 2/3) | each launch step and its result |
| `kaihen/nro-cleanup.txt` | hbloader | post-NRO cleanup result |
| `kaihen/seedswap-sig-status.txt` | `seedswap-sig` plugin | FS patches applied |
| `config/seedswap/log.txt` | SeedSwap app | HOME install details (Phase 4) |

---

## Phase 0 record (fill in; becomes the PR's results note)

| Item | Value | Status |
|---|---|---|
| Firmware | | ☐ |
| kaiHEN version / `layeredfs/status.txt` excerpt | | ☐ |
| Entry tool | | ☐ |
| Offline, no updates | | ☐ |
| Hold-R → hbmenu (game used) | | ☐ |
| SD backup (folder, file count, verified OK) | | ☐ |
| NAND backup (tool, files, SHA-256, location) | deferred until before Phase 4? | ☐ |
| Host title + `<hostId>` (`01…`/`04…`) | | ☐ |
| Target NRO (path, SHA-256, runs in hbmenu) | | ☐ |

**Rollback:** N/A. Nothing on the console changed. This phase is the rollback foundation.
