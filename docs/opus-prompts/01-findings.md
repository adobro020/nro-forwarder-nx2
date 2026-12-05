# Findings: SeedSwap v1.4.0 + kaiHEN + ounce‑hbloader → HOME‑menu NRO forwarders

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
