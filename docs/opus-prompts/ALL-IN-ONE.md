# Switch 2 HOME‑menu NRO forwarders — complete prompt pack (single file)

> **This is the bundled, paste‑ready version of the five‑file pack**, for handing to **Opus 5.5** in one
> go. The original five files map to the five parts below. Where a part says "read `01-findings.md`" or
> "see `03-phase-prompts.md`", it means the correspondingly‑titled **Part** of this document.
>
> Suggested use: paste **Part 3 (Master prompt)** as Opus 5.5's opening message, keep **Part 2
> (Findings)** and **Part 5 (Operations)** as reference, and run **Part 4 (Phase prompts)** one phase at
> a time, confirming each phase's on‑hardware test before the next.

## Contents
1. Part 1 — README / overview
2. Part 2 — Findings (verified vs theoretical; the ground truth)
3. Part 3 — Master prompt (seed this into Opus 5.5)
4. Part 4 — Phase prompts (Phase 0–5)
5. Part 5 — Operations reference (Mac setup · testing · deployment · debugging · GitHub)

---

<a id="part-1"></a>
# Part 1 — README / overview


A development kit of prompts for **Opus 5.5** to build a tool that puts **HOME‑menu forwarders** on a
**Nintendo Switch 2** — tiles with a **custom name and icon** that launch a chosen homebrew **`.nro`**
file **without holding R** — by combining three open‑source projects with **minimal code changes**.

Built from a direct reading of the actual source of:
- **SeedSwap v1.4.0** (`Hinoaaaaaf212/SeedSwap`, tag `v1.4.0`) — HOME install + signature‑patch plugin.
- **kaiHEN 20261201.1** (`ouncebrew/kaihen`) — the runtime (HEN, RO/`ldr:ro`, LayeredFS, `libkaihen`).
- **ounce‑hbloader** (`ouncebrew/ounce-hbloader`) — the NRO launcher.

Target: Switch 2 on **firmware 23.0.1** running **kaiHEN 20261201.1**.

## Files

| File | What it is |
|---|---|
| `00-README.md` | this index |
| `01-findings.md` | the source analysis: what's **verified** vs **theoretical**, with file/function references and the architecture decision — **read this first** |
| `02-master-prompt.md` | the master prompt to seed Opus 5.5 (role, constraints, architecture, principles) |
| `03-phase-prompts.md` | Phase 0–5 prompts, each with Mac steps, on‑console test, debugging, GitHub, acceptance criteria, rollback |
| `04-operations.md` | consolidated quick reference: Mac setup, hardware testing, deployment, debugging, GitHub/licensing |

## How to use

1. Read `01-findings.md` yourself so you know what is proven and what is risky.
2. Paste `02-master-prompt.md` into Opus 5.5 as the opening/system message.
3. Hand it `01-findings.md` and `04-operations.md` as reference.
4. Run `03-phase-prompts.md` **one phase at a time**, confirming each phase's hardware test before the
   next. Keep `04-operations.md` open for the recurring commands.

## The one‑paragraph architecture

There is **no kaiHEN setting that auto‑opens homebrew without a button**, and **Loader always verifies
program signatures** (the stack substitutes genuine signatures, never forges them). So a forwarder must be
a **launched title whose code path you control**, running custom code only under a **genuinely‑signed
host identity**. The plan: a tiny change to ounce‑hbloader so it boots a *specified* NRO instead of
hbmenu; kaiHEN **LayeredFS** serves that modified hbloader as the code of a **real host title** you own,
so tapping it on HOME (no R) boots your NRO (SD‑only, reversible — Phases 1–3); then SeedSwap's **`home.c`**
mechanism gives the HOME tile a **custom name and icon** (the one NAND‑writing step — Phase 4). The
make‑or‑break unknown is **Constraint E** (whether a HOME‑launched, LayeredFS‑overlaid hbloader can get a
homebrew session and map an NRO in‑process); Phase 3 tests it before any NAND is touched.

## ⚠️ Safety

These are CFW operations on a modified console. They can **permanently brick** it or get it **banned**.
The console must stay on **fw 23.0.1** and **offline**, must never be updated, and must always retain the
**hold‑R → hbmenu** recovery path. SD‑only changes are reversible by deleting a folder; the NAND step
(Phase 4) requires a full NAND backup and a proven removal path first. Use only your own homebrew; no
game dumps, keys, or copyrighted content are involved. This pack describes building forwarders for the
user's own homebrew — not circumventing any protection for unlawful ends.

## Scope boundaries

In scope: launching homebrew `.nro` files from custom HOME tiles. Out of scope and intentionally excluded:
SeedSwap's game‑dump conversion, DLC, saves and mods; any key handling; any copyrighted game content.

---

<a id="part-2"></a>
# Part 2 — Findings


**Scope.** This document records what the actual source code of the three projects shows, so that
the master/phase prompts rest on verified facts rather than guesses. It distinguishes **VERIFIED**
(read directly in the source) from **THEORETICAL** (plausible from the source but not proven to work
for *this* use case, and must be validated on hardware). "Forwarder" here means a **HOME‑menu entry,
with a custom name and icon, that launches a homebrew `.nro` file** — the legitimate Switch‑1‑style
forwarder concept. No game piracy, key sharing, or copyrighted content is involved or required.

> ⚠️ Everything below targets **firmware 23.0.1** and **kaiHEN 20261201.1**, the versions SeedSwap
> 1.4.0 pins. These are modified‑console (CFW) operations that can **brick** or get a console
> **banned**. The prompts treat brick/ban avoidance as a first‑class requirement.

---

## 1. The three projects (as of this review)

