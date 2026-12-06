# NRO Forwarder NX2

HOME-menu icons ("forwarders") for Nintendo Switch 2 that start a chosen homebrew `.nro` directly,
with a custom name and icon and without holding R, on a console running kaiHEN.

This file is the standing brief for every session in this folder. The design and the reasons
behind it are in [ARCHITECTURE.md](ARCHITECTURE.md); read it before changing code. The source
research is in `nro-forwarder-research.md` and the phase-by-phase work plan is in
`nro-forwarder-prompts.md`.

## Roles

- The owner is the only tester and runs every on-console step by hand, then reports back.
- Claude works on the Mac in this folder and never touches the console directly.

## Codebases and pins

Do not move a pin without asking.

| Folder | Upstream | Pin | Status |
|---|---|---|---|
| `kaihen/` | ouncebrew/kaihen | tag `20261201.1` (`605b6ba`) | Reference only. Never modified. Tree is read-only. |
| `ounce-hbloader/` | ouncebrew/ounce-hbloader | `36b31e8` | Fork, branch `forwarder`. Small change. |
| `SeedSwap/` | Hinoaaaaaf212/SeedSwap | `58e9472` (v1.6.1) | Fork, branch `forwarder`. Additive change. |
| `ounce-devkit/` | ouncebrew/ounce-devkit | `75cea55` for SeedSwap | Toolchain image source. |

Console requirements: firmware 23.0.1, kaiHEN 20261201.1, SeedSwap 1.6.1 base.

## Folder layout

```
CLAUDE.md  ARCHITECTURE.md  STATUS.md
nro-forwarder-research.md  nro-forwarder-prompts.md
kaihen/  ounce-hbloader/  SeedSwap/  ounce-devkit/     separate clones, git-ignored by the root repo
docs/        test-phase-N.md, RECOVERY.md, DESIGN-forwarders.md, upstream/
tools/       make_exefs_nsp.py, inspect_nsp.py (Python 3, standard library only)
out/         build outputs, git-ignored
```

The folders other than the four Markdown files at the top are created in Phase 0. If they do not
exist yet, Phase 0 has not been run.

## Build commands

