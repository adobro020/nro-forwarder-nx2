# Upstream projects and fork plan

Every upstream project is pinned to an exact ref. Never float to `main`. Phase 1 vendors these (as
submodules or vendored copies with a `COMMITS.txt`) and builds them in the pinned toolchain image.

| Project | Upstream | Pinned ref | License | Use | Change |
|---|---|---|---|---|---|
| ounce-hbloader | `ouncebrew/ounce-hbloader` | `36b31e8` | ISC | the NRO launcher | **one localized change**: `switch2/clean_main.cpp` `runMenu()` + one helper file |
| kaiHEN | `ouncebrew/kaihen` | release `20261201.1` (`605b6ba`) | GPL-2.0-only (libkaihen ISC) | runtime: HEN, RO, LayeredFS, libkaihen | none |
| SeedSwap | `Hinoaaaaaf212/SeedSwap` | tag `v1.4.0` (`b80fd1d`) | GPL-2.0-only | `home.c` HOME install; `seedswap-sig` plugin | none unless a phase says so |
| ounce-devkit | `ouncebrew/ounce-devkit` | `75cea55` (SeedSwap's pin) | see upstream | Docker toolchain (`FROM devkitpro/devkita64:20260219`) | none |
| ounce-examples | `ouncebrew/ounce-examples` | pin in Phase 1 | see upstream | first test target NRO | none |

## Fork plan

Forks are only needed where this project carries changes:

- **Fork `ounce-hbloader`.** It carries the one `runMenu()` change on a branch cut from `36b31e8`.
- **kaiHEN, SeedSwap, ounce-devkit, ounce-examples: no fork needed.** They are used unchanged and
  pinned by commit. Fork one only if a phase explicitly requires a change.
- **This repo** holds the glue: build wrapper, CI, SD-overlay packaging, management scripts, and
  phase results notes.

## Branches

One branch and PR per phase: `phase-0-preflight`, `phase-1-toolchain`, `phase-2-hbloader-target`,
`phase-3-home-launch`, `phase-4-home-decoration`, `phase-5-manage-release`. Release tags are made only
from builds that passed on hardware. Until then, tags are pre-release (hyphenated, e.g.
`v0.1.0-experimental`).
