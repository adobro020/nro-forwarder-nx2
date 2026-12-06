# Switch 2 NRO forwarders: SeedSwap + kaiHEN + ounce-hbloader

Source research, 2026-12-05. Everything marked **Verified** was read in the source at the commits
below. Nothing here was run on a console; anything that depends on console behaviour is marked
**Theoretical** or **Claimed by upstream**.

| Repo | Commit read | Notes |
|---|---|---|
| [Hinoaaaaaf212/SeedSwap](https://github.com/Hinoaaaaaf212/SeedSwap) | `58e9472` (v1.6.1, 2026-12-05) | GPL-2.0. Needs firmware 23.0.1 and kaiHEN 20261201.1 |
| [ouncebrew/kaihen](https://github.com/ouncebrew/kaihen) | `605b6ba` = tag `20261201.1` | GPL-2.0-only, `libkaihen/` ISC |
| [ouncebrew/ounce-hbloader](https://github.com/ouncebrew/ounce-hbloader) | `36b31e8` (2026-11-24) | ISC. kaiHEN's release pins `e34f4af` (`kaihen/Dockerfile:17`) |

## Bottom line

A forwarder is feasible with **no change to kaiHEN**, a **small change to ounce-hbloader**
(about 40 lines) and a **moderate addition to SeedSwap** (one new package builder plus a UI entry).

The design that falls out of the source:

1. **The HOME entry** is a tiny synthetic Switch 2 title installed by SeedSwap's existing
   "Add to HOME" pipeline: a Control NCA with your name and icon, a Program NCA whose ExeFS is
   `main` (ounce-hbloader) + `main.npdm` (a host game's signed policy), and a Meta NCA.
2. **No R needed**, because the hold-R check only decides whether kaiHEN *swaps* a game's code for
   hbloader. A title whose installed code already *is* hbloader starts it through the stock launch
   path.
3. **Which NRO to run** is read by hbloader from a small SD file keyed by its own program ID,
   instead of always loading `sdmc:/hbmenu.nro`.

## What each project does today

### ounce-hbloader

- **Verified.** It is the `main` module of a game process and always starts the menu:
  `MenuPath = "sdmc:/hbmenu.nro"` (`switch2/clean_main.cpp:20`); `runMenu()` builds an empty
  `HbloaderCycle` and loops on `hbloaderSwitch2Step(&cycle, &platform, MenuPath)`
  (`clean_main.cpp:1023-1033`).
- **Verified.** There is already a "run this NRO next" mechanism: `hbloaderSwitch2Select(cycle,
  path, argv)` (`switch2/cycle.c:24`) fills `next_path`/`next_argv`; `hbloaderSwitch2Step`
  (`cycle.c:39`) loads `next_path` if set, otherwise the menu. If a selected NRO fails to map it
  falls back to the menu rather than ending the process (`cycle.c:63-71`).
- **Verified.** The loop exits only when the *menu* returns without choosing a program
  (`clean_main.cpp:1030`). After any other NRO returns it reloads the menu.
- **Verified.** It has no notion of which title it runs as: no program-ID lookup, no arguments,
  no config file. It gets everything from kaiHEN: `ldrRoInitialize()` then
  `kaihenOpenHomebrewSession()` (`clean_main.cpp:58, 1081-1102`).
- **Verified.** It writes `sdmc:/kaihen/nro-cleanup.txt` after each NRO (`CleanupStatusPath`,
  `clean_main.cpp:22`), which is the only on-device diagnostic it has.

### kaiHEN

- **Verified.** The R check happens *before* kaiHEN knows which title is starting.
  `GameArm::waitForInput()` (`hen/source/game_arm.cpp:378`) polls `sampleOverrideButton()`
  (`:467`); only when the button is pressed does it park Loader's FS session, and only then does
  `receiveGameMount()` / `inspectGameRequest()` (`:412`) learn the title. The comment at `:606`
  says it directly: "Opening a game without R never parks Loader."
  **Consequence:** a per-title "always arm" rule inside HEN would mean parking Loader on every
  launch. That is the risky part of kaiHEN and should not be touched.
- **Verified.** An R launch of a Switch 2 game serves an ExeFS of exactly two files, `main`
  (hbloader, from `sdmc:/kaihen/bin/game/main`) and `main.npdm` (a game's signed policy):
  `writeExeFsPackage()` (`common/policy_package.cpp:90`), constants at `game_arm.cpp:27-30`.
- **Verified.** That policy is captured once, from the first game you R-launch, saved to
  `sdmc:/kaihen/bin/game/main.npdm`, and reused for every later R launch of any game
  (`GameArm::start()` `:153-167`, `capturePolicy()` `:661`). This corroborates SeedSwap's claim
  below that one Switch 2 game's signed policy is accepted for other `04` program IDs.
- **Verified.** LayeredFS replaces a title's code from the SD card with no R and no plugin:
  `sdmc:/kaihen/contents/<id>/exefs.nsp` "replaces all of the game's code files"; the game's own
  `main.npdm` is always used (`layeredfs/README.md`, "What a mod can replace"). It applies to
  program IDs accepted by `isApplicationProgramId()` (`layeredfs/program_id.hpp`): prefix `01` or
  `04`, low 56 bits >= `0x10000`.
- **Verified.** Any process that initializes kaiHEN's `ldr:ro` can get a HEN homebrew session;
  nothing ties it to an R launch. `RoCmd_GetHomebrewSession` (`ro/source/session.cpp:508`) calls
  `HenServer::createHomebrewSession()` (`hen/source/server.cpp:479`), which only needs a free slot.
- **Verified.** kaiHEN mainline has no signature patches. PR #34, which carried them, was closed
  unmerged; `grep` finds no `code_verification`/`signature_data` in the tree. Config keys are only
  `layeredfs.enabled`, `modules.attach`, `hbloader.override_key` (`hen/source/config.hpp`).

### SeedSwap

- **Verified.** "Add to HOME" installs a real title through ncm/ns: placeholders and content
  registration, content meta database, application record, launch version, control-cache
  invalidation. Entry point `home_install()` (`seedswap/source/home.c:2585`); platform calls
  declared in `source/platform.h:182-211` (`home_placeholder_create`, `home_content_register`,
  `home_meta_set`, `home_record_push`, `home_launch_version`, `home_control_invalidate`).
- **Verified.** It already builds a *synthetic* package from parts, for `.nup` dumps:
  `nupkg_build()` (`source/nupkg.c:574`) assembles a Program NCA (code + one-file RomFS), a Control
  NCA (`make_control()`/`make_nacp()`, `nupkg.c:428-466`, with typed name, publisher and icon via
  `NupHomeStyle`) and a Meta NCA with a hand-written `Application_<id>.cnmt`, then writes an
  `.nsp` to `SD:/switch/seedswap/home-build/`. Two helpers are already public:
  `nupkg_control_nca()` (`nupkg.c:350`) and `nupkg_stub_program()` (`nupkg.c:372`).
- **Verified.** A program stored in clear with a `04` ID is automatically given a "donor" host's
  signature: `job_open()` (`home.c:288`) sets `donor_sig` and calls `find_donor()` (`:1514`),
  `donor_npdm()` (`:1601`) swaps in the host's ACID, and `header_finish()`/`mark_header()`
  (`:1910`, `:1893`) mark the NCA header so the FS patch hands Loader the host's signature.
  Donors come from `SD:/switch/seedswap/hosts/<id>/main.npdm` + `codeinfo.bin` (`hosts.h`).
- **Verified.** Icons: JPEG, at most `HOME_ICON_MAX = 0x20000` bytes (`home.h`); `home_icon()`
  (`nupkg.c:439`) re-encodes other images. `home_set_icon()` (`home.c:2812`) changes it later.
- **Verified.** Safety rails that a forwarder inherits: `check_free()` (`home.c:2486`) refuses a
  title ID that exists on the console and is not SeedSwap's own; the install list is written
  before any content (`write_ini(j, false)`) so a half-finished install can be undone; failure
  paths call `undo()`; `home_remove()` (`:960`) and `home_repair_record()` (`:3313`) exist.
  At most `HOME_MAX_INSTALLS = 64` entries.
- **Verified.** It needs the user's `prod.keys` for packages stored in clear, to encrypt the NCA
  header (`job_open()`, "This game's files are not encrypted. prod.keys is needed").
- **Verified.** It depends on its own FS patch plugin, `seedswap-sig.nso`
  (`seedswap/plugin/`, commands in `source/sigcmd.h`): FS opens NCAs whose header signature fails,
  and hands Loader the signature/hash carried in a marked header.
- **Claimed by upstream.** "A Switch 2 game ACID allows the whole 0x04 application range"
  (`home.c:1393`). Loader still checks the ACID's program-ID range (`npdm_acid_covers()`,
  `hosts.c:130`); if a donor does not cover the ID, SeedSwap logs "Loader will refuse the launch"
  (`home.c:1583-1586`). The exact bounds of a real ACID were not visible in source.

## How they combine

| Need | Provided by | Change needed |
|---|---|---|
| HOME entry with custom name and icon | SeedSwap `nupkg.c` Control NCA builder + `home_install()` | New builder that takes a name, icon and ID instead of a `.nup` |
| Code that Loader will start | SeedSwap donor signing (`find_donor`, `donor_npdm`, `mark_header`) + `seedswap-sig` plugin | None |
| Launch without R | Stock launch of an installed title; kaiHEN's arming is bypassed entirely | None |
| Homebrew environment in that process | kaiHEN RO + HEN homebrew session, available to any process | None |
| Run a chosen NRO instead of hbmenu | ounce-hbloader `hbloaderSwitch2Select()` | Read a per-title config, select it, exit when it returns |

### The hbloader change (minimal)

In `runMenu()` (`clean_main.cpp`), before the loop:

1. Get the process's program ID. **Theoretical:** `svcGetInfo(InfoType_ProgramId)` should work
   (svc `0x29` is inside `GameSyscallHints`, `clean_main.cpp:34`), but hbloader does not call it
   today. Fallback that exists in source: `HenApplicationLaunchStatus.program_id` from HEN command
   25 (`libkaihen/include/kaihen/protocol.h:218`).
2. Read a small file from the already-open SD filesystem (`clean.sd`), for example
   `/config/nro-forwarder/<16-hex-id>.ini` with `path=` and optional `argv=`.
3. If present and valid, call `hbloaderSwitch2Select(&cycle, path, argv)` and set a `forwarder`
   flag.
4. In the loop, break when `forwarder` is set and `cycle.next_path` is empty after a step, so
   quitting the NRO returns to HOME instead of opening hbmenu.

With no config file the loader behaves exactly as today, so one binary serves both roles. The
modified loader should still ship **only inside forwarder titles**; leave
`sdmc:/kaihen/bin/game/main` stock so a loader bug cannot break hbmenu.

### The SeedSwap change

Add a forwarder builder next to `nupkg_build()` in `nupkg.c` (same file, so it can reuse the
static helpers `make_nacp`, `write_titles`, `home_icon`, `pfs_section`, `ivfc_section`,
`nca_finish`, `file_sink`). Inputs: display name, publisher, icon, title ID, path to the loader
`main`, and the donor's `main.npdm`. It writes the same three-NCA `.nsp`, which then goes through
the unchanged `home_install()` with `HomeTarget{where, HOME_FILES_DUMP, stub_package = true}`
(the combination `ui.c:941-946` already uses). Plus: one HOME-page menu entry, a file picker for
the NRO, and writing/removing the forwarder's config file alongside install/remove.

The forwarder's `main.npdm` should be the donor's own NPDM with only the ACI0 program ID changed
(ACI0 is not signed). That hits the simplest branch of `donor_npdm()` (equal ACID size).

## Verified vs theoretical

**Verified in source**

- hbloader always loads hbmenu and has a ready-made select/step API.
- kaiHEN's R check precedes title identification; changing it is invasive.
- LayeredFS `exefs.nsp` replaces a title's code with no R.
- Any RO-initialized process can open a HEN homebrew session.
- SeedSwap can build and install a synthetic three-NCA title with a custom name and icon, and
  donor-signs `04` programs stored in clear.
- SeedSwap refuses to overwrite titles it did not install, and can remove its own.

**Theoretical (must be proven on hardware, in this order)**

1. hbloader as the sole `main` of a title started *without* R runs correctly. The ExeFS shape
   matches an R launch, but the delivery path (LayeredFS or an installed NCA) differs.
   Cheap test with zero code changes: put stock hbloader in an `exefs.nsp` in an existing game's
   `kaihen/contents/<id>/` folder; that game's icon should open hbmenu with no button held.
2. hbloader can read its own program ID.
3. A synthetic title with an invented `04` ID is accepted by ns/HOME and by the donor's ACID range.
4. The process ending returns cleanly to HOME, with no "software closed" error dialog.

## Limitations and risks

- **Not persistent.** Forwarders start only while kaiHEN is running. After every reboot: start
  kaiHEN, then open SeedSwap once (it hands FS's process handle to the plugin; the plugin does not
  ask HEN itself because of a known RO/HEN deadlock, `plugin/source/main.c:7-9`). Tapping a
  forwarder before that can flag it "Corrupted data"; `home_repair_record()` clears the flag.
- **Ban risk.** Same as any SeedSwap HOME install: unsigned content and a patched FS. SeedSwap's
  README says to keep the console offline.
- **Brick risk.** Installs write to ncm's database and ns's records. SeedSwap's own warning is
  "rare, but it can happen". SeedSwap 1.3.0 had a black-screen bug whose fix was deleting
  `SD:/kaihen/plugins/seedswap-sig.nso` from a PC (`INSTALL.md`, Problems).
- **Storage.** Installed titles on the SD card require a microSD Express card; otherwise part of
  the install goes to system memory (`INSTALL.md` section 3, `home_where_ready()`).
- **Requirements.** Firmware 23.0.1, kaiHEN 20261201.1, `prod.keys` from the console, and at least
  one Switch 2 host whose NPDM and code data SeedSwap has captured.
- **FS builds.** LayeredFS and the plugin only work on FS builds they have fingerprints for; a
  firmware update breaks both.
- **Version drift.** SeedSwap describes itself as changing between versions; `nupkg.c` and
  `home.c` internals may move. Pin commits.
- **Licences.** A SeedSwap fork is GPL-2.0; hbloader changes are ISC.
- **Not addressed here.** A persistent or boot-time forwarder, forwarders with a `01` ID, and
  removing the "open SeedSwap once per boot" step all need new mechanisms that no repo has today.
