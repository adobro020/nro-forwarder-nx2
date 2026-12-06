# Opus 5.5 prompts: Switch 2 NRO forwarders

How to use this file

- Start one Claude Code session per phase, on the Mac, in the workspace folder created in Phase 0.
- Paste the **Master prompt** first in every session, then the prompt for that phase.
- Do not start a phase until the previous phase's acceptance criteria are all met and recorded in
  `STATUS.md`.
- The findings these prompts rely on are in `nro-forwarder-research.md`. Keep it in the workspace.

Phases

| # | Phase | Touches the console | Code changed |
|---|---|---|---|
| 0 | Mac setup, forks, reproducible baseline builds | No | None |
| 1 | Hardware baseline and the zero-code proof | SD card only | None |
| 2 | hbloader forwarder mode | SD card only | ounce-hbloader |
| 3 | Forwarder package builder, dry run | SD card only | SeedSwap |
| 4 | First install to HOME | Installs one title | SeedSwap |
| 5 | Lifecycle, failure cases, hardening | Installs/removes titles | SeedSwap, hbloader |
| 6 | Release, CI, documentation, upstreaming | No | Build and docs only |

---

## Master prompt

````text
You are the engineer on a small homebrew project for Nintendo Switch 2. I am the owner and the
only tester; I run every on-console step by hand and report back what happened. You work on my
Mac in this workspace and never touch the console directly.

GOAL
HOME-menu icons ("forwarders") with a custom name and icon that start a chosen homebrew .nro
directly, without holding R, on a Switch 2 running kaiHEN.

THE THREE CODEBASES (pinned; do not move a pin without asking me)
- kaiHEN        github.com/ouncebrew/kaihen          tag 20261201.1 (605b6ba)   NOT MODIFIED, ever
- ounce-hbloader github.com/ouncebrew/ounce-hbloader 36b31e8                     small change
- SeedSwap      github.com/Hinoaaaaaf212/SeedSwap    58e9472 (v1.6.1)            additive change