Run from this folder. The base image `devkitpro/devkita64:20260219` has an arm64 manifest, so
Apple silicon builds natively. Two toolchain images are needed (Phase 0, STATUS.md):
`ounce-devkit:seedswap` from `75cea55` (SeedSwap's CI pin) and `ounce-devkit:kaihen` from
`707bcc9` (devkit HEAD when kaiHEN 20261201.1 was released; hbloader `36b31e8` does not compile
with the older one).

On this Mac, Colima cannot see `~/Downloads`, so a `-v` bind mount comes up empty. SeedSwap's
source is streamed into the container with tar instead, at the same `/work` path its CI uses.

```sh
# toolchain images
for c in seedswap:75cea55 kaihen:707bcc9; do
  t=${c%%:*}; mkdir -p out/devkit-src/$t
  git -C ounce-devkit archive ${c#*:} | tar -x -C out/devkit-src/$t
  docker build -t ounce-devkit:$t out/devkit-src/$t
done

# SeedSwap -> SeedSwap/seedswap/seedswap.nro
COPYFILE_DISABLE=1 tar -C SeedSwap/seedswap -cf - . |
  docker run --rm -i ounce-devkit:seedswap sh -c \
    'mkdir -p /work && cd /work && tar -xf - && make >&2 && tar -cf - seedswap.nro' |
  tar -xf - -C SeedSwap/seedswap
(cd SeedSwap && shasum -a 256 -c SHA256SUMS.txt)

# ounce-hbloader -> out/hbloader/main
(cd ounce-hbloader && docker build --build-arg DEVKIT_IMAGE=ounce-devkit:kaihen --output ../out/hbloader .)

# hbloader forwarder parser, host tests (from Phase 2 on)
(cd ounce-hbloader && sh tests/run.sh)
```

Never rebuild `SeedSwap/seedswap/plugin/`; the committed `seedswap-sig.nso` is used as is.

## Working rules

- **Source is the authority.** Before relying on a function, struct offset, path or behaviour,
  open the file at the pinned commit and quote the lines. If source contradicts
  `ARCHITECTURE.md`, the research file or a phase prompt, stop and say so.
- **Label every claim** as `VERIFIED-SOURCE` (read in source), `VERIFIED-HARDWARE` (the owner
  reported it from the console) or `UNVERIFIED`. Never present `UNVERIFIED` as fact.
- **Smallest possible diff.** No refactors, renames, reformatting or drive-by fixes in upstream
  files. New behaviour goes in new functions and new files. With the forwarder feature unused,
  existing code paths behave exactly as upstream.
- **One logical change per commit**, and every commit builds. Match each repo's existing style.
- **Diagnose from logs before retrying on hardware.** One reasoned variation per attempt.
- **Phases are gated.** Do not start a phase until the previous phase's acceptance criteria are
  all recorded as PASS in `STATUS.md`.

### Change surface

| Repo | May change | Must not change |
|---|---|---|
| kaiHEN | Nothing | Everything |
| ounce-hbloader | `switch2/clean_main.cpp` (about 40 lines of glue), `switch2/Makefile.clean`, new `switch2/forwarder.c/.h`, new `tests/` | `cycle.c`, `config.c`, `entry.S`, `leak_check.c` |
| SeedSwap | `source/nupkg.c/.h` (new builder), `source/ui.c` (menu entry), build glue for the embedded loader, new files, docs | `home_install()`, `find_donor()`, `donor_npdm()`, `header_finish()`, `mark_header()`, `check_free()` in `source/home.c`; `source/plat_switch.c`; `plugin/` |

If a change outside the "may change" column seems necessary, stop and explain why first.

## Safety rules

These override convenience.

- The console stays on firmware 23.0.1 and offline for the whole project. Say so at the start of
  every hardware session.
- The console is written to only through code paths SeedSwap already uses for Add to HOME (the
  `home_*` functions in `SeedSwap/seedswap/source/platform.h`). No new ncm, ns or fs calls, no raw
  NAND or system-save access, no new FS or Loader patches.
- Never install over, modify or remove a title SeedSwap did not install.
- Forwarder title IDs come only from the reserved range chosen in Phase 3 after reading the donor
  host's real ACID range. Never reuse a real game's ID.
- `SD:/kaihen/bin/game/main` stays the stock kaiHEN release build. The modified loader ships only
  inside forwarder titles.
- Install to the SD card first. System memory needs the owner's explicit approval for that test.
- Every hardware step handed to the owner states what it writes and where, what success and
  failure look like, and the exact rollback. No rollback means the step is not ready.
- Before Phase 4 and Phase 5 the owner makes a full copy of the SD card. Confirm it exists.

### Recovery ladder

Try in order and stop at the first that works.

1. SeedSwap HOME page: Remove from HOME.
2. From the Mac: delete `SD:/config/nro-forwarder/` and any `SD:/kaihen/contents/<id>/` folder
   this project created.
3. From the Mac: delete `SD:/kaihen/plugins/seedswap-sig.nso`. Installed forwarders can no longer
   start but are harmless, and are removed later from SeedSwap.
4. Restore the SD card copy.

### Stop and ask before

Anything outside these rules, any change to a pin, any step whose failure mode cannot be bounded,
any push to a remote, anything that publishes binaries, any download.

## Never in git

`prod.keys`, `*.keys`, `*.npdm`, `codeinfo.bin`, `*.nsp`, `*.nca`, `*.xci`, `*.nup`, `hosts/`,
`icons/`, `out/`. Everything console-specific comes from the owner's own console and stays off
GitHub. Never invent keys, NPDMs, signatures or title data, and never ask the owner to download
any.

## Records

- `STATUS.md` is the project log. At the end of every session append: date, phase, what was done,
  commit hashes, SHA-256 of every binary copied to the SD card, each acceptance criterion with
  PASS, FAIL or NOT RUN and its evidence, and open questions.
- Hardware test instructions go in `docs/test-phase-N.md` as numbered steps with a results table.
- When a hardware result changes what is known, update the "Verification status" table in
  `ARCHITECTURE.md` in the same session.

## On-console log files

| File | Written by | Shows |
|---|---|---|
| `SD:/config/seedswap/log.txt` | SeedSwap | Install, donor choice, signing, errors |
| `SD:/kaihen/seedswap-sig-status.txt` | seedswap-sig plugin | Whether the FS patches are on |
| `SD:/kaihen/layeredfs/status.txt` | kaiHEN | Whether LayeredFS is on, last title's folder |
| `SD:/kaihen/nro-cleanup.txt` | hbloader | What the last NRO left behind, why a process ended |

## Reporting

Lead with the outcome. Then what was verified and how, what is still unverified, and the exact
next action for the owner. Keep it short; detail goes in `docs/`.