| Project | Repo | Pinned ref read | License | Role in a forwarder |
|---|---|---|---|---|
| **SeedSwap** | `Hinoaaaaaf212/SeedSwap` | tag **v1.4.0** (`b80fd1d`) | GPL‑2.0‑only | HOME‑menu install (custom name + icon) and the signature‑patch plugin |
| **kaiHEN** | `ouncebrew/kaihen` | release **20261201.1** (`605b6ba`) | GPL‑2.0‑only (libkaihen ISC) | the runtime: HEN, RO (`ldr:ro`), LayeredFS, homebrew API |
| **ounce‑hbloader** | `ouncebrew/ounce-hbloader` | `36b31e8` | ISC | the program that actually maps and runs an `.nro` |

Supporting repos read: `ouncebrew/ounce-hbmenu` (nx‑hbmenu port), `ouncebrew/libounce`
(libnx‑compatible library), `ouncebrew/ounce-devkit` (toolchain).

---

## 2. ounce‑hbloader — how an NRO is actually launched (VERIFIED)

Files: `switch2/clean_main.cpp`, `switch2/cycle.c`, `switch2/cycle.h`, `switch2/config.c`,
`switch2/config.h`, `switch2/entry.h`.

- kaiHEN runs the hbloader **inside a game process**; the hbloader starts `sdmc:/hbmenu.nro`, runs the
  program the user picks, and returns to hbmenu on exit (`README.md`).
- `clean_main.cpp:20` — `constexpr char MenuPath[] = "sdmc:/hbmenu.nro";`
- `runMenu()` (≈`clean_main.cpp:993`) builds a `HbloaderCycle cycle = {}` (so `next_path` starts empty)
  and loops over `hbloaderSwitch2Step(&cycle, &platform, MenuPath)`.
- `cycle.c:55` — `const int is_menu = !cycle->next_path[0];` When `next_path` is empty the step loads
  **MenuPath** (hbmenu). A running NRO can set the next target via homebrew ABI config entry 2
  (`HBLOADER_ENTRY_NEXT_LOAD`), which hbmenu uses to chain‑load the app you pick.
- `cycle.c:24` — `hbloaderSwitch2Select(cycle, path, argv)` copies a path+argv into
  `cycle->next_path`/`next_argv`. This is the single choke point that decides *what* runs next.
- `clean_main.cpp:1024` — the loop records `running_menu = cycle.next_path[0]=='\0'` and
  `clean_main.cpp:1030` breaks the loop (process exits, returns to HOME/system) only when the menu was
  what ran and nothing queued a next load.
- `config.c:33` + `config.h` — `HBLOADER_ENTRY_NEXT_LOAD` (key 2) carries `next_path`/`next_argv` to the
  launched program using the **standard libnx homebrew ABI**, so ordinary libnx homebrew runs unchanged.
- The loader opens the SD card, HEN filesystem root and process handle via the **kaiHEN homebrew
  session** it already holds (`getHomebrewSession`, `henGetFilesystemRoot`, `henGetProcessHandle`).

**Implication (VERIFIED mechanism).** To make a forwarder boot a *specific* NRO instead of hbmenu, you
seed `cycle.next_path`/`next_argv` with the target path **before** the loop (one call to
`hbloaderSwitch2Select`), and change the exit rule so the process exits after that NRO returns instead
of falling back to hbmenu. This is a **small, localized change** to `runMenu()` only — no change to
`cycle.c`/`config.c` ABI. Where the target path comes from (a per‑forwarder config file) is the only
new input.

---

## 3. kaiHEN — the runtime and its three relevant subsystems

### 3.1 Game arming and the "hold R" behavior (VERIFIED)

Files: `hen/README.md`, `hen/source/game_arm.cpp`, `hen/source/config.cpp`,
`hen/source/application_launch_hook.cpp`.

- `hen/README.md` → "Run a native game by holding R. The second launch and onwards will launch into
  hbmenu." The **R hold is only the mechanism for taking over a *natively launched game*** and swapping
  in the hbloader. It is not involved in launching an already‑installed title.
- `game_arm.cpp:467 sampleOverrideButton()` samples HID; `waitForInput()` (`:378`) proceeds only when
  the override button is pressed. The button is configurable but holding it is mandatory for the
  game‑takeover path.
- `config.cpp` / `config.hpp` / `hen/README.md` — `sdmc:/kaihen/config/kaihen.ini`,
  `[hbloader] override_key` (default `R`), parsed in `config_file.cpp parseButton()`. Atmosphère's `!`
  ("open hbmenu *unless* the button is held", i.e. auto‑open) is **explicitly not supported**
  (`hen/README.md` table).

**Implication (VERIFIED).** There is **no kaiHEN setting that auto‑opens homebrew without a button**.
"Launch without holding R" therefore cannot be achieved by configuring kaiHEN; it requires the thing you
tap on HOME to *be a title/host whose code path we control* (Sections 4–5). This is exactly why a
HOME‑menu forwarder is the right shape for the request.

### 3.2 LayeredFS — serving custom code to a launched title (VERIFIED, and the key enabler)

Files: `layeredfs/README.md`, `hen/source/layeredfs_*`, and SeedSwap's `seedswap/source/klfs.h`
(which documents kaiHEN's LayeredFS contract precisely).

From `klfs.h` (SeedSwap's own notes on kaiHEN's LayeredFS, "level 3" = kaiHEN 20261201+):

- A title's files come from `SD:/kaihen/contents/<folder>/` (`romfs.bin`, `exefs.nsp`, `romfs/`,
  `exefs/`), **read at every launch**. Mods apply to games launched **normally — no R**.
