# CLAUDE.md — NRO-Forwarder-NX2

Guidance for Claude (and any AI agent) working in this repository. Read this fully before acting, and
read `ARCHITECTURE.md` before touching any component. These instructions override default habits.

## What this project is

**NRO-Forwarder-NX2** builds a tool that creates **HOME‑menu forwarders on a Nintendo Switch 2**: HOME tiles
with a **custom name and icon** that launch a user‑chosen homebrew **`.nro`** file **without holding R**.
It does this by **combining three existing open‑source projects with the smallest possible code
changes** and validating every step on real hardware before building further.

This is legitimate homebrew tooling for homebrew the user owns or wrote. **Out of scope and never to be
added:** game‑dump conversion, cryptographic keys, signature forgery, or any copyrighted content.

## ⚠️ Hard safety rules (never violate — brick/ban avoidance is a requirement)

1. **Firmware is pinned to 23.0.1 and the console stays OFFLINE.** Never suggest a system update. Never
   add anything that needs the console online.
2. **Always preserve the recovery path.** Plain kaiHEN + **hold‑R → hbmenu** must keep working no matter
   what a forwarder does. If a change could remove that escape hatch, do not ship it.
3. **Prefer SD‑only, reversible changes.** Anything that writes to the system NAND (ns/ncm databases) is
   dangerous and is confined to one gated phase (see `ARCHITECTURE.md` → Layer B / Phase 4).
4. **No NAND write without a backstop.** Before the first ns/ncm write: a full NAND/eMMC backup must
   exist off‑console, and a `home_remove()` round‑trip must be proven on a disposable test entry.
5. **Never forge a signature.** Loader always verifies program signatures; this stack only ever
   *substitutes a genuine* signature from a real signed program. Custom code runs only under a
   genuinely‑signed host identity via kaiHEN LayeredFS. A persistent signature rejection means change the
   approach, not fake a signature.
6. **Every change has a tested rollback.** Implement and verify the undo path before relying on the
   forward path.

## Pinned upstream (do not float to `main`)

| Project | Repo | Ref | License | Use |
|---|---|---|---|---|
| ounce‑hbloader | `ouncebrew/ounce-hbloader` | `36b31e8` | ISC | **modify** (one localized change) |
| kaiHEN | `ouncebrew/kaihen` | release `20261201.1` (`605b6ba`) | GPL‑2.0‑only (libkaihen ISC) | use unchanged |
| SeedSwap | `Hinoaaaaaf212/SeedSwap` | tag `v1.4.0` (`b80fd1d`) | GPL‑2.0‑only | reuse HOME install + sig plugin |

Vendor these at the exact refs (submodule or vendored with a `COMMITS.txt`). Toolchain: ounce‑devkit
Docker image (`FROM devkitpro/devkita64:20260219`); SeedSwap pins ounce‑devkit at `75cea55`.

## The one allowed code change

Confine edits to **`ounce-hbloader/switch2/clean_main.cpp` `runMenu()`** plus one small helper file: read
a target NRO from `SD:/kaihen/forward.ini`, seed `cycle.next_path` once via `hbloaderSwitch2Select`, and
exit after that NRO returns instead of falling back to hbmenu. **Do not** touch `cycle.c`, `config.c/.h`,
or `entry.*` (no ABI change). Do not modify kaiHEN. Modify SeedSwap only if a phase explicitly says so.
Keep every upstream file byte‑identical unless the active task names it. Mark all additions with
`// NRO-FORWARDER:` comments. Produce the `git diff` for every change and keep it minimal.

## Build (macOS, Docker‑first)

```bash
# one-time: build the toolchain image (Apple Silicon: add --platform linux/amd64 if a step fails)
git clone https://github.com/ouncebrew/ounce-devkit.git && docker build -t ounce-devkit ./ounce-devkit

# build an NRO
docker run --rm -v "$PWD:/work" -w /work/<project> ounce-devkit make

# build the (modified) hbloader
docker build --output out ./ounce-hbloader      # -> out/main
```

Reproduce SeedSwap's hygiene: build in the pinned image and verify artifacts against a committed
`SHA256SUMS.txt` in CI (template: SeedSwap `.github/workflows/build.yml`). Fast NRO iteration: hbmenu
netloader + `nxlink` (install devkitPro `switch-tools` natively for `nxlink`), else copy to SD.

## Testing protocol (hardware‑gated — building is not testing)

- Test on the **real console**. If you cannot, say so and stop; never claim an untested build works.
- Trust ladder, never skip a rung: NRO runs in hbmenu → modified hbloader works via **hold‑R** (session
  guaranteed) → works from **HOME without R** via LayeredFS (this is **Constraint E**, the make‑or‑break
  test) → works with a **custom tile**.
- After any loader‑slot or tile change, re‑verify hold‑R → hbmenu still works.
- Record device output every time: `SD:/kaihen/layeredfs/status.txt`,
  `SD:/kaihen/forward-status.txt` (add this to the hbloader), `SD:/kaihen/seedswap-sig-status.txt`,
  `SD:/config/seedswap/log.txt`, and `nxlink` stdout.
- Change one variable at a time (target, or host, or npdm).
- **If Constraint E fails, STOP** and present options; do not proceed to any NAND phase.

## Stability patterns (match the stack)

- Never call HEN from a context that holds an RO session (RO↔HEN deadlock → hang). Mirror the sig
  plugin's sequencing; "open SeedSwap once per boot" seeds FS's process handle (`plugin/README.md`).
- Handle every `Result`. Never ignore an error. A hang is almost always a deadlock or a bad exit‑break.

## Rollback quick map

```
build only ............ host-side; no console risk
loader-slot swap (SD) . restore the backed-up SD:/kaihen/bin/game/main
LayeredFS overlay (SD) . delete SD:/kaihen/contents/<hostId>/ and SD:/kaihen/forward.ini
ns/ncm HOME install .... home_remove() + home_show_updates(); backstop: restore NAND backup
```

## Repo conventions & licensing

- Branch + PR per phase (`phase-0-preflight` … `phase-5-manage-release`); keep CI green; tag a release
  only from a build that **passed on hardware** (pre‑release tags until then).
- Because this project combines **SeedSwap (GPL‑2.0)** code, the whole is **GPL‑2.0‑only**. License this
  repo GPL‑2.0‑only, preserve every upstream SPDX header and `LICENSE`, and attribute ouncebrew,
  Hinoaaaaaf212, rushinz, kurumuz, and the nx‑hbloader/nx‑hbmenu authors. Do not alter kaiHEN's license
  text (it carries a Nintendo exemption clause).
- Never commit keys, NAND backups, SD images, or any game content. Keep them in `.gitignore`.
- Git attribution for commits/PRs you create:
  - Commit footer: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
  - PR body footer: `🤖 Generated with [Claude Code](https://claude.com/claude-code)`

## Where things are

- `ARCHITECTURE.md` — the verified technical model, the two‑layer design, Constraint E, SD layout, and
  verified‑vs‑theoretical. **Read before coding.**
- `docs/opus-prompts/` — the phase‑by‑phase build plan (master prompt + Phases 0–5 with acceptance
  criteria and rollback) and the source findings. Follow the phases in order.

## Definition of done

A user on Switch 2 (fw 23.0.1 + kaiHEN 20261201.1, offline) can, for a homebrew `.nro` of their choice:
make a HOME tile with a custom name + icon that launches it when tapped (no R) and returns cleanly to
HOME; make several; and remove any with a proven, reversible procedure that leaves the console in its
prior state — all demonstrated on real hardware with rollback tested.
