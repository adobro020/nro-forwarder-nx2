# Switch 2 HOME‑menu NRO forwarders — research + prompt pack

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
