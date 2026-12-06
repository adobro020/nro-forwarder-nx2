# Status log

One entry per session, newest last. Labels: `VERIFIED-SOURCE`, `VERIFIED-HARDWARE`, `UNVERIFIED`.

## 2026-12-05, Phase 0: Mac setup, forks, baseline builds

No console involved. No upstream code changed.

### Mac

| Item | Value |
|---|---|
| macOS | 27.2.1 (26B131), arm64 |
| git | 2.54.0 |
| gh | 2.105.0, logged in as `adobro020` (scopes repo, workflow) |
| Docker | Docker 29.10.0 client, server 29.5.2 linux/arm64, Colima 0.10.3 (6 CPU, 6 GiB) |

Colima's VM cannot read `~/Downloads`: a `docker run -v "$PWD/SeedSwap/seedswap:/work"` mount is
empty inside the container. Worked around by streaming the source in with tar (CLAUDE.md, "Build
commands"). Giving Colima access to Downloads, or moving the folder, would allow the plain mount.

### Workspace

| Folder | Remote(s) | Checked out | Notes |
|---|---|---|---|
| `kaihen/` | origin ouncebrew/kaihen | tag `20261201.1` = `605b6ba6066fb38fa6f451a872113ab4632a59fc` | `chmod -R a-w`; write test refused |
| `ounce-hbloader/` | origin adobro020/ounce-hbloader (fork), upstream ouncebrew | branch `forwarder` from `36b31e89e72be2b22931dd9d0edf7473d6c30069`, plus `933072d` (.gitignore) | not pushed |
| `SeedSwap/` | origin adobro020/SeedSwap (fork), upstream Hinoaaaaaf212 | branch `forwarder` from `58e9472d3ed1ef6a0b61723aa8bc2cb183af0bbf` (v1.6.1), plus `e54d991` (.gitignore) | not pushed |
| `ounce-devkit/` | origin ouncebrew/ounce-devkit | HEAD `707bcc9`; images built from `75cea55` and `707bcc9` via `git archive` | |

The root repo already existed on GitHub (`adobro020/nro-forwarder-nx2`, public, `main` protected by
the `checks` job) from an earlier plan. This folder was attached to it; the superseded docs
(`docs/opus-prompts/`, `docs/phase-0/PREFLIGHT.md`, `UPSTREAMS.md`: SeedSwap v1.4.0 and the
`SD:/kaihen/forward.ini` design) were removed and remain in git history. LICENSE, CI and the SD
backup scripts were kept.

### Toolchain

kaiHEN 20261201.1's release does not pin the devkit: `release.yaml:28-34` builds
`https://github.com/ouncebrew/ounce-devkit.git` at whatever HEAD is, with packages "as the [ounce]
repository serves them now" (VERIFIED-SOURCE). The newest devkit commit before the release
(tag 2026-12-01 19:53 +0300) is `707bcc9` (2026-11-27). It differs from SeedSwap's pin `75cea55`
(`SeedSwap/.github/workflows/build.yml:17`). Two images were built:

| Image | Devkit commit | Image ID | Toolchain | Used by |
|---|---|---|---|---|
| `ounce-devkit:seedswap` | `75cea55` | `sha256:6f8e5d32c183e82710e82391145ab9dbbc29d47b8ba0c372314db43db4878e33` | devkitA64 r29.2 (GCC 15.2.0), devkit tarball 20261115b | SeedSwap (its CI pin) |
| `ounce-devkit:kaihen` | `707bcc9` | `sha256:00fc69e47f67ad10a7a2a4f9e9b7b3cc4dd52592a35069d49548438f5627749f` | devkitA64 r30 (GCC 16.1.0), libounce 20261127-1, ouncevk 20261123.1-1, libkaihen 20261201.1-1 | ounce-hbloader |

Base image for both: `devkitpro/devkita64:20260219@sha256:1fc388c3a0d34bd2045a6dadcb1020e069d5f876a187fd705de14b4440c00282`,
which has an arm64 manifest, so builds run natively (no `--platform linux/amd64`).

`ounce-devkit:kaihen` installs packages from the [ounce] repository at build time, so a rebuild on
a later day may get newer packages than kaiHEN's release did. hbloader `36b31e8` does not compile
in `ounce-devkit:seedswap` (`clean_main.cpp:164: 'DynlinkLoadedModule' does not name a type`).

### Builds

| Binary | Image | SHA-256 | Size | Result |
|---|---|---|---|---|
| `SeedSwap/seedswap/seedswap.nro` | `:seedswap` | `bfce63af8e7f4045d62a7fa232a8fdad6ea8d438b71db9a2e2929f2fb93d595c` | 2222174 | matches `SHA256SUMS.txt` (`shasum -c`: OK) |
| `out/hbloader/main` | `:kaihen` | `b988d45167ac52e1fa777fe71fcde1a21c92d29512f0540c1f7402a3462e161e` | 71915 | builds; `--no-cache` rebuild gives the same hash |

The SeedSwap build did not rebuild `plugin/`: `source/sigplugin.S` embeds the committed
`seedswap-sig.nso` (no `plugin/` compile lines in the make log).

Release comparison (owner approved the download): `kaiHEN-20261201.1.zip`, 20965958 bytes, from
https://github.com/ouncebrew/kaihen/releases/download/20261201.1/kaiHEN-20261201.1.zip, SHA-256
`352ab7668b3bea2aa096718bc9aef687880dcddac31ca634b1229c5d6559d1be` (equals GitHub's published
digest). Kept in `out/kaihen-release/` (git-ignored).

| File | SHA-256 | Size |
|---|---|---|
| release `sdcard/kaihen/bin/game/main` | `b988d45167ac52e1fa777fe71fcde1a21c92d29512f0540c1f7402a3462e161e` | 71915 |
| our `out/hbloader/main` (`36b31e8`) | `b988d45167ac52e1fa777fe71fcde1a21c92d29512f0540c1f7402a3462e161e` | 71915 |

**Identical** (`cmp`: no differing bytes). kaiHEN's release builds hbloader at `e34f4af`
(`kaihen/Dockerfile:17`); `36b31e8` is the merge commit of `e34f4af` with the same tree
(`git diff e34f4af 36b31e8` is empty). The release's `system.json` names libounce `20261127-1`
and ouncevk `20261123.1-1`, the versions in `ounce-devkit:kaihen`. So the loader shipped in
forwarders will be built from exactly the stock loader's sources and toolchain, plus our change.

No binaries were copied to the SD card in this phase.

### Secrets

Root `.gitignore`, both forks' `.gitignore` and the root CI's forbidden-file check cover
`prod.keys`, `*.keys`, `*.npdm`, `codeinfo.bin`, `*.nsp`, `*.nca`, `*.xci`, `*.nup`, `hosts/`,
`icons/`, `out/`. A search of the workspace (including `kaihen/`) found none of these files.
Policy written in README.md.

### Research references re-verified (`nro-forwarder-research.md`, "What each project does today")

All `VERIFIED-SOURCE` at the pins:

- ounce-hbloader: `clean_main.cpp:20` MenuPath, `:22` CleanupStatusPath, `:34` GameSyscallHints
  (bit 0x29 set in `0x007c33fffffffffe`), `:58-59` homebrew session, `:1023-1033` loop, `:1030`
  menu-exit test, `:1086-1101` `ldrRoInitialize()`/`runMenu()`; `cycle.c:24` Select, `:39` Step,
  `:63-71` fallback to menu. All correct.
- kaiHEN: `game_arm.cpp:27-30`, `:153-167`, `:378`, `:412`, `:467`, `:606`, `:661`;
  `policy_package.cpp:90`; `ro/source/session.cpp:508`; `hen/source/server.cpp:479`;
  `program_id.hpp` `isApplicationProgramId()`; `protocol.h:218` `program_id`, command 25 at `:205`;
  no `code_verification`/`signature_data` in the tree; config keys `[layeredfs] enabled`,
  `[modules] attach`, `[hbloader] override_key`. All correct.
- SeedSwap: `home.c:288`, `:960`, `:1393`, `:1514`, `:1583-1586`, `:1601`, `:1893`, `:1910`,
  `:2486`, `:2585`, `:2812`, `:3313`; `platform.h:183-211`; `nupkg.c:350`, `:372`, `:428`, `:439`,
  `:466`, `:574`; `hosts.c:130`; `ui.c:941-946`; `home.h` `HOME_ICON_MAX`, `HOME_MAX_INSTALLS`;
  `plugin/source/main.c:7-9`. All correct.

Discrepancies (minor, no design impact):

1. "Corrupted data" (the flag `home_repair_record()` clears) does not appear as a string in
   SeedSwap's source or INSTALL.md; the research's wording is a description, not a quote.
2. `ui.c:941-946` never names `HOME_FILES_DUMP` on the SD `.nup` path; it gets that value because
   `memset` zeroes the struct (`:938`) and `HOME_FILES_DUMP` is the enum's first member
   (`home.h:39`). Same result as the research says.
3. `platform.h:182-211`: the `home_*` declarations start at `:183`.

### Acceptance criteria

| Criterion | Result | Evidence |
|---|---|---|
| All three repos at the pinned commits; kaihen tree read-only | PASS | Workspace table; `touch kaihen/x` refused |
| `seedswap.nro` built on this Mac matches `SHA256SUMS.txt` | PASS | `shasum -a 256 -c`: OK |
| ounce-hbloader `main` builds; hash vs release recorded, explained if different | PASS | Byte-identical to the release's `sdcard/kaihen/bin/game/main`; deterministic on rebuild |
| Forks exist, `forwarder` branches exist locally, nothing pushed | PASS | `adobro020/ounce-hbloader`, `adobro020/SeedSwap`; forks' remote branches untouched |
| Research references re-verified; discrepancies listed | PASS | Section above |
| STATUS.md has the Phase 0 entry with image digests and binary hashes | PASS | This entry |

### Open questions

None.

## 2026-12-05, Phase 0 follow-up: Colima mount

The empty bind mount was not macOS privacy: `~/.colima/default/colima.yaml` lists explicit
`mounts:` (two other projects), which replaces Colima's default home mount. On the owner's request
this folder was added (`/Users/adonisalfarone/Downloads/NRO-Forwarder-NX2`, writable) and Colima
restarted; no containers were running. Only this folder was added, not all of `~/Downloads`, to
match the existing entries and avoid overlapping them. The previous config is backed up in the
session scratchpad.

Verified: from a clean state, `docker run --rm -v "$PWD/SeedSwap/seedswap:/work" -w /work
ounce-devkit:seedswap make` exits 0 and `shasum -a 256 -c SHA256SUMS.txt` reports OK. CLAUDE.md's
build commands use the plain mount again.

Rollback: delete the three-line `NRO-Forwarder-NX2` entry under `mounts:` and run `colima stop`,
`colima start`.
