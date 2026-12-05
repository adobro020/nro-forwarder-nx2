# ARCHITECTURE.md — NRO-Forwarder-NX2

The technical model for NRO-Forwarder-NX2, derived from a direct reading of the three projects' source. Claims
are tagged **VERIFIED** (read in source or proven on device) or **THEORETICAL** (plausible from source but
not yet proven for this use case; must be validated on hardware). Read `CLAUDE.md` for the operating
rules; this document is the "why and how".

---

## 1. Goal and the two constraints that shape everything

**Goal.** A HOME‑menu tile on Switch 2 with a **custom name + icon** that launches a chosen homebrew
**`.nro` without holding R**, and returns cleanly to HOME on exit.

Two VERIFIED facts dictate the whole design:

- **C1 — There is no "auto‑open homebrew" setting.** kaiHEN's `[hbloader] override_key`
  (`hen/source/config.cpp`, `config_file.cpp`, `hen/README.md`) only changes *which button is held* to
  take over a natively‑launched game; Atmosphère's `!` (open unless held) is explicitly unsupported.
  ⇒ "Without R" cannot come from configuration. The thing tapped on HOME must be **a launched title whose
  code path we control**.
- **C2 — Loader always verifies the program signature.** `sig.h` (`SIG_CODEINFO`) and `home.h` state the
  stack never forges a signature; FS hands Loader a **genuine (signature, header‑hash) pair taken from a
  real signed program**. ⇒ Custom forwarder code must run under a **genuinely‑signed host identity**,
  never as a from‑scratch unsigned installed title.

Together, C1 + C2 ⇒ **run a modified homebrew loader as the code of a real, signed "host" title, served
by kaiHEN LayeredFS, launched from HOME.**

---

## 2. The three projects and their roles

| Project | Ref | Role here | Change |
|---|---|---|---|
| **ounce‑hbloader** (`ouncebrew/ounce-hbloader`, `36b31e8`, ISC) | the NRO launcher | boots the *specified* NRO | **small, localized modification** |
| **kaiHEN** (`ouncebrew/kaihen`, `20261201.1`, GPL‑2.0 / libkaihen ISC) | runtime: HEN, RO/`ldr:ro`, **LayeredFS**, `libkaihen` | runs everything; LayeredFS serves custom code; RO/HEN give the homebrew session | none |
| **SeedSwap** (`Hinoaaaaaf212/SeedSwap`, `v1.4.0`, GPL‑2.0) | HOME install + `seedswap-sig` plugin | custom name/icon on HOME; signature‑patch fallback | reuse (modify only if a phase says so) |

Supporting: `ounce-hbmenu` (nx‑hbmenu port), `libounce` (libnx‑compatible lib), `ounce-devkit`
(toolchain). Entry to kaiHEN is via rushinz `seedsow-semi-untethered`, kurumuz `ns2jb`, or a
CivSwitch‑based tool (user's choice).

---

## 3. Component mechanisms (VERIFIED, with source references)

### 3.1 ounce‑hbloader — target selection
- `switch2/clean_main.cpp:20` → `MenuPath = "sdmc:/hbmenu.nro"`.
- `runMenu()` builds `HbloaderCycle cycle = {}` (empty `next_path`) and loops
  `hbloaderSwitch2Step(&cycle, &platform, MenuPath)`. `cycle.c:55`: when `next_path` is empty it loads
  the menu.
- `switch2/cycle.c:24` → `hbloaderSwitch2Select(cycle, path, argv)` seeds `cycle.next_path`/`next_argv`.
- Exit rule at `clean_main.cpp:1024/1030`: the loop breaks (process exits → return to system/HOME) only
  when the **menu** ran and nothing queued a next load. A launched NRO can queue the next target via the
  libnx ABI entry `HBLOADER_ENTRY_NEXT_LOAD` (`config.h`/`config.c:33`).
- The loader gets SD / FS root / process handle from the **kaiHEN homebrew session** it holds
  (`getHomebrewSession`, `henGetFilesystemRoot`, `henGetProcessHandle`).

**NRO-Forwarder-NX2 change:** in `runMenu()` only — read `forward.ini`, call `hbloaderSwitch2Select` once with the
target, set `forwarding=true`, and break after the target returns with no queued next load (instead of
loading hbmenu). No ABI/`cycle.c` change.

### 3.2 kaiHEN LayeredFS — serving custom code to a launched title (the key enabler)
From SeedSwap's `seedswap/source/klfs.h` (its notes on kaiHEN's LayeredFS) and `kaihen/layeredfs/README.md`:
- Files come from `SD:/kaihen/contents/<folder>/` (`exefs.nsp`, `exefs/main.npdm`, `romfs.bin`, `romfs/`,
  `exefs/`), **read at every launch**, applied to **normally‑launched** titles (no R).