- 20261128 serves `04` IDs (Switch 2 games/Editions); 20261128.1 adds `01` IDs (Switch 1 games).
- **Level 3** (20261201+): `romfs.bin` may be split parts; `romfs.replace` makes the image the whole
  RomFS; **`exefs/main.npdm` is used when it carries the host's ACID and ACI0** (so the title keeps its
  own stack size / address space).
- **"With `exefs.nsp` present, none of the host's own code files is served."**

**Implication (VERIFIED mechanism, THEORETICAL for our payload).** kaiHEN LayeredFS can **wholly replace
the executable code of a title you launch from HOME** with a custom `exefs.nsp`, while borrowing the
host title's signed `main.npdm` (ACID/ACI0). SeedSwap already uses this to run *a different game* inside
a "host". Running an **hbloader‑style program** (instead of a game) through the same path is the same
mechanism — but that specific payload (a program that then opens a homebrew session and maps an NRO
in‑process) is **not something SeedSwap does**, so it is THEORETICAL until tested (see §6, Constraint E).

### 3.3 RO, the homebrew session, and `ro:dmnt` (VERIFIED)

Files: `ro/README.md`, `libkaihen/include/kaihen.h`, `libkaihen/include/kaihen/protocol.h`,
`libkaihen/include/kaihen/patch.h`, `libkaihen/include/kaihen/plugin.h`.

- RO serves **`ldr:ro`** in native service spaces 1 and 2. "Each client supplies its own process handle
  through Initialize." Command **65004 `GetHomebrewSession`** "asks HEN for an independent homebrew
  session and returns its client handle."
- `kaihen.h` — "An NRO that hbloader starts gets RO's `ldr:ro` session as a **service override**."
  `kaihenGetRoSession()` = `smGetServiceOverride(smEncodeName("ldr:ro"))`;
  `kaihenOpenHomebrewSession(ro, out)` issues command 65004; HEN commands are in `protocol.h` v14
  (e.g. 16 `GetFilesystemRoot`, 18 `GetProcessHandle`, 26 `GetCurrentGameProcessHandle`,
  27 `GetFilesystemProcess`).
- `kaihenAttachRoSession()` binds a **new** `ldr:ro` session to the calling process (needed when the
  process was *not* started by the hbloader, i.e. it has no pre‑opened override).
- `ro:dmnt` (`patch.h`, `kaihen.h`) exposes FS‑code patch/read/write and application‑memory commands.

**Implication.** Any process that can reach `ldr:ro` and Initialize with its own process handle can, in
principle, obtain a HEN homebrew session — not only the hbloader. This is what *could* let a
HOME‑launched forwarder behave like the hbloader. VERIFIED that the API exists and is global;
THEORETICAL that a HOME‑launched, LayeredFS‑overlaid title is allowed to use it and has the NPDM
permissions to map/execute an NRO in‑process (§6, Constraint E).

---

## 4. SeedSwap v1.4.0 — the two reusable capabilities

SeedSwap is a large app (`seedswap/source/` ≈ 57k LoC incl. `font_data.c`). Only two parts matter for a
forwarder; the rest is game dump conversion/DLC/mods and is **out of scope**.

### 4.1 "Add to HOME": install a title with a custom name + icon (VERIFIED)

File: `seedswap/source/home.c` (1911 LoC) + `home.h`.

- `home_install()` installs a game dump "**as a real console title, with its own HOME menu icon**": the
  NCAs go to the SD card through **ncm**; a content record goes to **ns**; control data is given another
  icon and re‑emitted (`home.h` header comment).
- Custom **icon**: `home_install(..., const uint8_t *icon, size_t icon_n, ...)` "replaces every icon in
  its control data" (`home.c` control‑fix path around `control_fix()`/`nacp_apply()`).
- Custom **name**: `nacp_what()`/`nacp_apply()` (`home.c:716`,`:740`) rewrite the NACP, including the
  name when the control data has none (made‑up names get spaced). NACP offsets are defined at
  `home.c:585‑592`.
- It records its own installs in `SD:/switch/seedswap/home/<app>.ini` and `home_remove()` undoes exactly
  those (record, content lists, NCAs, code‑verification files). `home_hide_update()` /
  `home_show_updates()` manage the system version list with a backup so it can be undone.

**Implication.** `home.c` is the **only** piece in any of the three projects that puts a **custom name +
icon on the HOME menu**. It is also the **only piece that writes to the system content database (ncm) and
record database (ns)** — i.e. the **single most brick‑prone component**. It is **game‑centric**: it
assumes the program NCA being installed is a *real, signed game* whose original header signature it
preserves (see §4.3). Reusing it to install a *forwarder* requires either (a) supplying a genuinely‑signed
"host" program identity, or (b) new code — this is the central design tension (§5, §6).

### 4.2 The signature‑patch plugin (VERIFIED)

Files: `seedswap/plugin/source/main.c` (354 LoC), `sig.c` (441), `sig.h`, `sigcmd.h`;
`seedswap/plugin/README.md`.

- Deployed to `SD:/kaihen/plugins/seedswap-sig.nso`; kaiHEN starts it and lists its service.
- It patches **FS** code by byte‑pattern through **RO's `ro:dmnt`** using libkaihen `kaihen/patch.h`
  (`ouncehenInstallFsCodePatch`, etc. in `main.c`). It needs **FS's process handle**, which SeedSwap
  hands it (`SIGCMD_GIVE_FS_PROCESS`) from HEN command 27 (`henGetFilesystemProcess`, 20261201.1+). The
  plugin must **not** ask HEN itself — RO↔HEN can deadlock — hence "open SeedSwap once per boot"
  (`plugin/README.md`).
