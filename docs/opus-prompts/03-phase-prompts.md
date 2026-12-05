# Phase‑by‑phase development prompts (for Opus 5.5)

Run these **in order**, one at a time. Each is written to be pasted to Opus 5.5 after the master prompt.
Each phase has: **Objective · Why/ground truth · Mac steps · On‑console test · Debugging · GitHub ·
Acceptance criteria · Rollback**. **Do not start a phase until the prior phase's acceptance criteria pass
on real hardware.** Labels: 🟢 no console risk · 🟡 SD‑only, reversible · 🔴 touches NAND.

Conventions used below:
- `SD:` = the console's microSD root. `<hostId>` = the 16‑hex‑digit program ID of a **real title the
  user owns** and will use as the LayeredFS host. `<target>.nro` = the homebrew the forwarder launches.
- "Report VERIFIED/ASSUMED" means: state which claims you proved (source or device output) vs assumed.

---

## Phase 0 — Pre‑flight, safety net, and backups  🟢→🔴‑prep

**Objective.** Establish the environment, the known‑good recovery path, and backups, before changing
anything. No forwarder work yet.

**Why / ground truth.** Brick/ban avoidance is a project requirement (master prompt §Principles). The
console must stay on fw 23.0.1 and offline. kaiHEN gives full NAND access, so a bad write can brick
permanently (`kaihen/README.md` warning).

**Steps.**
1. Confirm with the user: Switch 2 is on **fw 23.0.1**, boots **kaiHEN 20261201.1** via their chosen
   entry tool, and will be kept **offline** and **not updated**. Record which entry tool they use.
2. Have the user verify the **recovery baseline**: with kaiHEN running, **hold R** while starting a
   native game opens hbmenu. This button‑held path must keep working no matter what your forwarder does;
   it is the escape hatch.
3. Backups (user‑performed; you provide exact instructions, you do not perform them):
   - A full copy of the **SD card** to the Mac (so any SD‑only change is trivially restorable).
   - A **full NAND/eMMC backup** using the community‑standard tool for this console/firmware, stored off
     the console. **Do not proceed to Phase 4 without this.**
4. Identify the **host title**: a title the user owns and is willing to use as the LayeredFS host, and
   record its program ID `<hostId>` (confirm whether it is an `04…` or `01…` ID — both are served by
   kaiHEN 20261201.1 per `klfs.h`). Note: the host is only ever *overlaid in memory*; its on‑card files
   are never modified in Layer A.
5. Pick a trivial, known‑good **`<target>.nro`** for testing (e.g. an `ounce-examples` build or a simple
   "hello world"). This NRO must already run correctly inside hbmenu before it is ever forwarded.

**Debugging aids to set up now.** Learn the status files the stack writes:
`SD:/kaihen/layeredfs/status.txt`, `SD:/kaihen/seedswap-sig-status.txt` (if the plugin is used),
`SD:/kaihen/nro-cleanup.txt` (hbloader cleanup), and SeedSwap's `SD:/config/seedswap/log.txt`.

**GitHub.** Create the project org/repo plan and forks list; nothing is built yet. Create an empty
`forwarder` repo with a README stating scope, target versions, and the GPL‑2.0 license.

**Acceptance criteria.**
- [ ] User confirms fw 23.0.1 + kaiHEN 20261201.1, offline, won't update.
- [ ] Hold‑R → hbmenu works (recovery path proven).
- [ ] SD card fully backed up to the Mac.
- [ ] Full NAND backup exists off‑console (required before Phase 4; may be deferred until just before
      Phase 4 if the user prefers, but Phases 1–3 must not touch NAND regardless).
- [ ] `<hostId>` chosen; `<target>.nro` runs in hbmenu.

**Rollback.** N/A (nothing changed). This phase *is* the rollback foundation.

---

## Phase 1 — macOS toolchain + reproducible builds of the unmodified pieces  🟢

**Objective.** On the Mac, reproducibly build (a) the **unmodified** ounce‑hbloader, (b) a sample NRO,
and (c) confirm you can produce bytes matching upstream where upstream publishes hashes. No console
behavior changes yet.

