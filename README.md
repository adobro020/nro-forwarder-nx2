# NRO-Forwarder-NX2

HOME-menu forwarders for **Nintendo Switch 2**: HOME tiles with a **custom name and icon** that launch a
homebrew **`.nro`** of your choice **without holding R**, then return cleanly to HOME.

> **Status: Phase 0 (pre-flight).** Nothing is built yet and nothing has been tested on hardware.
> Do not use this on a console yet.

## Scope

In scope: launching homebrew `.nro` files that you own or wrote from custom HOME tiles.

Out of scope, and never to be added: game-dump conversion, DLC/save/mod features, cryptographic keys,
signature forgery, or any copyrighted content.

## Target (fixed, not configurable)

| Component | Version |
|---|---|
| Console | Nintendo Switch 2, **firmware 23.0.1**, kept **offline**, never updated |
| Runtime | **kaiHEN 20261201.1**, entered via seedsow-semi-untethered, ns2jb, or a CivSwitch-based tool |

## How it works (summary)

kaiHEN has no "auto-open homebrew" setting, and Loader always verifies program signatures. So the plan is
to run a **lightly modified ounce-hbloader** as the code of a **real, genuinely-signed host title**, served
by kaiHEN **LayeredFS** (SD-only, reversible). The loader reads `SD:/kaihen/forward.ini` and boots the
named `.nro`. Only after that works from HOME is SeedSwap's `home.c` mechanism used to give the tile a
custom name and icon. That step writes NAND, so it is gated behind a full NAND backup and a proven
removal path.

See [ARCHITECTURE.md](ARCHITECTURE.md) for the technical model, [UPSTREAMS.md](UPSTREAMS.md) for the
pinned upstream projects, and [docs/opus-prompts/](docs/opus-prompts/) for the phase plan.

## ⚠️ Safety

This is custom-firmware work on a modified console. It can **permanently brick** the console or get it
**banned**. The rules:

- Stay on **fw 23.0.1** and **offline**. Never update.
- The **hold-R → hbmenu** recovery path must always keep working.
- SD-only changes come first; every change has a tested undo.
- No NAND write without a full NAND backup off the console and a proven `home_remove()` round-trip.
- Signatures are never forged.

## License

**GPL-2.0-only** (see [LICENSE](LICENSE)). This project combines code from SeedSwap (GPL-2.0-only), so
the whole is GPL-2.0-only. Upstream files keep their own SPDX headers and license files:
ounce-hbloader is ISC, kaiHEN is GPL-2.0-only (libkaihen ISC; kaiHEN's license text is not altered).

## Credits

- **ouncebrew**: kaiHEN, libkaihen, libounce, ounce-devkit, ounce-hbloader, ounce-hbmenu
- **Hinoaaaaaf212**: SeedSwap (HOME install mechanism, `seedswap-sig` plugin)
- **rushinz**: seedsow-semi-untethered
- **kurumuz**: ns2jb
- The **nx-hbloader** and **nx-hbmenu** authors (switchbrew)