- 20261128 serves `04…` IDs (Switch 2 games/Editions); 20261128.1 adds `01…` IDs; **level 3**
  (20261201+) adds split `romfs.bin` parts, `romfs.replace`, and **`exefs/main.npdm` used when it carries
  the host's ACID/ACI0** (so the title keeps its own stack size / address space).
- **"With `exefs.nsp` present, none of the host's own code files is served."**

⇒ LayeredFS can **wholly replace a launched title's executable** with a custom `exefs.nsp` while borrowing
the host's signed `main.npdm`. SeedSwap uses this to run *games* in "hosts"; NRO-Forwarder-NX2 runs a *modified
hbloader* the same way. (The mechanism is VERIFIED; the *hbloader payload* is the THEORETICAL part — §5.)

### 3.3 kaiHEN RO / HEN — the homebrew session
From `kaihen/ro/README.md` and `libkaihen/include/kaihen.h`, `.../protocol.h` (v14):
- RO serves `ldr:ro` globally. Command **65004 `GetHomebrewSession`** returns a HEN session; HEN commands
  include 16 `GetFilesystemRoot`, 18 `GetProcessHandle`, 26 `GetCurrentGameProcessHandle`,
  27 `GetFilesystemProcess`.
- An NRO started by the hbloader receives `ldr:ro` as a **service override**
  (`kaihenGetRoSession = smGetServiceOverride("ldr:ro")`). A process **not** started by the hbloader must
  bind its own session with `kaihenAttachRoSession()` first, then `kaihenOpenHomebrewSession()`.

### 3.4 SeedSwap — custom name/icon on HOME, and the sig plugin
- `seedswap/source/home.c` + `home.h`: `home_install()` installs a title "as a real console title, with
  its own HOME menu icon" via **ns/ncm**; the custom `icon` replaces every control‑data icon; the NACP
  name is rewritten (`nacp_what`/`nacp_apply`, offsets `home.c:585‑592`). Installs are recorded in
  `SD:/switch/seedswap/home/<app>.ini`; `home_remove()` reverses exactly those;
  `home_hide_update()`/`home_show_updates()` manage the system version list with a backup.
  **This is the only custom‑name/icon path and the only NAND‑writing path.**
- `seedswap/plugin/` (`seedswap-sig.nso`): patches FS by byte pattern through RO `ro:dmnt`
  (`libkaihen/kaihen/patch.h`) to accept unsigned/modified content, needing FS's process handle from HEN
  cmd 27. Reused unmodified as the signature‑patch fallback when a check trips.

---

## 4. The combined architecture — two layers, safest first

### Layer A — "specified NRO from HOME, no R" (SD‑only, fully reversible)
A **real host title the user owns** is overlaid in memory by LayeredFS with the modified hbloader:

```
SD:/kaihen/contents/<hostId>/exefs.nsp          # modified hbloader (the title's code)
SD:/kaihen/contents/<hostId>/exefs/main.npdm    # host ACID/ACI0 (host identity → satisfies C2)
SD:/kaihen/forward.ini                          # nro = sdmc:/switch/<target>.nro  [+ argv=]
```
Tap the host on HOME (no R) → LayeredFS serves the modified hbloader → it reads `forward.ini`, opens a
homebrew session, maps and runs `<target>.nro`, returns to HOME on exit. **The host's on‑card files are
never modified.** Rollback = delete the folder. The HOME tile still shows the host's name/icon here.

### Layer B — custom name + icon (NAND, gated)
Use SeedSwap's `home.c` ns/ncm mechanism to give the HOME tile a **custom NACP name + icon**, mapped to
the Layer‑A host. This is the only NAND write; it is gated behind a full NAND backup and a proven
`home_remove()` (see `docs/opus-prompts/` Phase 4). Prefer decorating the existing signed host identity
over installing any new program content (never unsigned custom code as a standalone title — C2).