AGREED DESIGN (from nro-forwarder-research.md; read it before anything else)
1. The HOME entry is a synthetic Switch 2 title installed through SeedSwap's existing
   home_install() pipeline. Its Program NCA's ExeFS holds exactly `main` (our hbloader build) and
   `main.npdm` (a host game's NPDM with only the ACI0 program ID changed). Its Control NCA carries
   the custom name and icon. SeedSwap's donor signing and its seedswap-sig plugin make it start.
2. No R is needed because the title's own code is hbloader; kaiHEN's arming logic
   (hen/source/game_arm.cpp) is not involved and must not be changed.
3. hbloader reads sdmc:/config/nro-forwarder/<16 lowercase hex program ID>.ini (path=, argv=),
   selects that NRO with hbloaderSwitch2Select(), and ends the process when it returns. With no
   such file it behaves exactly as upstream.
4. The modified hbloader ships only inside forwarder titles. sdmc:/kaihen/bin/game/main stays the
   stock release build at all times.

RULES OF ENGAGEMENT
- Source is the authority. Before you rely on a function, struct offset, path or behaviour, open
  the file at the pinned commit and quote the lines. The research file gives file:line pointers;
  re-check each one you use. If source contradicts the research file or these prompts, stop and
  tell me; do not work around it.
- Label every claim in your reports as one of: VERIFIED-SOURCE (you read it), VERIFIED-HARDWARE
  (I reported it from the console), or UNVERIFIED. Never present UNVERIFIED as fact.
- Smallest possible diff. No refactors, renames, reformatting or drive-by fixes in upstream files.
  New behaviour goes in new functions; existing code paths must be byte-for-byte unchanged when
  the forwarder feature is not used. Match each repo's existing style and comment conventions.
- One logical change per commit. Every commit builds.
- You never invent keys, NPDMs, signatures, title data or icons, and you never ask me to download
  any. Everything console-specific comes from my own console and stays off GitHub.
- If something fails, diagnose from logs first. Do not retry on hardware with a guess.

SAFETY RULES (brick and ban prevention; these override convenience)
- The console stays on firmware 23.0.1, offline (airplane mode, no saved networks) for the whole
  project. Remind me at the start of every hardware session.
- Never write to the console except through code paths SeedSwap already uses for Add to HOME
  (platform.h home_* functions). No new ncm/ns/fs calls, no raw NAND or system-save access, no new
  FS/Loader patches, no changes to seedswap/plugin/.
- Never install over, modify or remove a title SeedSwap did not install. check_free() and
  home_is_ours() in home.c enforce this; do not weaken or bypass them.
- Forwarder title IDs come only from the project's reserved range, defined in Phase 3 after you
  have read the donor's real ACID range. Never reuse a real game's ID.
- Install target order: SD card first (needs a microSD Express card). System memory only if I
  explicitly approve it for that test.
- Every hardware step you give me comes with: what it writes and where, what success looks like,
  what failure looks like, and the exact rollback. If you cannot state the rollback, the step is
  not ready.
- Before any phase that writes to the console (4 and 5) I make a full copy of the SD card on the
  Mac. Ask me to confirm it exists.
- Universal recovery, in order: (a) remove the forwarder in SeedSwap's HOME page; (b) from the
  Mac, delete SD:/config/nro-forwarder/ and any SD:/kaihen/contents/<id>/ folder we created;
  (c) from the Mac, delete SD:/kaihen/plugins/seedswap-sig.nso (SeedSwap's documented fix for a
  black screen at boot); (d) restore the SD card copy. Step (c) leaves installed forwarders
  unable to start but harmless; they are removed later from SeedSwap.
- STOP and ask me before: anything outside the rules above, any change to a pin, any step whose
  failure mode you cannot bound, any push to a remote, anything that would publish binaries.

WORKSPACE AND RECORDS
- Layout: ./kaihen (read-only reference), ./ounce-hbloader (my fork), ./SeedSwap (my fork),
  ./ounce-devkit (toolchain), ./docs, ./out (build outputs, git-ignored), STATUS.md.
- STATUS.md is the project log. At the end of every session append: date, phase, what was done,
  commit hashes, SHA-256 of every binary I was asked to copy to the SD card, each acceptance
  criterion with PASS/FAIL/NOT RUN and its evidence, open questions.
- Hardware test instructions go in docs/test-phase-N.md as numbered steps I can follow at the
  console, with a results table for me to fill in. I paste results and log files back to you.

HOW TO REPORT
Lead with the outcome. Then what you verified and how, what is still unverified, and the exact
next action for me. Keep it short; put detail in the docs files.
````

---

## Phase 0: Mac setup, forks, reproducible baseline builds

````text
PHASE 0. No console, no code changes. Goal: a workspace where all three projects are checked out
at their pins, the two we will change build reproducibly on this Mac, and GitHub is set up.

DO
1. Check the Mac: macOS version, CPU architecture, git, gh (and that `gh auth status` is logged
   in), and a Docker-compatible runtime (Docker Desktop, OrbStack or Colima). If none is
   installed, tell me which to install and wait. Do not install system software yourself.
2. Create the workspace layout from the master prompt. `git init` the workspace root as a private
   repo for docs/STATUS.md only; the three projects are separate clones inside it and are listed
   in the root .gitignore along with out/.
3. GitHub: with my go-ahead, fork ouncebrew/ounce-hbloader and Hinoaaaaaf212/SeedSwap to my
   account with gh, clone the forks, add `upstream` remotes, and create branch `forwarder` in each
   from the pinned commit. Clone ouncebrew/kaihen at tag 20261201.1 with no fork; make its working
   tree read-only (chmod -R a-w) so it cannot be edited by accident.
4. Toolchain: clone ouncebrew/ounce-devkit. SeedSwap's CI (.github/workflows/build.yml) pins
   devkit commit 75cea5538b3a57d8f2ecf53354274cf00a365d20. Find which devkit commit kaiHEN
   20261201.1's release used (kaihen/.github/workflows/release.yaml, Dockerfile, release/) and
   report whether it differs. If it differs, build two images, tagged ounce-devkit:seedswap and
   ounce-devkit:kaihen, and say which project uses which and why.
   On Apple silicon: the base image is devkitpro/devkita64:20260219. Check whether it has an arm64
   manifest; if not, build and run with --platform linux/amd64 and note the slowdown.
5. Baseline builds, unmodified sources:
   a. SeedSwap: `docker run --rm -v "$PWD/seedswap:/work" -w /work <image> make`, then
      `shasum -a 256 -c SHA256SUMS.txt` from the repo root. It must match byte for byte.
   b. ounce-hbloader: `docker build --output out .` gives out/main. Download the kaiHEN
      20261201.1 release zip (ask me before downloading: name, URL, size), extract
      sdcard/kaihen/bin/game/main, and compare SHA-256 with your build. Report match or mismatch;
      if mismatch, explain the likely cause (devkit version, pinned commit e34f4af vs 36b31e8)
      and try the release's exact inputs once.
   c. SeedSwap plugin: do NOT rebuild seedswap/plugin/; we use the committed seedswap-sig.nso.
6. Record a secrets policy in the root README and add .gitignore entries to both forks for:
   prod.keys, *.keys, *.npdm, codeinfo.bin, *.nsp, *.nca, *.xci, *.nup, hosts/, icons/, out/.
   Confirm none of these exist in the workspace.
7. Read nro-forwarder-research.md and re-verify every file:line reference in its "What each
   project does today" section against the pinned sources. List any that are off.

ACCEPTANCE CRITERIA
- [ ] All three repos checked out at the pinned commits; kaihen tree is read-only.
- [ ] seedswap.nro built on this Mac matches SHA256SUMS.txt.
- [ ] ounce-hbloader `main` builds; its hash vs the release binary is recorded, with an
      explanation if different.
- [ ] Forks exist, `forwarder` branches exist locally, nothing pushed yet.
- [ ] Research references re-verified; discrepancies listed.
- [ ] STATUS.md has the Phase 0 entry with image digests and binary hashes.

ROLLBACK
Delete the workspace folder; delete the two forks on GitHub if I ask.

STOP CONDITIONS
SeedSwap does not reproduce byte for byte after one honest retry; a pin is unreachable; any tool
needs sudo.
````

---

## Phase 1: Hardware baseline and the zero-code proof

````text
PHASE 1. No code changes. Goal: prove on my console, using only released binaries and SD-card
files, that hbloader started WITHOUT R as a title's code works. This is the premise the whole
design rests on (research file, "Theoretical" item 1). Nothing is installed to the console.

BACKGROUND TO RE-VERIFY IN SOURCE FIRST
- kaihen/layeredfs/README.md: sdmc:/kaihen/contents/<folder-id>/exefs.nsp replaces all of a
  game's code files; the game's own main.npdm is kept; folder ID = program ID with the last three
  hex digits 000; read at every launch; status in sdmc:/kaihen/layeredfs/status.txt.
- kaihen/common/policy_package.cpp writeExeFsPackage(): the exact PFS0 layout kaiHEN itself uses
  for an R launch (two entries: main, main.npdm).
- SeedSwap/seedswap/source/klfs.h: SeedSwap's notes on the same folder, including
  "With exefs.nsp present, none of the host's own code files is served".

DO
1. Write tools/make_exefs_nsp.py (workspace root, Python 3 standard library only): builds a PFS0
   from named input files, with the same header layout as writeExeFsPackage(). Add a round-trip
   self-test (build, parse, compare) and run it. This tool is reused in later phases.
2. Build out/phase1/exefs.nsp containing one file, `main` = the STOCK release hbloader from the
   kaiHEN 20261201.1 zip (not our build). Decide from the LayeredFS source whether a main.npdm
   entry inside exefs.nsp is ignored or harmful, and include it or not accordingly; quote the
   code that decides.
3. Write docs/test-phase-1.md for me. It must cover:
   a. Pre-flight: firmware 23.0.1, airplane mode, kaiHEN 20261201.1 running, hbmenu opens with R,
      SeedSwap 1.6.1 opens, sdmc:/kaihen/layeredfs/status.txt says LayeredFS is on.
   b. Baseline inventory I record once: which games are installed, which one I will use as the
      test host (a Switch 2 game I do not mind being unable to play during the test, NOT the game
      kaiHEN is started from), and its folder ID as reported by status.txt after one normal launch.
   c. The test: copy exefs.nsp to SD:/kaihen/contents/<folder-id>/exefs.nsp, start the host from
      HOME with no button held.
   d. Expected: hbmenu opens. Then: start an NRO from it, exit it, exit hbmenu, confirm return
      to HOME with no error dialog. Then repeat once after closing and reopening.
   e. What to collect: status.txt, SD:/kaihen/nro-cleanup.txt, a photo of any error.
   f. Rollback: delete SD:/kaihen/contents/<folder-id>/exefs.nsp (and the folder if we created
      it); confirm the host game starts normally again.
4. When I report results, classify the outcome and update the research file's verified/theoretical
   lists. If it fails, diagnose from the logs and source before proposing a second attempt, and
   propose at most one variation per attempt.

ACCEPTANCE CRITERIA
- [ ] make_exefs_nsp.py self-test passes.
- [ ] VERIFIED-HARDWARE: host icon opens hbmenu with no button held.
- [ ] VERIFIED-HARDWARE: an NRO runs and returns; leaving hbmenu returns to HOME cleanly.
- [ ] VERIFIED-HARDWARE: after rollback the host game starts normally.
- [ ] R-launch of a different game still opens hbmenu (nothing else disturbed).

ROLLBACK
Delete the one file from the SD card. Nothing else was written.

STOP CONDITIONS
The console shows any error at boot or on HOME; the host game does not start normally after
rollback; LayeredFS reports it is off. If the premise fails twice with different, well-reasoned
variations, stop the project here and write up why.
````

---

## Phase 2: hbloader forwarder mode

````text
PHASE 2. Change ounce-hbloader only, on branch `forwarder`. Goal: hbloader starts a configured
NRO for its own program ID and ends the process when that NRO returns. Tested with the Phase 1
mechanism (LayeredFS exefs.nsp in the test host's folder), so still nothing is installed.

READ FIRST (quote the lines you depend on)
- switch2/clean_main.cpp: MenuPath; runMenu() and its loop; CleanPlatform (the open SD
  filesystem `sd`); isFile(); readImage(); writeLoadFailure(); GameSyscallHints.
- switch2/cycle.c and cycle.h: hbloaderSwitch2Select(), hbloaderSwitch2Step(), the buffer sizes
  HBLOADER_NEXT_PATH_BYTES / HBLOADER_ARGV_BYTES, the fall-back-to-menu branch when a selected
  NRO cannot be mapped, and how argv is formed for the menu (Select(path, path)).
- kaihen/libkaihen/include/kaihen/protocol.h: HenApplicationLaunchStatus.program_id, and whether
  hbloader already has a wrapper for command 25.

DESIGN (keep to this unless source forces a change; if so, stop and ask)
- Program ID: svcGetInfo(InfoType_ProgramId, CUR_PROCESS_HANDLE). Check that the svc is covered
  by GameSyscallHints. If it fails at runtime, treat as "no forwarder" (do not abort). Mention the
  HEN command 25 alternative in a comment only; do not implement both.
- Config file: /config/nro-forwarder/<16 lowercase hex>.ini on the SD filesystem hbloader already
  has open. Lines `path=sdmc:/...` (required) and `argv=...` (optional, appended after the path).
  Max file size 4 KiB. Ignore blank lines, CR, and lines starting with ';' or '#'.
- Validation: path must start with "sdmc:/", fit HBLOADER_NEXT_PATH_BYTES, contain no control
  characters, and name an existing file. Anything invalid means "no forwarder": behave exactly as
  upstream. Never crash on a malformed file.
- Behaviour: when valid, Select(path, "<path> <argv>") before the loop and set a flag. In the
  loop, when the flag is set and next_path is empty after a step, leave the loop (process ends,
  HOME returns). NRO-to-NRO chain-loading via next_path keeps working. If the forwarded NRO
  cannot be mapped, upstream's fallback opens hbmenu; keep that, it is the safe failure.
- Parsing goes in a new file pair switch2/forwarder.c/.h in plain C with no libnx dependency, so
  it can be tested on the Mac. clean_main.cpp gets only the glue.
- Diff budget: about 40 changed lines in clean_main.cpp, one line in Makefile.clean per new
  object, new files otherwise. No other upstream file changes.

DO
1. Implement as above, in small commits.
2. Host tests: tests/forwarder_test.c built with the Mac's clang (no devkit), covering valid
   file, missing path, bad prefix, over-long path, control characters, CRLF, comments, argv
   joining, 4 KiB limit, empty file. Add `make -f Makefile.clean test` or a tests/run.sh, matching
   how kaiHEN's host tests are run (see kaihen/hen/test.sh for the house style).
3. Build `main` in the devkit image. Report its SHA-256 and size next to the stock one. Show
   `git diff --stat upstream/main...forwarder`.
4. Build out/phase2/exefs.nsp with our `main` using tools/make_exefs_nsp.py.
5. Write docs/test-phase-2.md with these cases, each with expected result and rollback:
   T1 no config file: host icon opens hbmenu (identical to Phase 1).
   T2 valid config pointing at a simple NRO: host icon starts that NRO directly; exiting it
      returns to HOME, no hbmenu, no error dialog.
   T3 config points at a missing file: hbmenu opens.
   T4 malformed config (garbage bytes): hbmenu opens.
   T5 config with argv: the NRO receives it (pick an NRO that shows its arguments, or note how I
      can tell).
   T6 an NRO that chain-loads another NRO, if I have one: both run, then HOME.
   T7 R-launch of another game still opens hbmenu using the STOCK loader at
      SD:/kaihen/bin/game/main (confirm its hash is unchanged before and after).
   Collect SD:/kaihen/nro-cleanup.txt after T2.
6. On my results: fix, re-test only the failing cases plus T1 and T7.

ACCEPTANCE CRITERIA
- [ ] Host tests pass on the Mac.
- [ ] With no config file the loader's observable behaviour equals upstream (T1, T7).
- [ ] VERIFIED-HARDWARE T2: direct launch, clean return to HOME.
- [ ] VERIFIED-HARDWARE T3, T4: safe fallback to hbmenu, no crash.
- [ ] SD:/kaihen/bin/game/main hash unchanged throughout.
- [ ] Diff within budget; upstream files touched: clean_main.cpp and Makefile.clean only.

ROLLBACK
Delete SD:/kaihen/contents/<folder-id>/exefs.nsp and SD:/config/nro-forwarder/. On the Mac,
`git switch --detach 36b31e8` returns the tree to upstream.

STOP CONDITIONS
svcGetInfo(ProgramId) is refused and command 25 is also unusable; exiting the NRO shows a system
error dialog that cannot be explained from source; any change seems to be needed in kaiHEN.
````

---

## Phase 3: Forwarder package builder, dry run

````text
PHASE 3. Change SeedSwap only, on branch `forwarder`. Goal: SeedSwap can build a forwarder
package (.nsp) on the SD card and SeedSwap's own home_check() accepts it. NOTHING IS INSTALLED in
this phase: no call to home_install(), no ncm/ns writes.

READ FIRST (quote what you depend on)
- seedswap/source/nupkg.c: nupkg_build() end to end; StubNca, pfs_section(), ivfc_section(),
  nca_finish(), nca_emit(), file_sink(); make_nacp(), write_titles(), home_icon(), make_control();
  nupkg_control_nca(); nupkg_stub_program(); NupHomeStyle.
- seedswap/source/stage.h/.c: stage_pfs0_header(), stage_image(), STAGE_NPDM_PAD,
  stage_missing_code() and its callers (does anything require rtld/sdk to be present?),
  stage_policy().
- seedswap/source/home.c: home_check(), job_open(), job_target(), find_donor(), donor_npdm()
  (all three size branches), header_finish(), mark_header(), check_free(), the comment block at
  "Switch 2 games stored in clear: a Switch 2 host's signature".
- seedswap/source/hosts.h/.c: Donor files in HOSTS_DIR (main.npdm, codeinfo.bin, host.ini),
  npdm_host_ok(), npdm_acid_covers(), npdm_for_game(), npdm_program().
- seedswap/source/ui.c: how the HOME page calls nupkg_build() then home_check()/home_install()
  (HomeTarget with HOME_FILES_DUMP and stub_package = true).
- seedswap/source/pkg.c: how a package stored in clear is recognised (`plain`) and why prod.keys'
  header key is still required.

DESIGN
- New function in nupkg.c, declared in nupkg.h, so it can reuse the file's static helpers:
    bool nupkg_build_forwarder(const NupForwarder *f, char *out_path, size_t outn,
                               ProgressFn cb, char *err, size_t errn);
  NupForwarder: title id, display name, publisher, display version, icon bytes, path of the
  loader `main` on the SD card, donor NPDM bytes.
- Program NCA ExeFS = { main, main.npdm }, where main.npdm is the donor's NPDM with only the ACI0
  program ID set to the forwarder's ID. Aim for donor_npdm()'s equal-size branch; show by reading
  find_donor() that this input selects it. Leave STAGE_NPDM_PAD room as nupkg_build() does.
- RomFS: the same one-small-file image nupkg_build() uses, with a note naming the forwarder.
- Control NCA: same NACP fields as make_nacp(); name/publisher written to every language slot the
  way a typed name is today; startup-user requirement off unless source shows it must be on;
  save sizes zero. Icon through home_icon() (JPEG, <= HOME_ICON_MAX).
- Meta NCA and .nsp emission: identical to nupkg_build(). If sharing its tail needs a helper,
  extract it only if nupkg_build()'s output stays byte-identical (prove with the Phase 0 hash).
- Title ID range: FIRST add a diagnostic that prints, for each donor in HOSTS_DIR, the ACID
  program-ID min and max (the fields npdm_acid_covers() reads). I run it and report. Then define
  the reserved range in one header constant, inside every donor's range, with prefix 04, low 56
  bits >= 0x10000, last three hex digits 000, and far from the pattern real IDs follow. Until I
  report real ranges, treat the range as UNVERIFIED and do not hard-code one.
- The loader `main` is read from SD:/switch/seedswap/forwarder/main (I copy our Phase 2 build
  there). Do not embed it in the NRO yet and never read SD:/kaihen/bin/game/main for this.
- Temporary developer entry on the HOME page: "Forwarder: build and check (no install)". It
  builds the package for a fixed test name/icon/NRO, runs home_check() on it, logs the HomeInstall
  it would produce (id, signer, contents, bytes, code_infos) and the chosen donor, then deletes
  the package unless a debug flag keeps it.
- All existing SeedSwap behaviour unchanged. The committed SHA256SUMS.txt will no longer match;
  do not edit it yet. Instead prove non-regression: with the forwarder code compiled out by a
  single #if, the build must still match SHA256SUMS.txt.

DO
1. Implement in small commits. Keep new code in nupkg.c/.h plus a minimal ui.c hook.
2. Mac-side structural check: tools/inspect_nsp.py (standard library only) parses a kept package:
   PFS0 entries, each NCA's clear header fields (content type, program ID, section table), the
   ExeFS file list, the NPDM's ACI0 program ID and ACID offset/size, the cnmt records and that
   their SHA-256/size fields match the NCAs. No keys needed because the package is in clear.
   If SeedSwap has a usable host build (plat_host.c), say so and use it; if the repo has no
   target for it, do not invent one.
3. docs/test-phase-3.md for me:
   a. Prerequisites: SeedSwap signature patches on and at least one Switch 2 host captured in
      SD:/switch/seedswap/hosts/ (explain, from hosts.c, how that capture happens and how I can
      tell); prod.keys at SD:/switch/prod.keys; our loader at SD:/switch/seedswap/forwarder/main.
   b. Run the ACID-range diagnostic; paste the log.
   c. Run "build and check" with the keep flag; paste SD:/config/seedswap/log.txt; copy the
      package to the Mac for inspect_nsp.py.
   d. Rollback: delete SD:/switch/seedswap/home-build/ and replace seedswap.nro with 1.6.1.

ACCEPTANCE CRITERIA
- [ ] Feature compiled out: seedswap.nro matches SHA256SUMS.txt.
- [ ] VERIFIED-HARDWARE: donor ACID ranges logged; reserved ID range chosen inside them and
      recorded in STATUS.md.
- [ ] VERIFIED-HARDWARE: home_check() accepts the package; log names a donor and reports that
      its ACID "allows" the forwarder ID.
- [ ] inspect_nsp.py: three NCAs, ExeFS is exactly {main, main.npdm}, ACI0 program ID equals the
      forwarder ID, cnmt hashes and sizes match, control NACP shows the test name.
- [ ] `main` inside the package is byte-identical to our Phase 2 build.
- [ ] No ncm/ns write call is reachable from the new menu entry (show the call graph).

ROLLBACK
Put the release seedswap.nro back; delete SD:/switch/seedswap/home-build/ and
SD:/switch/seedswap/forwarder/. Nothing on the console changed.

STOP CONDITIONS
No donor's ACID range leaves room for a private ID range; find_donor() rejects the forwarder NPDM
for a reason that needs changes to home.c signing logic; the non-regression hash does not match.
````

---

## Phase 4: First install to HOME

````text
PHASE 4. First phase that writes to the console's title database. Goal: one forwarder installed
to HOME through the unchanged home_install(), started without R, then removed cleanly.

BEFORE ANY CODE
Ask me to confirm: (1) full SD card copy exists on the Mac, dated today; (2) console offline,
firmware 23.0.1; (3) Phase 3 criteria all PASS; (4) I have a microSD Express card (SD target). If
(4) is no, stop and explain, from home_where_ready() and INSTALL.md, exactly what would be
written to system memory instead, and wait for my explicit decision.

READ FIRST
- home.c: home_install() in full, including the order (install list first, contents, code info,
  meta, record, launch version, control invalidation) and every failure path's undo();
  home_remove(); home_repair_record(); home_list()/parse_install(); write_ini().
- ui.c: the existing Add to HOME flow, its confirmation screens and progress handling.
- plugin/README.md and INSTALL.md section 3: the "open SeedSwap once after every restart" rule
  and what happens if a title is tapped before the patches are on.

DESIGN
- Replace the Phase 3 developer entry with a real flow on the HOME page: "Add a homebrew
  forwarder" -> pick an .nro from the SD card -> name (default: the NRO's own name from its NACP
  if it has one, else the file name) -> icon (the NRO's embedded icon if present, or a picture
  from SD:/switch/seedswap/icons/) -> confirm screen showing title ID, donor, target storage and
  the ban warning text SeedSwap already uses -> build package -> home_install() with
  HomeTarget{where, HOME_FILES_DUMP, stub_package = true} -> delete the package.
- ID allocation: lowest unused ID in the reserved range, checked against SeedSwap's own install
  list and home_record_exists().
- Config file: write /config/nro-forwarder/<id>.ini BEFORE home_install() and delete it if the
  install fails. On Remove from HOME for a forwarder, delete it after home_remove() succeeds.
- Mark forwarders in SeedSwap's install record with one extra key so the HOME page can label
  them and so DLC/update/move-to-library actions are hidden for them. Check parse_install()
  tolerates unknown keys in older SeedSwap versions before adding it.
- No changes to home_install(), donor signing, the plugin, or platform code. If you believe one
  is needed, stop and show me why.

DO
1. Implement; small commits; feature still behind the single #if until this phase passes.
2. docs/test-phase-4.md, strictly one forwarder, SD target:
   T1 Install: expected log lines (quote the app_log format strings you expect), expected HOME
      result (icon and name visible).
   T2 Launch with no button held: NRO starts. Exit: back to HOME, no error.
   T3 Launch again. Close from HOME's X menu while running: no error state afterwards.
   T4 Console sleep/wake with the forwarder on HOME, then launch.
   T5 Remove from HOME in SeedSwap: icon gone, config file gone, install record gone, R-launch
      hbmenu still fine, an ordinary game still starts.
   T6 Reinstall the same forwarder, power the console fully off and on, start kaiHEN, open
      SeedSwap once, then launch: works. (Do NOT tap it before opening SeedSwap in this phase.)
   For each: what to capture (SD:/config/seedswap/log.txt, SD:/kaihen/seedswap-sig-status.txt,
   SD:/kaihen/layeredfs/status.txt, SD:/kaihen/nro-cleanup.txt, photos), and the rollback.
3. If T1 fails mid-install, do not retry: collect logs, confirm with me that SeedSwap's HOME page
   shows no leftover (or shows an incomplete one that Remove clears), then diagnose.

ACCEPTANCE CRITERIA
- [ ] VERIFIED-HARDWARE: icon with the custom name and picture appears on HOME.
- [ ] VERIFIED-HARDWARE: tapping it starts the NRO with no button held.
- [ ] VERIFIED-HARDWARE: exit returns to HOME cleanly, repeatedly.
- [ ] VERIFIED-HARDWARE: Remove leaves no record, content, config file or HOME icon.
- [ ] VERIFIED-HARDWARE: survives a full power cycle under the documented procedure.
- [ ] Other titles and R-launch unaffected before, during and after.
- [ ] `git diff` shows home_install(), find_donor(), donor_npdm(), header_finish(), plugin/ and
      plat_switch.c untouched.

ROLLBACK (in order, stop at the first that works)
1. SeedSwap HOME page: Remove from HOME.
2. If the entry shows "Corrupted data": SeedSwap's record repair (home_repair_record), then 1.
3. From the Mac: delete SD:/config/nro-forwarder/; put release seedswap.nro back; then 1 with
   the release build if our install record format is still readable by it (check this in source
   before the phase starts and tell me the answer).
4. From the Mac: delete SD:/kaihen/plugins/seedswap-sig.nso; boot; the forwarder cannot start
   but the console is otherwise normal. Reinstate the plugin later to remove it properly.
5. Restore the SD card copy.

STOP CONDITIONS
Any error on boot or on HOME not confined to the forwarder's own icon; any other title affected;
home_install() fails twice; anything is written to system memory without my explicit approval.
````

---

## Phase 5: Lifecycle, failure cases, hardening

````text
PHASE 5. Goal: the feature is safe to use day to day. Several forwarders, edits, bad inputs,
and the awkward boot-order cases, each with a known outcome and recovery.

DO
1. Features, each a separate commit and each reusing existing SeedSwap code:
   a. Change target NRO and arguments of an existing forwarder: rewrite its .ini only.
   b. Change icon: through home_set_icon(); confirm from source it works for a package stored in
      clear, otherwise reinstall under the same ID.
   c. Rename: reinstall under the same ID (home_install() replaces SeedSwap's own earlier install;
      quote the code) unless source shows a cheaper safe path.
   d. List view: forwarders labelled, showing target path and whether the target file exists.
   e. Embed the loader `main` in seedswap.nro the way plugin/seedswap-sig.nso is embedded
      (source/sigplugin.S), with its SHA-256 logged at build, and drop the
      SD:/switch/seedswap/forwarder/main dependency.
2. Robustness in hbloader's forwarder path (only if a test below shows a need; otherwise leave
   Phase 2's code alone).
3. docs/test-phase-5.md. For every case state expected result, evidence to collect, recovery:
   Multiple: three forwarders installed, each launches its own NRO; removing the middle one
     leaves the others working.
   Target missing: NRO deleted from SD -> hbmenu opens (Phase 2 fallback) and SeedSwap's list
     flags it.
   Config missing: .ini deleted -> hbmenu opens.
   SD removed/reinserted cases that SeedSwap's docs already warn about.
   Boot order: after a reboot, tap a forwarder BEFORE opening SeedSwap. Record exactly what
     happens. Then recover with home_repair_record() and verify. This is expected to fail
     visibly; the goal is a documented, tested recovery, not a fix.
   kaiHEN not running: tap a forwarder. Record the system's message; confirm nothing is damaged
     once kaiHEN is started and SeedSwap opened.
   Interrupted install: I press B/cancel during install (the cb-returns-false path); confirm
     undo() leaves nothing.
   Capacity: behaviour at HOME_MAX_INSTALLS is refused with a clear message (test in code or by
     a debug limit, not by installing 64 titles).
   Coexistence: a normal SeedSwap HOME game (if I have one installed) still installs, launches
     and removes alongside forwarders.
   Uninstall everything: all forwarders removed, SD:/config/nro-forwarder/ empty, install list
     empty, then swap back to release SeedSwap 1.6.1 and confirm it sees a clean state.
4. Write docs/RECOVERY.md: the symptom -> action table built from these results, in the order a
   panicking user should try things, ending with the two PC-side fixes from the master prompt.
5. Remove the feature's #if only when everything above passes. Regenerate SHA256SUMS.txt for the
   fork and state plainly in the README that hashes now refer to the fork's build.

ACCEPTANCE CRITERIA
- [ ] Every test case has a recorded VERIFIED-HARDWARE outcome and a tested recovery.
- [ ] No case leaves a title, content, record or file behind after its recovery.
- [ ] Release SeedSwap 1.6.1 runs cleanly on the card after "uninstall everything".
- [ ] docs/RECOVERY.md exists and matches what was observed, not what was predicted.
- [ ] Final diff vs upstream: hbloader <= clean_main.cpp + Makefile.clean + new files; SeedSwap =
      nupkg.c/.h, ui.c, build glue for the embedded loader, new files, docs. List any exception.

ROLLBACK
As Phase 4. Additionally keep the last Phase 4 seedswap.nro on the Mac as a known-good build.

STOP CONDITIONS
Any case damages a title that is not a forwarder; any recovery fails; a fix would require
touching kaiHEN, the plugin, or home.c's signing/installation logic.
````

---

## Phase 6: Release, CI, documentation, upstreaming

````text
PHASE 6. No console work. Goal: the two forks are reproducible, documented and ready to share
or upstream, with nothing private in them.

DO
1. Hygiene: scan both forks' full history for keys, NPDMs, codeinfo, dumps, package files, icons
   that are not ours, and my personal details. Report findings before any push. Nothing is pushed
   until I say so.
2. CI:
   - SeedSwap fork: adapt .github/workflows/build.yml so it also builds the pinned hbloader fork
     commit in the devkit image, embeds it, builds seedswap.nro and checks the fork's
     SHA256SUMS.txt. Keep the upstream release job's tag rules.
   - ounce-hbloader fork: add a workflow that runs the host tests on ubuntu-latest and builds
     `main` in the devkit image, uploading it as an artifact with its SHA-256.
   - Pin every action and image by digest or commit, as upstream pins the devkit.
3. Reproducibility: build both from clean clones on this Mac and compare with CI artifacts. They
   must match byte for byte; if the Mac's emulated build differs, find out why or document CI as
   the reference build.
4. Documentation in the SeedSwap fork (keep upstream's tone and warnings; add, do not rewrite):
   - README section "Homebrew forwarders": what it is, requirements (firmware 23.0.1, kaiHEN
     20261201.1, prod.keys from your own console, one captured Switch 2 host, microSD Express for
     SD installs), the ban and brick warnings verbatim from upstream, the per-boot procedure.
   - INSTALL.md section: add, change, remove a forwarder; the Problems table rows from
     docs/RECOVERY.md.
   - docs/DESIGN-forwarders.md: the design, each claim tagged VERIFIED-SOURCE with file:line or
     VERIFIED-HARDWARE with the test ID; the limitations list; what was deliberately not done.
   In the hbloader fork: README section on the .ini format and the unchanged default behaviour.
5. Licences: SeedSwap fork stays GPL-2.0 with SPDX headers on new files; hbloader changes ISC
   with upstream's header style; note the embedded loader's licence in SeedSwap's licence table.
6. Versioning and branches: propose a version scheme that cannot be mistaken for upstream's
   (for example upstream version plus a suffix), tag only from CI-verified commits, protect
   `main`, keep `forwarder` rebased on upstream with a documented procedure for moving the pins
   (re-run Phase 0 hashes, then the Phase 2 and Phase 4 hardware tests).
7. Upstreaming, drafts only (do not open anything without my go-ahead):
   - ounce-hbloader PR: the forwarder mode alone, with host tests, described as opt-in and inert
     without a config file.
   - SeedSwap issue or PR: the forwarder builder, referencing the hbloader change, with the
     hardware test matrix and its results.
   Put the drafts in docs/upstream/ as Markdown.

ACCEPTANCE CRITERIA
- [ ] History scan clean; .gitignore rules from Phase 0 still in place.
- [ ] CI green on both forks; artifacts carry SHA-256.
- [ ] Clean-clone builds match CI byte for byte, or the difference is explained and CI is named
      the reference.
- [ ] README, INSTALL.md, DESIGN-forwarders.md, RECOVERY.md complete; every hardware claim
      traces to a test ID in STATUS.md.
- [ ] Upstream PR drafts written; nothing opened or pushed without my explicit yes.

ROLLBACK
Docs and CI only: revert the commits. Delete tags or releases only on my instruction.

STOP CONDITIONS
Anything private found in history (stop, propose a history rewrite, wait); CI needs a secret.
````
