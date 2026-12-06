# NRO Forwarder NX2

HOME-menu icons ("forwarders") for **Nintendo Switch 2** that start a chosen homebrew `.nro`
directly, with a custom name and icon and without holding R, on a console running kaiHEN.

> **Status: Phase 0 (Mac setup).** Nothing is built for the console yet and nothing has been tested
> on hardware. Do not use this on a console. Progress is logged in [STATUS.md](STATUS.md).

## How it works

A forwarder is a tiny title installed through SeedSwap's existing "Add to HOME" pipeline. Its code
is a lightly modified ounce-hbloader, which reads `SD:/config/nro-forwarder/<program id>.ini` and
starts the `.nro` named there. kaiHEN is not changed. The full design is in
[ARCHITECTURE.md](ARCHITECTURE.md); the source research is in
[nro-forwarder-research.md](nro-forwarder-research.md); the phase plan is in
[nro-forwarder-prompts.md](nro-forwarder-prompts.md); the pins and working rules are in
[CLAUDE.md](CLAUDE.md).

| Project | Pin | Changed |
|---|---|---|
| [ouncebrew/kaihen](https://github.com/ouncebrew/kaihen) | tag `20261201.1` (`605b6ba`) | No |
| [ouncebrew/ounce-hbloader](https://github.com/ouncebrew/ounce-hbloader) | `36b31e8` | Small, fork branch `forwarder` |
| [Hinoaaaaaf212/SeedSwap](https://github.com/Hinoaaaaaf212/SeedSwap) | `58e9472` (v1.6.1) | Additive, fork branch `forwarder` |
| [ouncebrew/ounce-devkit](https://github.com/ouncebrew/ounce-devkit) | `75cea55` (SeedSwap), `707bcc9` (hbloader) | No |

## Secrets policy

Nothing specific to a console is ever committed to this repository or to the forks:

- `prod.keys` and any `*.keys` file
- `*.npdm` and `codeinfo.bin` (donor material SeedSwap captures from the owner's games)
- `*.nsp`, `*.nca`, `*.xci`, `*.nup` (packages and dumps)
- `hosts/` and `icons/` folders, and build output in `out/`

These come only from the owner's own console and stay on the owner's machines. The project never
invents keys, NPDMs, signatures or title data, and never asks anyone to download them. The root
`.gitignore` and both forks' `.gitignore` list these patterns, and CI fails if any is tracked.

## Safety

This is custom-firmware work on a modified console. It can brick the console or get it banned.

- Stay on firmware **23.0.1** and **offline**. Never update.
- Install to the SD card first; every hardware step has a written rollback.
- Make a full SD card copy before any phase that installs titles (`scripts/backup-sd.sh`).
- Recovery, in order: remove the forwarder in SeedSwap; delete `SD:/config/nro-forwarder/`;
  delete `SD:/kaihen/plugins/seedswap-sig.nso`; restore the SD card copy.

## License

**GPL-2.0-only** (see [LICENSE](LICENSE)). This project combines code from SeedSwap
(GPL-2.0-only), so the whole is GPL-2.0-only. Upstream files keep their own SPDX headers and
license files: ounce-hbloader is ISC, kaiHEN is GPL-2.0-only (libkaihen ISC).

## Credits

- **ouncebrew**: kaiHEN, libkaihen, libounce, ounce-devkit, ounce-hbloader, ounce-hbmenu
- **Hinoaaaaaf212**: SeedSwap (HOME install mechanism, `seedswap-sig` plugin)
- The **nx-hbloader** and **nx-hbmenu** authors (switchbrew)
