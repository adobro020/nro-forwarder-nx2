# Operations reference — Mac setup · testing · deployment · debugging · GitHub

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