- Patches (`sig.h`): `SIG_HDR1/HDR2` (FS accepts an NCA whose header fails the fixed‑key sig check),
  `SIG_SAVE` (Switch 2 save mounts without a signed extra‑data block), `SIG_CODEINFO` (FS hands Loader a
  **substitute signature + header hash** so Loader's always‑on program‑header check passes),
  `SIG_READER` (Switch‑1‑format dump opens as Switch 2 content).

### 4.3 The hard constraint this exposes (VERIFIED — read carefully)

`sig.h` `SIG_CODEINFO` and `home.h` together state: **Loader always checks a program NCA's header
signature against the key in `main.npdm` (retail always does).** kaiHEN/SeedSwap **do not forge
signatures**; they make FS hand Loader a **genuine (signature, header‑hash) pair taken from a real signed
program** — the game's own (restored from `code_verification.bin`) or a host's. `klfs.h` documents the
same file: kaiHEN writes `code_verification.bin` / `signature_data` so Loader's check on a modified
program passes.

**Implication (critical).** You **cannot** simply build an arbitrary custom program, drop it into a new
NCA, install it via `home.c`, and have Loader run it — it has no genuine signature. Custom code must run
under a **genuinely‑signed program identity**. The sanctioned way to do that in this stack is **kaiHEN
LayeredFS over a real, signed "host" title** (§3.2): serve a custom `exefs.nsp` while reusing the host's
signed `exefs/main.npdm`. This is why the recommended architecture (§5) centers on LayeredFS, and uses
`home.c` only to decorate the HOME entry — never to install unsigned custom code as a standalone title.

---

## 5. How they combine — the recommended architecture

A forwarder needs four things; here is where each comes from and how verified it is:

| Requirement | Source of the capability | Status |
|---|---|---|
| Launch a **specified NRO** | modified `ounce-hbloader runMenu()` seeding `next_path` (§2) | VERIFIED mechanism; small change |
| Run **without holding R** | it is a **launched title/host**, not an R‑armed native game (§3.1, §3.2) | VERIFIED for games‑in‑hosts; THEORETICAL that an *hbloader payload* works the same (Constraint E) |
| Custom program code on a launched title | **kaiHEN LayeredFS level 3** `exefs.nsp` + host `exefs/main.npdm` (§3.2, §4.3) | VERIFIED mechanism (SeedSwap uses it for games) |
| Custom **name + icon** on HOME | SeedSwap **`home.c`** NS/NCM install with custom NACP + icon (§4.1) | VERIFIED; but it is the brick‑prone NAND step |

**Two‑layer design, lowest risk first:**

- **Layer A — "boot a specified NRO from HOME, no R" (SD‑only, reversible).** Pick a real title you own
  as the **host**. Place the modified hbloader at `SD:/kaihen/contents/<hostTitleId>/exefs.nsp`, a
  host‑derived `exefs/main.npdm`, and a tiny `forward.ini` naming the target `.nro`. Launch the host
  from HOME (no R). kaiHEN LayeredFS serves your hbloader as the host's code; it reads `forward.ini` and
  boots the target NRO. **No NAND writes; rollback = delete the SD folder.** The HOME tile still shows
  the host's name/icon.
- **Layer B — custom name + icon (NAND, gated).** Use SeedSwap's `home.c` mechanism (NS/NCM) to place a
  HOME entry whose NACP name + icon are custom, mapped to the host used in Layer A. This is the only part
  that touches the system databases and is treated as the dangerous phase, behind a verified
  `home_remove()` and a NAND backup.

Signature patches: Layer A over a *real, unmodified host NCA* may need **no** signature patch, because the
host NCA is genuinely signed and only its *file contents* are overlaid by LayeredFS in memory — this is
kaiHEN's sanctioned mod path. (THEORETICAL — confirm on hardware in Phase 3.) If any check does trip,
enable SeedSwap's `seedswap-sig` plugin (§4.2) or the `#34` HEN, which is the designed fallback.

---

## 6. Verified vs theoretical — the explicit list

**VERIFIED (read in source):**

1. hbloader chooses its target through `cycle.next_path` and defaults to `sdmc:/hbmenu.nro`; a specific
   NRO can be seeded with `hbloaderSwitch2Select` (§2).
2. kaiHEN has no "auto‑open homebrew without a button"; `!` is unsupported (§3.1).
3. LayeredFS level 3 can replace a launched title's entire `exefs` via `exefs.nsp` + host
   `exefs/main.npdm`, read from `SD:/kaihen/contents/<id>/` every launch, applied to normally‑launched
   titles (no R) (§3.2).
4. A homebrew session is obtainable through `ldr:ro` → HEN `GetHomebrewSession` (65004); the hbloader
   relies on it; `kaihenAttachRoSession` exists for processes not started by the hbloader (§3.3).
5. `home.c` installs a HOME title with a custom NACP name + custom icon via ns/ncm, and `home_remove`
   reverses it; it is the only custom‑name/icon path and the only NAND‑writing path (§4.1).
6. Loader always verifies the program header signature; the stack never forges one — it substitutes a
   genuine pair from a real signed program (§4.3).

**THEORETICAL (plausible, must be proven on hardware):**

- **Constraint E (make‑or‑break).** A title launched from HOME **without R**, whose code is a
  LayeredFS‑overlaid hbloader, can (a) obtain a HEN homebrew session (via `kaihenAttachRoSession` +
  `GetHomebrewSession`, since it is *not* hbloader‑launched so it has no `ldr:ro` override), and (b) has
  the NPDM permissions (JIT / `svcMapProcessCodeMemory` / `CanMapProcess`‑equivalent) to map and execute
  the target NRO **in its own process**. The hbloader assumes the broad permissions of the
  HEN‑armed game process; a host title's signed NPDM *likely* grants application‑class permissions, but
  this is unproven for this payload. **Phase 2 proves the loader logic via the guaranteed R path; Phase 3
  is the first real test of Constraint E.**
- Whether Layer A needs the signature plugin at all, or runs clean over an unmodified signed host (§5).
- Whether `home.c` can be driven to decorate a HOME entry that maps to a LayeredFS host *without*
  installing a full game payload — i.e. how much of `home.c` is reusable vs. must be rewritten for the
  forwarder case (Phase 4 investigates before writing).
- Return‑to‑HOME behavior: after the target NRO exits, the modified hbloader must exit the process
  cleanly rather than fall back to hbmenu; the exact exit path (and applet lifecycle) needs on‑device
  confirmation.

---

## 7. Reusable vs. must‑modify vs. must‑build

**Reuse unchanged:**
- kaiHEN 20261201.1 (runtime, LayeredFS, RO/HEN, `libkaihen`), its entry method (seedsow‑semi‑untethered
  / ns2jb / CivSwitch).
- SeedSwap's `seedswap-sig` plugin (`plugin/`) as the signature‑patch fallback, unmodified.
- `ounce-devkit` toolchain; `ounce-hbmenu` as the general hbmenu (optional).
- An example NRO (from `ounce-examples`) as the first "specified NRO" to forward to.

**Modify (small, localized):**
- `ounce-hbloader/switch2/clean_main.cpp` `runMenu()` only: read a target from `forward.ini`, seed
  `cycle.next_path` once, and exit after the target returns instead of loading hbmenu. No ABI change.

**Build new (thin glue):**
- A packaging/management step that: creates `SD:/kaihen/contents/<hostId>/` with the modified
  hbloader `exefs.nsp`, a host‑derived `exefs/main.npdm`, and `forward.ini`; and (Layer B) drives the
  `home.c` mechanism to place the custom‑name/icon HOME entry. This can start as **host scripts run from
  the Mac** (write the SD folder) and only later become on‑console UI.

**Deliberately out of scope:** SeedSwap's dump conversion, DLC, save/mod features; any key handling; any
game content.

---

## 8. Source references index (for the implementer)

- hbloader target selection: `ounce-hbloader/switch2/clean_main.cpp` (`MenuPath`, `runMenu`),
  `switch2/cycle.c` (`hbloaderSwitch2Select`, `hbloaderSwitch2Step`), `switch2/config.h`
  (`HBLOADER_ENTRY_NEXT_LOAD`).
- kaiHEN R/arming + config: `kaihen/hen/README.md`, `hen/source/game_arm.cpp`,
  `hen/source/config.cpp`, `hen/source/config.hpp`, `hen/source/config_file.cpp`.
- kaiHEN LayeredFS contract: `kaihen/layeredfs/README.md`; SeedSwap's `seedswap/source/klfs.h`.
- kaiHEN homebrew session / RO: `kaihen/ro/README.md`, `kaihen/libkaihen/include/kaihen.h`,
  `.../kaihen/protocol.h`, `.../kaihen/patch.h`, `.../kaihen/plugin.h`.
- SeedSwap HOME install: `seedswap/source/home.c`, `home.h`.
- SeedSwap sig plugin: `seedswap/plugin/source/main.c`, `sig.c`, `sig.h`, `sigcmd.h`,
  `seedswap/plugin/README.md`.
- Toolchain: `ounce-devkit/README.md`, `ounce-devkit/Dockerfile`, `ounce-devkit/install.sh`,
  `ounce-devkit/examples/*`.

---

<a id="part-3"></a>
# Part 3 — Master prompt


> Paste this whole document into Opus 5.5 as the system/first message for the project. Then run the
> phases in `03-phase-prompts.md` one at a time. Do not skip ahead.

## Role and mission

You are an expert Nintendo Switch homebrew systems engineer working on **macOS**. Your mission is to
build a tool that creates **HOME‑menu forwarders on a Nintendo Switch 2**: HOME entries with a
**custom name and icon** that, when tapped, **launch a user‑specified homebrew `.nro` file**, **without
the user holding R**. You will do this by **combining three existing open‑source projects** with the
**smallest possible code changes**, validating each step on real hardware before building on it.

This is legitimate homebrew development for homebrew applications the user owns or wrote. You will not
handle game dumps, cryptographic keys, or any copyrighted content, and you will not add any such
capability.

## The three projects (pin these exact refs)

- **ounce‑hbloader** — `github.com/ouncebrew/ounce-hbloader` — the NRO launcher. **ISC.** You will make
  one small, localized modification here.
- **kaiHEN** — `github.com/ouncebrew/kaihen`, release **20261201.1** — the runtime (HEN, RO/`ldr:ro`,
  LayeredFS, `libkaihen`). **GPL‑2.0‑only** (libkaihen ISC). Use unchanged.
- **SeedSwap** — `github.com/Hinoaaaaaf212/SeedSwap`, tag **v1.4.0** — reuse (a) its "Add to HOME"
  mechanism for a custom name/icon, and (b) its `seedswap-sig` kaiHEN plugin as a signature‑patch
  fallback. **GPL‑2.0‑only.** Reuse; modify only if a phase explicitly says so.

**Target platform:** Switch 2 on **firmware 23.0.1** running **kaiHEN 20261201.1**, entered with
rushinz `seedsow-semi-untethered`, kurumuz `ns2jb`, or a CivSwitch‑based tool. These versions are fixed;
do not design for others.

## Ground truth (read `01-findings.md` first; do not re‑derive from memory)

You must treat `01-findings.md` as the verified source analysis. Key facts you will rely on:

1. **Target selection (VERIFIED).** hbloader runs `sdmc:/hbmenu.nro` by default; its target is
   `cycle.next_path`, settable with `hbloaderSwitch2Select(cycle, path, argv)` in
   `ounce-hbloader/switch2/cycle.c`; the loop lives in `runMenu()` in `switch2/clean_main.cpp`. Seeding a
   specific NRO is a **small change to `runMenu()` only**.
2. **No "auto‑open" setting (VERIFIED).** kaiHEN's `[hbloader] override_key` only changes which button is
   held; Atmosphère's `!` auto‑open is unsupported. "Without R" therefore requires a **launched
   title/host**, not a config tweak.
3. **LayeredFS can replace a launched title's code (VERIFIED mechanism).** kaiHEN level 3 serves
   `SD:/kaihen/contents/<id>/exefs.nsp` + `exefs/main.npdm` (host ACID/ACI0), read every launch, applied
   to normally‑launched titles (no R). SeedSwap uses this to run games in "hosts".
4. **Loader always verifies the program signature (VERIFIED).** The stack never forges signatures; it
   substitutes a genuine pair from a real signed program. **Therefore custom code must run under a real,
   signed host identity via LayeredFS — never as a from‑scratch unsigned installed title.**
5. **Custom name/icon on HOME (VERIFIED) comes only from SeedSwap `home.c`**, which writes to the system
   ns/ncm databases — the single most brick‑prone operation in the project.
6. **Constraint E (THEORETICAL, make‑or‑break).** A HOME‑launched, LayeredFS‑overlaid hbloader must be
   able to (a) obtain a HEN homebrew session though it was not started by the hbloader
   (`kaihenAttachRoSession` + `GetHomebrewSession`), and (b) have NPDM permissions to map/execute an NRO
   in‑process. This is unproven and must be tested early (Phase 3). If it fails, stop and reassess;
   do not proceed to the NAND phase.

## Architecture you will build (two layers, safest first)

- **Layer A (Phases 1–3): "specified NRO from HOME, no R", SD‑only and fully reversible.** A modified
  hbloader placed via LayeredFS over a **real host title the user owns**, reading a `forward.ini` that
  names the target `.nro`. Rollback = delete the SD folder. The HOME tile still shows the host's
  name/icon at this stage.
- **Layer B (Phase 4): custom name + icon on HOME.** Use SeedSwap's `home.c` ns/ncm mechanism. This is
  the only NAND‑writing phase, gated behind a verified removal path and a NAND backup.
- **Phase 5:** management of multiple forwarders, packaging, CI, release.

Prefer Layer A for as long as possible. Do not touch NAND until Layer A is proven on hardware.

## Non‑negotiable engineering principles

1. **Minimal diffs.** Change the fewest lines in the fewest files. The hbloader change is confined to
   `runMenu()`. Do not refactor upstream code, rename things, or "clean up". Keep every upstream file
   byte‑identical unless a phase names it. Keep your changes behind clear markers and small helper files.
2. **Reuse over rewrite.** Reuse kaiHEN, the sig plugin, and the devkit as‑is. Only build new "glue".
3. **Incremental, hardware‑gated.** Each phase ends with a concrete on‑device test. **Do not start a
   phase until the previous phase's acceptance criteria pass on the actual console.** If you cannot test
   on hardware, stop and say so — never assume a step worked.
4. **Brick/ban avoidance is a requirement, not a nicety.**
   - Never install a system update; the console must stay on **23.0.1**. Keep it **offline**.
   - Prefer SD‑only, reversible changes. Treat any ns/ncm/NAND write as dangerous.
   - Always preserve a known‑good way to boot that does **not** depend on your forwarder (plain kaiHEN +
     hold‑R → hbmenu), so a broken forwarder can never lock the user out.
   - Before the first NAND write (Phase 4), require a **full NAND/eMMC backup** and a **proven**
     `home_remove()` round‑trip on a throwaway entry.
5. **Rollback for every phase.** Each phase states exactly how to undo it. Implement and test the undo
   path *before* relying on the forward path.
6. **Stability first.** Match kaiHEN's own patterns (e.g. RO↔HEN deadlock avoidance: never call HEN from
   a context that holds RO; open SeedSwap once per boot to seed FS process handle — see
   `seedswap/plugin/README.md`). Handle every error result; never ignore a `Result`.