**Why / ground truth.** `ounce-devkit/Dockerfile` is `FROM devkitpro/devkita64:20260219` plus
`install.sh` (adds the `[ounce]` pacman repo; installs `libounce`, `ouncevk`, `libkaihen`). SeedSwap and
kaiHEN both build in this image; SeedSwap pins it and checks a `SHA256SUMS.txt` in CI
(`seedswap/.github/workflows/build.yml`). Reproducing this on the Mac via Docker avoids a fragile native
devkitPro install.

**Mac steps.**
1. Install **Docker Desktop** (Apple Silicon or Intel). Verify `docker run --rm hello-world`.
2. Clone `ounce-devkit`, build the image:
   ```bash
   git clone https://github.com/ouncebrew/ounce-devkit.git
   cd ounce-devkit && docker build -t ounce-devkit .
   ```
   (For byte‑reproducibility matching SeedSwap, also note SeedSwap pins ounce‑devkit at commit
   `75cea55…`; use that commit if you later build SeedSwap artifacts to compare hashes.)
3. Build a sample NRO in the image to prove the toolchain:
   ```bash
   git clone https://github.com/ouncebrew/ounce-examples.git
   docker run --rm -v "$PWD/ounce-examples:/work" -w /work/gles-triangle ounce-devkit make
   ```
   Confirm a `.nro` is produced. Note the Makefile knobs `APP_TITLE`, `APP_AUTHOR`, `APP_VERSION`,
   `ICON` (these set the NRO's *own* NACP/icon shown in hbmenu).
4. Build the **unmodified** ounce‑hbloader:
   ```bash
   git clone https://github.com/ouncebrew/ounce-hbloader.git
   docker build --output out ./ounce-hbloader      # -> out/main   (per its README)
   # or: docker run --rm -v "$PWD/ounce-hbloader:/work" -w /work ounce-devkit make -C switch2 -f Makefile.clean
   ```
   Record the output path and its SHA‑256. This is your baseline for diffing later.
5. Set up **nxlink/netloader** for fast NRO iteration: install devkitPro's `switch-tools` natively on
   macOS (for `nxlink`) *or* plan to run `nxlink` from a container; note that Docker networking on macOS
   can complicate netloading — if it is unreliable, fall back to copying NROs to the SD card. Document
   whichever works.

**On‑console test.** None required (toolchain only). Optionally copy the sample NRO to SD and confirm it
runs in hbmenu (this also re‑confirms Phase 0 item 5).

**Debugging.** If `docker build` fails on Apple Silicon, try `--platform linux/amd64`. Capture full
build logs. If `install.sh` can't reach `pkg.ouncebrew.org`, confirm network and the signing‑key
fingerprint in `ounce-devkit/install.sh`.

**GitHub.** Branch `phase-1-toolchain`. Commit: the forks pinned at exact commits (submodules or vendored
with a `COMMITS.txt`), a `Makefile`/`build.sh` wrapping the Docker build, and a CI workflow (adapted from
SeedSwap's) that builds the sample NRO and the unmodified hbloader and records hashes. Open a PR.

**Acceptance criteria.**
- [ ] `ounce-devkit` image builds on the Mac.
- [ ] Sample NRO builds; runs in hbmenu on the console.
- [ ] Unmodified ounce‑hbloader builds; its SHA‑256 is recorded as the baseline.
- [ ] CI reproduces both builds and the hashes.
- [ ] A one‑command build wrapper exists and is documented.

**Rollback.** Pure host‑side; delete the branch/images. Nothing on the console changed.

---

## Phase 2 — Modify hbloader to boot a *specified* NRO; prove it via the guaranteed R path  🟡

**Objective.** Make a minimal hbloader variant that boots a configured `<target>.nro` instead of hbmenu,
and returns cleanly when it exits. Prove the **loader logic** using kaiHEN's normal, session‑guaranteed R
path — *before* attempting the no‑R path in Phase 3.

**Why / ground truth.** `runMenu()` in `ounce-hbloader/switch2/clean_main.cpp` loops
`hbloaderSwitch2Step(&cycle, &platform, MenuPath)` with `cycle={}`, so it defaults to
`sdmc:/hbmenu.nro`. `hbloaderSwitch2Select(cycle, path, argv)` (`switch2/cycle.c:24`) seeds
`cycle.next_path`. The exit rule is `clean_main.cpp:1024/1030`: it breaks only when the **menu** ran and
nothing queued a next load. Running the hbloader via hold‑R guarantees it has the HEN homebrew session
(it is the hbloader kaiHEN arms), so this phase isolates the *target‑selection* change from Constraint E.

**Mac steps (the one allowed upstream modification).**
1. In `switch2/clean_main.cpp`, add a tiny config read: parse `SD:/kaihen/forward.ini` (or a path baked
   in for this phase) for `nro = sdmc:/switch/<target>.nro` and optional `argv =`. Keep it to a small
   static helper with its own `// FORWARDER:` markers.
2. In `runMenu()` **only**, before the loop: if a forward target is configured, call
   `hbloaderSwitch2Select(&cycle, target, argv_or_target)` once, and set a local `bool forwarding`.
3. Change the exit rule minimally: when `forwarding` and the launched target returns with
   `cycle.next_path[0]=='\0'` (the target didn't chain‑load anything), **break** (exit the process)
   instead of looping into hbmenu. Preserve all original behavior when no target is configured. Match the
   existing failure handling in `cycle.c:64‑70` (a bad target should not hard‑fail the process).
4. Do not modify `cycle.c`, `config.c`, `config.h`, `entry.*`. Keep the diff to `clean_main.cpp` plus one
   small helper file. Produce a `git diff` and confirm it is a handful of lines.
5. Build in Docker; record the new SHA‑256 and the diff size.

**On‑console test (R path — guaranteed session).**
- Place the modified hbloader where kaiHEN runs it as the game‑process loader (replace the SD copy kaiHEN
  loads for hbmenu, i.e. the `sdmc:/kaihen/bin/game/main` slot per `kaihen/README.md`, **keeping a backup
  of the original**), and set `forward.ini` to your `<target>.nro`.
- Boot kaiHEN, hold **R** on a native game. Expect: instead of hbmenu, **`<target>.nro` launches
  directly**. On exiting the target, expect a clean return (no hang, no hbmenu fallback).
- Then restore the original loader and confirm hold‑R → hbmenu again (proves the swap is reversible).

**Debugging.** If nothing launches: check `SD:/kaihen/nro-cleanup.txt` and that `forward.ini` parsed
(add a status line written to SD). If it loads hbmenu anyway, your `next_path` seed isn't taking — verify
`forwarding` is set before the first `hbloaderSwitch2Step`. If it hangs on exit, your break condition is
wrong — compare against the original `running_menu` logic. Use `nxlink` stdout if available.

**GitHub.** Branch `phase-2-hbloader-target`. PR contains: the minimal `clean_main.cpp` diff, the helper,
updated CI (build + hash), and a short `FORWARDER.md` documenting the `forward.ini` format. Keep ISC
headers intact on hbloader files; mark your additions.

**Acceptance criteria.**
- [ ] Diff is confined to `clean_main.cpp` + one helper; no ABI/`cycle.c` changes.
- [ ] With `forward.ini` set and launched **via hold‑R**, `<target>.nro` launches directly (not hbmenu).
- [ ] Target exits → process returns cleanly (no hang, no unintended hbmenu).
- [ ] With no target configured, behavior is byte‑for‑byte the original (hbmenu) — verify hash of a
      no‑op build equals Phase 1 baseline, or the only diff is the inert helper.
- [ ] Original loader restored; hold‑R → hbmenu still works.

**Rollback.** Restore the backed‑up original `…/bin/game/main` on SD. SD‑only; no NAND touched.

---

## Phase 3 — "Specified NRO from HOME, no R" via LayeredFS over a host (Constraint E test)  🟡

**Objective.** The make‑or‑break milestone: launch `<target>.nro` by **tapping the host title on HOME,
no R**, using kaiHEN LayeredFS to serve the modified hbloader as the host's code. This is the first test
of **Constraint E** (can a HOME‑launched, non‑hbloader‑armed, overlaid program obtain a homebrew session
and map an NRO in‑process).

**Why / ground truth.** `klfs.h` (SeedSwap's notes on kaiHEN LayeredFS level 3): files come from
`SD:/kaihen/contents/<folder>/` (`exefs.nsp`, `exefs/main.npdm`, `romfs*`), read every launch, applied to
**normally‑launched** titles (no R). "With `exefs.nsp` present, none of the host's own code files is
served"; `exefs/main.npdm` is used "when it has the host's ACID and ACI0". SeedSwap runs *games* this way;
you will run the hbloader this way. Because the overlaid program is **not** started by kaiHEN's hbloader
arming, it has no pre‑opened `ldr:ro` override, so it must use `kaihenAttachRoSession()` then
`kaihenOpenHomebrewSession()` (`libkaihen/include/kaihen.h`). Whether it is *permitted* and has the NPDM
rights to map/execute an NRO is unproven — that is the test.

**Mac steps.**
1. Make a **Phase‑3 hbloader variant** that does not assume the hbloader's `ldr:ro` service override:
   at startup, try `kaihenGetRoSession()` (override) and, if absent/unusable, `kaihenAttachRoSession()`
   to bind a fresh `ldr:ro` session to its own process; then `kaihenOpenHomebrewSession()`. Add verbose
   status output to `SD:/kaihen/forward-status.txt` at each step (got RO? got HEN session? got FS root?
   mapped NRO? entered? returned with what result?). Keep this additive and clearly marked.
2. Derive `exefs/main.npdm` carrying **`<hostId>`'s ACID/ACI0** as `klfs.h` requires. **First attempt:
   reuse the host's own unmodified `main.npdm`** (the host is genuinely signed; you are only overlaying
   code files in memory). Do **not** fabricate a signature. If the host's own npdm is used verbatim,
   Loader's signature check should be satisfied by the genuine host identity — confirm on device, and if
   it trips, that is data for the next step, not a reason to forge anything.
3. Build `exefs.nsp` containing the Phase‑3 hbloader as the title's `main` (+ required rtld/sdk modules as
   the devkit produces them). Keep the on‑card host files untouched.
4. Lay out the SD overlay (host‑side script, so it is trivially reversible):
   ```
   SD:/kaihen/contents/<hostId>/exefs.nsp          # the Phase-3 hbloader
   SD:/kaihen/contents/<hostId>/exefs/main.npdm    # host ACID/ACI0
   SD:/kaihen/forward.ini                          # nro = sdmc:/switch/<target>.nro
   ```
   Confirm `klfs` level is 3 (`SD:/kaihen/layeredfs/status.txt`), and that `[layeredfs] enabled = 1` in
   `kaihen.ini`.

**On‑console test (no R).**
- Boot kaiHEN. If using the SeedSwap sig plugin as a fallback, open SeedSwap once (seeds FS process
  handle per `plugin/README.md`). **Tap the host title on HOME — do not hold R.**
- Expected success: `<target>.nro` launches; on exit, clean return to HOME.
- Read `SD:/kaihen/forward-status.txt` regardless of outcome and record exactly how far it got.

**Decision gate.**
- If it works: Constraint E is **VERIFIED**. Proceed to Phase 4.
- If the homebrew session or NRO mapping fails: **stop.** Report the exact failure point/`Result`.
  Candidate causes and next experiments (do these before any NAND work): (i) NPDM permissions
  insufficient — compare the host's npdm capabilities to what hbmenu/hbloader require; try a host whose
  signed npdm grants broader application permissions; (ii) `attach` module interaction — test with
  `[modules] attach = 1` for `<hostId>` (`kaihen.ini` `[game.<id>]` section) so RO holds the process
  handle; (iii) LayeredFS not serving code — confirm via `status.txt`. Do **not** proceed to Phase 4
  until a no‑R launch works end‑to‑end.

**Debugging.** Primary tools: `forward-status.txt`, `SD:/kaihen/layeredfs/status.txt`,
`seedswap-sig-status.txt`. Watch for RO↔HEN deadlock symptoms (hang) — never call HEN while holding RO;
mirror the plugin's sequencing. If the console hangs, power off; since this is SD‑only, remove the
`SD:/kaihen/contents/<hostId>/` folder to recover.

**GitHub.** Branch `phase-3-home-launch`. PR: the Phase‑3 hbloader variant (session acquisition +
status logging), the SD‑overlay build script, and a results note documenting Constraint E
VERIFIED/FAILED with device output.

**Acceptance criteria.**
- [ ] Tapping `<hostId>` on HOME **without R** launches `<target>.nro`.
- [ ] Target exits → clean return to HOME (no hang).
- [ ] `forward-status.txt` shows the full chain (RO → HEN session → FS root → map → enter → return).
- [ ] Removing `SD:/kaihen/contents/<hostId>/` fully restores the host's normal behavior (verified).
- [ ] Results note records Constraint E as VERIFIED, with the exact session‑acquisition path that worked.

**Rollback.** Delete `SD:/kaihen/contents/<hostId>/` and `SD:/kaihen/forward.ini`. SD‑only; the host's
on‑card files were never changed; no NAND touched.

---

## Phase 4 — Custom name + icon on the HOME tile (SeedSwap `home.c` mechanism)  🔴

**Objective.** Give the forwarder its own HOME **name and icon** (instead of the host's), using
SeedSwap's installer mechanism. This is the only phase that writes to the system ns/ncm databases.

> 🔴 **Do not start Phase 4 until:** Phase 3 passes on hardware; a full NAND backup exists off‑console;
> and you have proven a `home_remove()` round‑trip on a disposable test entry (see step 1). If any is
> missing, stop.

**Why / ground truth.** `seedswap/source/home.c` + `home.h` install a HOME title with a custom NACP name
and a replaced icon via **ns/ncm**, record installs in `SD:/switch/seedswap/home/<app>.ini`, and
`home_remove()` reverses exactly those. `home_hide_update()`/`home_show_updates()` manage the system
version list with a backup. Per §4.3 of `01-findings.md`, Loader always validates the program signature,
so the installed entry must map to the genuinely‑signed host identity from Phase 3 — you are decorating a
HOME entry, **not** installing unsigned custom code as a standalone title.

**Investigate before writing (required).** `home.c` is game‑centric. Determine, from the source, the
minimal way to produce a HOME entry that (a) shows a custom NACP name + custom icon and (b) resolves, on
launch, to the Phase‑3 host+LayeredFS path. Options, least‑risky first:
- **4a (preferred): decorate, don't install a payload.** Find whether a HOME entry can carry a custom
  control (name/icon) while pointing at the existing host program (so no new/unsigned program NCA is
  installed). Study how `home.c` separates the control NCA from the program NCA and whether the program
  record can reference the host. If feasible, this avoids installing any unsigned program content.
- **4b: full SeedSwap‑style install**, only if 4a is impossible, and only onto a host identity whose
  signature is genuinely restorable via `code_verification.bin`/`signature_data` (as `home.c`/`klfs.h`
  do for real games). Never fabricate signatures.

**Mac/console steps.**
1. **Prove removal first.** On a **disposable** test entry (not the real forwarder), exercise
   `home_install` → verify it appears on HOME → `home_remove` → verify it is gone and the system version
   list is restored (`home_show_updates`). Confirm the console is unchanged afterward. Only then proceed.
2. Produce the custom **icon** (JPEG ≤ `HOME_ICON_MAX` = 0x20000 bytes, per `home.h`) and the custom
   **name** string.
3. Drive the chosen mechanism (4a/4b) to create one forwarder HOME entry mapped to `<hostId>` + the
   Phase‑3 LayeredFS overlay. Keep every write reversible and logged; reuse SeedSwap's own install‑record
   files so `home_remove` can undo it.
4. If any signature check trips, enable the SeedSwap **`seedswap-sig`** plugin (unmodified) as designed,
   and seed FS process by opening SeedSwap once per boot.

**On‑console test.**
- The forwarder appears on HOME with the **custom name + icon**. Tapping it (no R) launches
  `<target>.nro`; exit returns cleanly to HOME.
- Reboot: after a fresh kaiHEN start (and opening SeedSwap once if the plugin is used), the forwarder
  still launches. Confirm the hold‑R → hbmenu recovery path still works.
- `home_remove` the forwarder: it disappears, saves/records cleaned, version list restored, console in
  prior state.

**Debugging.** `SD:/config/seedswap/log.txt`, `seedswap-sig-status.txt`, `layeredfs/status.txt`. Symptoms
and known fixes are catalogued in SeedSwap's `INSTALL.md` "Problems" table (e.g. black screen after a bad
HOME install → remove the plugin NSO and reinstall; "LayeredFS isn't on" → check `status.txt`). If a HOME
install half‑completes, use `home_remove` (it is written to continue past missing pieces) and, worst
case, restore the NAND backup.

**GitHub.** Branch `phase-4-home-decoration`. PR: the glue that drives `home.c` (clearly separated from
vendored SeedSwap GPL code; keep SPDX headers), the icon/name tooling, a `REMOVE`/uninstall script, and a
results note. The repo is GPL‑2.0‑only because it combines SeedSwap code.

**Acceptance criteria.**
- [ ] `home_remove` round‑trip proven on a disposable entry **before** installing the real one.
- [ ] Forwarder shows a **custom name + icon** on HOME.
- [ ] Tapping it (no R) launches `<target>.nro`; clean return on exit.
- [ ] Survives reboot (with the documented once‑per‑boot step if the plugin is used).
- [ ] Hold‑R → hbmenu recovery still works.
- [ ] `home_remove` fully reverses the install; console verified unchanged.

**Rollback.** `home_remove` for the entry; `home_show_updates` to restore the version list; delete the
`SD:/kaihen/contents/<hostId>/` overlay. If anything is wrong, restore the NAND backup from Phase 0/4.

---

## Phase 5 — Multiple forwarders, management UX, packaging, release  🟡/🔴 (reuses Phase 4 mechanics)

**Objective.** Support several forwarders (each its own name, icon, and `<target>.nro`), provide
create/list/remove management, and package a reproducible release.

**Why / ground truth.** `home.h` allows up to `HOME_MAX_INSTALLS` (64) tracked installs; LayeredFS keys
content per program ID (`SD:/kaihen/contents/<id>/`). Multiple forwarders therefore need either distinct
host IDs or a single host multiplexed by a selector the hbloader reads. Decide from the source which is
feasible (a single host can only resolve to one overlay at a time, so distinct forwarders likely need
distinct host identities or a chooser NRO).

**Steps.**
1. Generalize `forward.ini` to a per‑forwarder mapping so each HOME entry resolves to its own target.
2. Provide management: **create** (name, icon, target, host), **list**, **remove** (wrapping
   `home_remove` + overlay cleanup). Start as Mac‑side scripts; optionally graduate to an on‑console UI
   built with the devkit later.
3. Document the limits you confirmed (max entries, host constraints, Constraint‑E requirements).
4. Packaging/CI: mirror SeedSwap's workflow — build in the pinned Docker image, produce artifacts, check
   `SHA256SUMS.txt`, and create a release only from a build that passed on hardware. Tags are
   pre‑release until a hardware pass is recorded.

**On‑console test.** Create 3 forwarders with different names/icons/targets; each launches its own NRO
from HOME (no R); list shows all; remove one and confirm only it is gone and the console is otherwise
unchanged; reboot and confirm persistence and the recovery path.

**Debugging / GitHub.** As prior phases. Branch `phase-5-manage-release`; PR with management tooling, docs
(user guide + the brick/ban warnings copied from SeedSwap's README/INSTALL style), CI, and a tagged
release.

**Acceptance criteria.**
- [ ] ≥3 independent forwarders, each launching its own NRO from HOME without R.
- [ ] Create / list / remove all work and are reversible; removing one never affects others.
- [ ] Persists across reboot; recovery path intact.
- [ ] CI builds reproducibly and checks hashes; release notes include version targets and safety warnings.
- [ ] Documentation states every VERIFIED capability and every known limitation honestly.

**Rollback.** Per‑forwarder: `home_remove` + delete its overlay. Whole project: remove all forwarders,
restore SD from Phase 0 backup; NAND backup is the last resort.

---

## Cross‑cutting checklists (apply in every phase)

**Before any console write:** Is it SD‑only and reversible? If it touches NAND, is the NAND backup
present and `home_remove` proven? Is the hold‑R → hbmenu recovery path still intact?

**Before claiming success:** Did you test on the actual console (not just build)? Did you read the
relevant `status.txt`/`log.txt`? Are you reporting VERIFIED vs ASSUMED honestly, with exact output?

**Minimal‑diff discipline:** Is every upstream file unchanged except the ones this phase names? Is the
hbloader change still confined to `runMenu()` + one helper? Produce the `git diff` and keep it small.

**Stability patterns:** No HEN calls from an RO‑holding context (deadlock); open SeedSwap once per boot
when the sig plugin is used; handle every `Result`; never ignore an error.