Signature patches: a pure Layer‑A overlay over an **unmodified, genuinely‑signed host** may need **no**
patch (only file contents are overlaid in memory — kaiHEN's sanctioned mod path). If a check trips,
enable the unmodified `seedswap-sig` plugin. (THEORETICAL — confirm on device.)

---

## 5. Control / data flow of a forwarder launch (Layer A, no R)

```
user taps host tile on HOME (no R)
  → HOS Loader opens the host title's code
  → kaiHEN LayeredFS substitutes exefs.nsp (modified hbloader) + exefs/main.npdm (host ACID/ACI0)
  → modified hbloader starts in the host's process:
        kaihenAttachRoSession()  →  kaihenOpenHomebrewSession()      [Constraint E, step a]
        henGetFilesystemRoot / henGetProcessHandle
        read SD:/kaihen/forward.ini  →  target = sdmc:/switch/<target>.nro
        hbloaderSwitch2Select(cycle, target, argv)                    [NRO-Forwarder-NX2 change]
        map + enter <target>.nro in-process                           [Constraint E, step b]
  → target NRO runs
  → on exit: next_path empty & forwarding ⇒ process exits → return to HOME   [NRO-Forwarder-NX2 exit rule]
```

**Constraint E (THEORETICAL — make‑or‑break).** The two bracketed steps are unproven for a HOME‑launched,
LayeredFS‑overlaid, non‑hbloader‑armed program: (a) that it may obtain a HEN homebrew session via
`kaihenAttachRoSession`, and (b) that the host's signed NPDM grants the permissions (JIT /
map‑process‑code‑memory) to map and execute an NRO in its own process. The hbloader normally assumes the
broad permissions of the HEN‑armed game process. **Validation plan:** prove the launcher logic first via
the guaranteed hold‑R path (session guaranteed), *then* test Layer A from HOME. If E fails, stop before
any NAND work and reassess host/approach (e.g. a host whose npdm grants broader application permissions,
or enabling `[modules] attach` for `<hostId>` in `kaihen.ini`).

---

## 6. Verified vs theoretical (summary)

**VERIFIED (source):**
1. hbloader target = `cycle.next_path`, default `sdmc:/hbmenu.nro`, seedable via `hbloaderSwitch2Select`.
2. No kaiHEN auto‑open; `!` unsupported ⇒ "no R" needs a launched title (C1).
3. LayeredFS level 3 replaces a launched title's `exefs` via `exefs.nsp` + host `exefs/main.npdm`, read
   every launch, applied without R.
4. Homebrew session via `ldr:ro` → HEN `GetHomebrewSession` (65004); `kaihenAttachRoSession` exists for
   non‑hbloader‑started processes.
5. `home.c` gives a custom NACP name + icon via ns/ncm; `home_remove` reverses it; it is the only
   NAND‑writing, custom‑tile path.
6. Loader always verifies the program signature; the stack substitutes a genuine pair, never forges (C2).

**THEORETICAL (prove on hardware):**
- Constraint E (above) — the central unknown.
- Whether Layer A needs the sig plugin at all over an unmodified signed host.
- How much of `home.c` is reusable to merely *decorate* a HOME tile (Layer B) vs. must be rewritten.
- Clean return‑to‑HOME / applet lifecycle after the target NRO exits.

---

## 7. Component responsibilities & scope

**Reuse unchanged:** kaiHEN 20261201.1 (runtime, LayeredFS, RO/HEN, libkaihen), the `seedswap-sig` plugin,
`ounce-devkit`, `ounce-hbmenu` (optional), an example NRO as the first target.

**Modify (minimal):** `ounce-hbloader/switch2/clean_main.cpp` `runMenu()` + one helper.

**Build new (thin glue):** packaging that writes `SD:/kaihen/contents/<hostId>/` (hbloader `exefs.nsp` +
host `exefs/main.npdm` + `forward.ini`) and, in Layer B, drives `home.c` for the custom tile; plus
create/list/remove management. Start as Mac‑side scripts; optionally a console UI later.

**Out of scope (never add):** SeedSwap's dump conversion, DLC, saves, mods; key handling; game content.

---

## 8. SD card layout (reference)

```
SD:/kaihen/config/kaihen.ini                  # [layeredfs] enabled=1 ; [hbloader] override_key=R ; [game.<id>] attach=1
SD:/kaihen/bin/game/main                       # the loader kaiHEN runs (loader-slot; keep a backup when swapping)
SD:/kaihen/contents/<hostId>/exefs.nsp         # modified hbloader as the host's code (Layer A)
SD:/kaihen/contents/<hostId>/exefs/main.npdm   # host ACID/ACI0
SD:/kaihen/forward.ini                         # nro = sdmc:/switch/<target>.nro
SD:/kaihen/plugins/seedswap-sig.nso            # signature-patch fallback (unmodified, from SeedSwap)
SD:/kaihen/forward-status.txt                  # (add to hbloader) step-by-step launch diagnostics
SD:/kaihen/layeredfs/status.txt                # kaiHEN: LayeredFS level / why off
SD:/switch/<target>.nro                        # the homebrew the forwarder launches
SD:/hbmenu.nro                                  # general hbmenu (optional)
```

See `docs/opus-prompts/` for the phased build plan with per‑phase acceptance criteria and rollback.
