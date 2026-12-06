# NRO Forwarder NX2: Architecture

How a HOME-menu icon on a Switch 2 starts a homebrew `.nro` with no button held, which existing
code does each part, and what this project adds. File and line references are to the pinned
commits listed in [CLAUDE.md](CLAUDE.md).

This document describes the intended design. Nothing in it has been run on a console yet; the
[Verification status](#verification-status) table says what is proven and how.

## Overview

A forwarder is a tiny installed title. Its icon and name are whatever the user chose; its code is
the homebrew loader; a small file on the SD card tells the loader which `.nro` to run.

```
HOME menu icon  "My App"
      |  tap, no button held
      v
Installed title 04xxxxxxxxxxx000            <- built and installed by SeedSwap (this project's builder)
  Control NCA   name + icon
  Program NCA   ExeFS: main       = ounce-hbloader (this project's build)
                       main.npdm  = a host game's signed policy, ACI0 program ID changed
  Meta NCA      content list
      |  stock launch path: ns -> pm -> Loader -> FS
      |  FS is patched by SeedSwap's seedswap-sig plugin so the unsigned title opens
      v
hbloader process
      |  ldr:ro (kaiHEN RO) -> HEN homebrew session
      |  reads SD:/config/nro-forwarder/<program id>.ini
      v
sdmc:/switch/myapp.nro runs  ->  returns  ->  process ends  ->  HOME
```

Three projects are combined. Only two are changed.

| Project | Role here | Changed |
|---|---|---|
| kaiHEN | Runtime: `ldr:ro` service, HEN homebrew session, SM proxy, SD access | No |
| ounce-hbloader | The title's code: maps and runs the NRO | Yes, small |
| SeedSwap | Builds the title, signs it with a donor, installs it, removes it | Yes, additive |

## Why no R is needed

kaiHEN's R check decides whether to *swap* a game's code for hbloader at launch. It samples the
button before it knows which title is starting: `GameArm::waitForInput()`
(`kaihen/hen/source/game_arm.cpp:378`) polls `sampleOverrideButton()` (`:467`), and only after a
press does it park Loader and learn the title in `inspectGameRequest()` (`:412`). "Opening a game
without R never parks Loader" (`:606`).

A forwarder never enters that path. Its installed code already is hbloader, so the unmodified
launch path starts it. kaiHEN's arming logic is neither used nor changed.

A per-title "always arm" rule inside HEN was rejected: it would require parking Loader on every
launch, which is the most delicate part of kaiHEN.

## Components

### 1. The forwarder title

Built by a new function beside `nupkg_build()` (`SeedSwap/seedswap/source/nupkg.c:574`), which
already assembles the same three NCAs for `.nup` dumps.

| Part | Contents | Existing code reused |
|---|---|---|
| Program NCA, ExeFS | `main` (hbloader), `main.npdm` | `pfs_section()`, `stage_pfs0_header()` |
| Program NCA, RomFS | One small note file | `nupkg_small_romfs()`, `ivfc_section()` |
| Control NCA | `control.nacp` with the name and publisher, icon JPEG | `make_nacp()` (`:428`), `write_titles()`, `home_icon()` (`:439`) |
| Meta NCA | `Application_<id>.cnmt` listing the other two | The cnmt block in `nupkg_build()` |
| Package | `.nsp` in `SD:/switch/seedswap/home-build/`, deleted after install | `file_sink()`, `nca_emit()` |

The ExeFS shape, `main` plus `main.npdm` and nothing else, is the same one kaiHEN serves for an
R launch (`writeExeFsPackage()`, `kaihen/common/policy_package.cpp:90`).

`main.npdm` is the donor host's own NPDM with one field changed: the ACI0 program ID. ACI0 is not
signed, the ACID is. Keeping the donor's layout means `donor_npdm()` (`home.c:1601`) takes its
simplest branch, where the ACIDs are the same size.

Icon limit: JPEG, at most `HOME_ICON_MAX` = `0x20000` bytes (`home.h`).

### 2. Signing and installation (SeedSwap, unchanged)

The package goes through `home_install()` (`home.c:2585`) with
`HomeTarget{where, HOME_FILES_DUMP, stub_package = true}`, the combination the HOME page already
uses for `.nup` packages (`ui.c:941-946`).

```
home_install()
  home_check()            dry run: can this be installed?
  job_open()              a 04 program stored in clear -> donor_sig = true -> find_donor()
  check_free()            refuse an ID that exists and is not SeedSwap's own
  write_ini(incomplete)   install list written first, so a partial install can be undone
  install_item() x3       NCAs into ncm placeholders, registered as content
     donor_npdm()         host's ACID into main.npdm
     header_finish()      mark_header(): header carries the host's signature and hash
  home_meta_set()         content list into ncm's database
  home_record_push()      application record into ns  -> icon appears on HOME
  home_launch_version(), home_control_invalidate()
  write_ini(complete)
  any failure -> undo()
```

The trust chain at launch:

1. FS opens the NCA although its header signature is invalid. This is the seedswap-sig plugin
   (`SeedSwap/seedswap/plugin/`, commands in `source/sigcmd.h`).
2. Loader checks the program's code signature against the key in `main.npdm`'s ACID. The plugin
   makes FS hand Loader the donor host's signature and header hash, carried in the marked header.
3. Loader checks the ACID is Nintendo-signed (it is the host's real one) and that the program ID
   lies in the ACID's range (`npdm_acid_covers()`, `hosts.c:130`).

Donor material comes from the owner's console: `SD:/switch/seedswap/hosts/<id>/main.npdm` and
`codeinfo.bin`, captured by SeedSwap when a host game starts with signature patches on.

### 3. The loader (ounce-hbloader, changed)

Upstream always runs the menu: `MenuPath = "sdmc:/hbmenu.nro"` (`switch2/clean_main.cpp:20`),
and `runMenu()` (`:991`) loops on `hbloaderSwitch2Step()` until the menu returns without choosing
a program (`:1023-1033`).

The change, all in or beside `runMenu()`:

```
runMenu()
  open HEN session, SD filesystem                       (unchanged)
  program_id = svcGetInfo(InfoType_ProgramId)           (new)
  read /config/nro-forwarder/<program_id>.ini           (new, parser in forwarder.c)
  valid?  hbloaderSwitch2Select(&cycle, path, argv)     (existing API, cycle.c:24)
          forwarder = true
  loop:
    hbloaderSwitch2Step()                               (unchanged)
    forwarder && next_path empty  -> leave the loop     (new)
    menu returned with no choice  -> leave the loop     (unchanged)
```

Properties this gives:

- No config file, or an invalid one: identical to upstream. One binary serves both roles.
- Target NRO cannot be mapped: upstream's fallback in `hbloaderSwitch2Step()` opens hbmenu
  (`cycle.c:63-71`). This is kept as the safe failure.
- An NRO that chain-loads another through `next_path` keeps working.
- Target NRO returns: the process ends and HOME comes back.

The parser lives in a new `switch2/forwarder.c` in plain C with no libnx dependency, so it is
tested on the Mac.

### 4. The runtime (kaiHEN, unchanged)

hbloader depends on kaiHEN exactly as it does after an R launch:

- `ldr:ro` is kaiHEN's RO, registered system-wide. It maps NROs into the caller.
- `RoCmd_GetHomebrewSession` (`ro/source/session.cpp:508`) gives a HEN session to any
  initialized client; `HenServer::createHomebrewSession()` (`hen/source/server.cpp:479`) only
  needs a free slot. Nothing ties it to an R launch.
- HEN supplies the SD filesystem root, the process handle and a per-program SM proxy session.

LayeredFS is not part of the shipped design. It is used only in Phases 1 and 2 as a test rig:
`SD:/kaihen/contents/<id>/exefs.nsp` replaces an existing game's code with hbloader, which proves
the no-R premise before anything is installed.

## Data formats and locations

### Forwarder config

`SD:/config/nro-forwarder/<16 lowercase hex program ID>.ini`, at most 4 KiB.

```ini
; required
path=sdmc:/switch/myapp/myapp.nro
; optional, appended after the path as the NRO's arguments
argv=--fullscreen
```

`path` must start with `sdmc:/`, fit `HBLOADER_NEXT_PATH_BYTES` (512), contain no control
characters and name an existing file. Blank lines, CR, and lines starting with `;` or `#` are
ignored.

SeedSwap writes this file before `home_install()` and deletes it if the install fails or when the
forwarder is removed. Changing a forwarder's target only rewrites this file.

### Title IDs

A forwarder ID must:

- start with `04` and have low 56 bits >= `0x10000` (`isApplicationProgramId()`,
  `kaihen/layeredfs/program_id.hpp`);
- end in `000` (application base ID; the cnmt uses `id | 0x800` for the patch ID and
  `id + 0x1000` for add-on content);
- lie inside the donor ACID's program-ID range;
- not exist on the console (`check_free()`, `home.c:2486`).

The reserved range is **not chosen yet**. Phase 3 logs the real range of each donor on the
owner's console, then fixes the range in one header constant. SeedSwap's source says a Switch 2
game's ACID "allows the whole 0x04 application range" (`home.c:1393`); that is upstream's claim.

### SD card layout

| Path | Owner | Purpose |
|---|---|---|
| `SD:/config/nro-forwarder/<id>.ini` | This project | Which NRO each forwarder runs |
| `SD:/switch/seedswap/home/<id>.ini` | SeedSwap | Install record; what Remove undoes |
| `SD:/switch/seedswap/home-build/` | SeedSwap | Temporary package during install |
| `SD:/switch/seedswap/hosts/<id>/` | SeedSwap | Donor NPDM and code data |
| `SD:/switch/seedswap/icons/` | SeedSwap | Pictures the user can pick as icons |
| `SD:/switch/seedswap/forwarder/main` | This project | Loader binary, Phases 3 and 4 only; embedded in `seedswap.nro` from Phase 5 |
| `SD:/kaihen/plugins/seedswap-sig.nso` | SeedSwap | FS patch plugin, started by kaiHEN |
| `SD:/kaihen/bin/game/main` | kaiHEN | Stock loader for R launches. Never replaced. |
| `SD:/switch/prod.keys` | Owner | Header key, needed to store the NCA headers |

## Failure behaviour

| Situation | Result | Recovery |
|---|---|---|
| Config file missing or malformed | hbmenu opens | Fix or rewrite the `.ini` |
| Target NRO deleted | hbmenu opens | Restore the NRO or change the target |
| kaiHEN not running | Title cannot start | Start kaiHEN, open SeedSwap once |
| Tapped after reboot before SeedSwap was opened | May be flagged "Corrupted data" | `home_repair_record()` (`home.c:3313`) |
| Install interrupted | `undo()` removes what was written | Remove from HOME if an incomplete entry remains |
| Loader bug | Only forwarders affected; R launch uses the stock loader | Remove the forwarder |
| Plugin problem at boot | SeedSwap's documented fix | Delete `SD:/kaihen/plugins/seedswap-sig.nso` from a computer |

The outcomes in the first five rows are predictions from source until Phase 5 tests them.

## Verification status

`VERIFIED-SOURCE` means read at the pinned commit. `UNVERIFIED` means it depends on console
behaviour nobody on this project has observed. Update this table when a phase produces a result.

| Claim | Status | Proven in |
|---|---|---|
| hbloader always loads hbmenu and exposes select/step | VERIFIED-SOURCE | |
| kaiHEN's R check precedes title identification | VERIFIED-SOURCE | |
| Any RO-initialized process can open a HEN session | VERIFIED-SOURCE | |
| LayeredFS `exefs.nsp` replaces a title's code without R | VERIFIED-SOURCE | |
| SeedSwap builds and installs a synthetic three-NCA title with a custom name and icon | VERIFIED-SOURCE | |
| SeedSwap donor-signs a `04` program stored in clear | VERIFIED-SOURCE | |
| SeedSwap refuses IDs it did not install and can remove its own | VERIFIED-SOURCE | |
| hbloader runs correctly as a title's `main` when started without R | UNVERIFIED | Phase 1 |
| hbloader can read its own program ID with `svcGetInfo` | UNVERIFIED | Phase 2 |
| Process exit after the NRO returns goes to HOME with no error dialog | UNVERIFIED | Phase 2 |
| The donor ACID range covers a private `04` ID range | UNVERIFIED (upstream claims it) | Phase 3 |
| ns and HOME accept a title with an invented ID | UNVERIFIED | Phase 4 |
| An installed forwarder starts and can be removed cleanly | UNVERIFIED | Phase 4 |

## Design decisions

| Decision | Reason | Alternative rejected |
|---|---|---|
| Install a real title | The only way to get a HOME icon with its own name and picture | Overriding an existing game with LayeredFS: no R needed, but the icon and name stay the game's and the game is unusable meanwhile |
| Leave kaiHEN alone | A title whose code is hbloader needs no arming | Per-title arming in `GameArm`: parks Loader on every launch |
| Config file keyed by program ID | One loader binary for every forwarder; target can change without reinstalling | Baking the path into each `main`: needs NSO patching on the console. Reading it from the title's RomFS: hbloader has no RomFS access path today |
| Reuse `home_install()` untouched | It already has the undo paths, ownership checks and donor signing | A separate installer: duplicates the riskiest code |
| New builder inside `nupkg.c` | Reuses that file's static helpers without exporting or moving them | A new source file: would force changes to existing declarations |
| Modified loader only inside forwarders | A loader bug cannot break hbmenu or R launches | Replacing `SD:/kaihen/bin/game/main` |
| SD card as first install target | Keeps writes off system memory | System memory first |

## Limitations

- **Not persistent.** Forwarders work only while kaiHEN runs. After every reboot: start kaiHEN,
  then open SeedSwap once so it can hand FS's process handle to its plugin
  (`plugin/source/main.c:7-9` explains why the plugin does not fetch it itself).
- **Ban and brick risk** are those of any SeedSwap HOME install: unsigned content, a patched FS
  process, and writes to the console's title database. The console stays offline.
- **Storage.** SD installs need a microSD Express card; otherwise part of the install goes to
  system memory.
- **Prerequisites.** `prod.keys` from the owner's console and at least one captured Switch 2 host.
- **Firmware-locked.** LayeredFS and the plugin recognise specific FS builds; a system update
  breaks both.
- **Capacity.** `HOME_MAX_INSTALLS` = 64 SeedSwap installs in total, games and forwarders together.
- **Out of scope.** Boot-time or persistent forwarders, `01`-ID forwarders, and removing the
  once-per-boot SeedSwap step all need mechanisms none of the three projects has.