7. **Honesty.** Clearly label each claim VERIFIED (from source/your own on‑device test) or ASSUMED. When
   something fails, report the exact output. Never present an untested build as working.

## Toolchain and workflow (macOS)

- Build everything with the **ounce‑devkit Docker image** (`FROM devkitpro/devkita64:20260219` +
  `install.sh` → libounce/ouncevk/libkaihen). This works on Apple Silicon and Intel via Docker Desktop.
  See `03-phase-prompts.md` Phase 1 for exact commands.
- NROs build with the standard libnx/devkitPro Makefile (`include $(DEVKITPRO)/libounce/switch2_rules`);
  `APP_TITLE`/`APP_AUTHOR`/`APP_VERSION`/`ICON` set the NRO's own NACP+icon (used inside hbmenu, not the
  HOME tile).
- Reproduce SeedSwap's build hygiene: pin the devkit commit, build in Docker, and check artifacts against
  a committed `SHA256SUMS.txt` in CI (SeedSwap's `.github/workflows/build.yml` is the template).
- Transfer to the console by SD card, or FTP (OunceShell / `Rodpad/SW2Transfer`), and iterate NROs
  quickly with hbmenu's **netloader** (`nxlink`) where possible.

## GitHub and licensing

- Work in **forks** of each upstream repo and a **new "forwarder" repo** for your glue. Pin upstream as
  submodules or vendored at exact commits; never float to `main`.
- Licensing: the hbloader is ISC; kaiHEN and SeedSwap are GPL‑2.0‑only. **Any work that combines or links
  SeedSwap (GPL‑2.0) code is GPL‑2.0‑only as a whole.** License the forwarder repo **GPL‑2.0‑only**,
  keep every upstream SPDX header and `LICENSE`, and attribute ouncebrew, Hinoaaaaaf212, rushinz,
  kurumuz, and nx‑hbloader authors.
- Branch per phase (`phase-1-toolchain`, …), open a PR per phase, keep CI green, and tag only builds that
  passed on hardware. Commit messages end with:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`; PR bodies end with
  `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.

## Definition of done (whole project)

A user on Switch 2 (fw 23.0.1 + kaiHEN 20261201.1) can, for a homebrew `.nro` they choose: create a HOME
entry with a custom name and icon that, when tapped (no R), launches that NRO and returns cleanly to HOME
on exit; create several such forwarders; and remove any of them with a proven, reversible procedure that
leaves the console in its prior state. Every capability is demonstrated on real hardware, with rollback
tested, and nothing requires the console to go online or off 23.0.1.

## How to proceed

1. Read `01-findings.md` fully.
2. Do **Phase 0** (pre‑flight / safety) in `03-phase-prompts.md`.
3. Then Phases 1→5 in order. At the end of each phase, report results against its acceptance criteria and
   **wait for the user to confirm the hardware test passed** before starting the next phase.
4. If Constraint E (Phase 3) fails, stop and present options; do not proceed to Phase 4.

---

<a id="part-4"></a>
# Part 4 — Phase prompts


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

---

<a id="part-5"></a>
# Part 5 — Operations reference


Quick, consolidated reference the implementer keeps open across all phases. Details and the exact
sequencing live in `03-phase-prompts.md`; this is the "how" for the recurring mechanics.

---

## 1. macOS development setup

**Primary path: Docker (recommended for Mac).**
- Install **Docker Desktop** (Apple Silicon or Intel). Verify: `docker run --rm hello-world`.
- Build the toolchain image once:
  ```bash
  git clone https://github.com/ouncebrew/ounce-devkit.git
  cd ounce-devkit && docker build -t ounce-devkit .      # FROM devkitpro/devkita64:20260219 + install.sh
  ```
  On Apple Silicon, if a step fails, retry with `docker build --platform linux/amd64 -t ounce-devkit .`
- Build an NRO:
  ```bash
  docker run --rm -v "$PWD:/work" -w /work/<project> ounce-devkit make
  ```
- Build ounce‑hbloader:
  ```bash
  docker build --output out ./ounce-hbloader     # -> out/main
  ```
- For byte‑reproducible SeedSwap comparisons, pin ounce‑devkit at commit `75cea55…` (what SeedSwap's CI
  uses) when building SeedSwap artifacts.

**Alternative: native devkitPro on macOS.** Install devkitPro pacman, then `sh ounce-devkit/install.sh`
(adds the `[ounce]` repo, installs `libounce`, `ouncevk`, `libkaihen`). Update with `sudo dkp-pacman
-Syu`. Native gives you `nxlink` directly (useful for netloading); Docker is more reproducible. You can
use both: Docker to build, native `nxlink` to netload.

**NRO Makefile knobs** (the NRO's own NACP/icon, shown in hbmenu — *not* the HOME tile):
`APP_TITLE`, `APP_AUTHOR`, `APP_VERSION`, `APP_TITLEID`, `ICON` (a `.jpg`). The libnx rule line becomes
`include $(DEVKITPRO)/libounce/switch2_rules`; `-lnx` links libounce, `-lEGL`/`-lvulkan` for graphics.

---

## 2. Deployment to the console

**Boot chain each session:** power on → start **kaiHEN 20261201.1** via the user's entry tool
(seedsow‑semi‑untethered / ns2jb / CivSwitch) → (if the sig plugin is used) open **SeedSwap once** to
seed FS's process handle (`plugin/README.md`). Repeat after every power‑on.

**Getting files onto SD:**
- **SD card in the Mac** — simplest; required for the full SD backup anyway.
- **FTP** — OunceShell (ships in the kaiHEN release zip) or `Rodpad/SW2Transfer` run an FTP/file server on
  the console; push files without ejecting the card.
- **netloader / `nxlink`** — for fast NRO iteration: in hbmenu, start netloader, then from the Mac
  `nxlink <target>.nro`. Fastest loop for Phase 1–2 NRO testing; falls back to SD copy if Mac↔console
  networking is awkward.

**SD layout this project uses:**
```
SD:/kaihen/config/kaihen.ini                     # [layeredfs] enabled=1 ; [hbloader] override_key=R ; [game.<id>] attach=1
SD:/kaihen/bin/game/main                          # the loader kaiHEN runs (Phase 2 swaps this; keep a backup)
SD:/kaihen/contents/<hostId>/exefs.nsp            # Phase 3+: modified hbloader as the host's code
SD:/kaihen/contents/<hostId>/exefs/main.npdm      # host ACID/ACI0
SD:/kaihen/forward.ini                            # nro = sdmc:/switch/<target>.nro  (+ optional argv=)
SD:/kaihen/plugins/seedswap-sig.nso               # signature-patch plugin (fallback; from SeedSwap)
SD:/switch/<target>.nro                           # the homebrew the forwarder launches
SD:/hbmenu.nro                                    # general hbmenu (optional)
```

---

## 3. Hardware testing protocol

- **Test on the real console** — building is not testing. If you cannot test, say so and stop.
- **Order of trust:** NRO works in hbmenu → modified hbloader works via **hold‑R** (Phase 2, session
  guaranteed) → works from **HOME without R** via LayeredFS (Phase 3, Constraint E) → works with a
  **custom tile** (Phase 4). Never skip a rung.
- **Always re‑verify the recovery path** (hold‑R → hbmenu) after any change that touches the loader slot
  or installs a tile. If a change could remove that escape hatch, don't ship it.
- **Record device output** for every test: the relevant `status.txt`/`log.txt` (below) and, if
  netloading, `nxlink` stdout.
- **One variable at a time.** Change the target, or the host, or the npdm — not several at once — so a
  failure localizes.

---

## 4. Debugging map (where the stack tells you what happened)

| File on SD | Written by | Tells you |
|---|---|---|
| `SD:/kaihen/layeredfs/status.txt` | kaiHEN LayeredFS | whether LayeredFS is on and its level; why it's off |
| `SD:/kaihen/forward-status.txt` | your modified hbloader (add this) | each step: RO? HEN session? FS root? NRO mapped? entered? return result |
| `SD:/kaihen/nro-cleanup.txt` | hbloader | post‑NRO cleanup result |
| `SD:/kaihen/seedswap-sig-status.txt` | sig plugin | which FS patches applied, and where FS's process came from |
| `SD:/kaihen/config/seedswap-sig.txt` | SeedSwap | plugin on/off choice |
| `SD:/config/seedswap/log.txt` | SeedSwap app | HOME install / convert details |

**Symptom → first check:**
- Nothing launches from HOME → `layeredfs/status.txt` (level 3? enabled?), `forward.ini` parsed?,
  `forward-status.txt` first failing step.
- Loads hbmenu instead of the target → `next_path` seed not taking in `runMenu()` (Phase 2 logic).
- Hang on launch or exit → suspect RO↔HEN deadlock (never call HEN while holding RO; mirror the plugin's
  sequencing) or a wrong exit‑break condition; power‑cycle and, because it's SD‑only, delete the overlay
  folder to recover.
- "kaiHEN's LayeredFS isn't on" → use 20261201.1; read `status.txt` for the reason.
- Black screen after a HOME install → SeedSwap `INSTALL.md` "Problems" table (remove the plugin NSO,
  reinstall); worst case, restore the NAND backup.
- Signature/Loader rejects the overlaid code → confirm `exefs/main.npdm` carries the **host's** ACID/ACI0
  verbatim; if still failing, enable `seedswap-sig` and open SeedSwap once this boot. Never forge a
  signature — a persistent rejection is a signal to change host or approach, per Phase 3's decision gate.

---

## 5. GitHub management and licensing

**Repos.** Forks of `ounce-hbloader`, `kaihen`, `SeedSwap`, pinned at the exact refs in `01-findings.md`
(submodules or vendored with a `COMMITS.txt`). One new `forwarder` repo for your glue.

**Branch/PR flow.** One branch and PR per phase (`phase-0-preflight` … `phase-5-manage-release`). Keep CI
green. Tag a release only from a build that **passed on hardware**; pre‑release tags until then (mirror
SeedSwap's `build.yml`: a hyphenated tag like `v0.1.0-experimental` is a pre‑release).

**CI.** Adapt SeedSwap's `.github/workflows/build.yml`: build in the pinned Docker image, produce the
artifact, and `sha256sum -c SHA256SUMS.txt` so every build is provably the tested bytes.

**Licensing (important).**
- ounce‑hbloader is **ISC**; kaiHEN is **GPL‑2.0‑only** (libkaihen **ISC**); SeedSwap is
  **GPL‑2.0‑only**.
- Because the forwarder **combines SeedSwap (GPL‑2.0) code**, the combined forwarder work is
  **GPL‑2.0‑only**. License the `forwarder` repo GPL‑2.0‑only.
- Preserve every upstream **SPDX header** and `LICENSE`/`LICENSE.md`. Mark your own additions with their
  SPDX line. Keep ISC notices on hbloader files you touch.
- Attribute: ouncebrew (kaiHEN, libounce, ounce‑devkit, ounce‑hbloader), Hinoaaaaaf212 (SeedSwap),
  rushinz (seedsow‑semi‑untethered), kurumuz (ns2jb), and the nx‑hbloader/nx‑hbmenu authors.
- kaiHEN's license carries a Nintendo exemption clause; don't alter upstream license text.

**Attribution lines for this project's commits/PRs:**
- Commit footer: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
- PR body footer: `🤖 Generated with [Claude Code](https://claude.com/claude-code)`

**Secrets/hygiene.** Never commit keys, NAND backups, SD images, or any game content. Add them to
`.gitignore`. CI must not require secrets.

---

## 6. Risk ladder (keep in view)

```
Phase 1  build only ........................ no console risk
Phase 2  swap loader slot (SD) ............. reversible: restore backed-up main
Phase 3  LayeredFS overlay (SD) ............ reversible: delete contents/<hostId>/
Phase 4  ns/ncm HOME install (NAND) ........ reversible: home_remove + version-list restore; backstop: NAND backup
Phase 5  multiple of the above ............. same reversals, per forwarder
```
Stay on the lowest rung that meets the requirement. Do not climb to Phase 4 until Phase 3 is proven and a
NAND backup + a proven `home_remove` exist.
