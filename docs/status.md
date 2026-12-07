# FF5 Advance port: status (2026-12-07)

Plan: docs/plan.md.

## Done
| Area | What works |
|---|---|
| Base (P0) | everything8215/ff5 disassembly with its history; `make rip` from the Japanese 1.0 ROM, `make check` builds it byte for byte (CRC32 `C1BC267D`). Two unused stale regions in bank C3 (`$C30170-$C301FF`, `$C3A06F-$C3A2FF`) are ripped as padding so the match is exact. The romtools submodule is pinned to the version the rip needs. |
| GBA script (P0) | `make gba-text` decodes the whole FF5 Advance script (6009 strings) from `vanilla_gba/ff5a.gba` to `build/gba/text.en.txt` (untracked). Same format as FF6 Advance: `TEXT` bank at `0x36DD54`, dialogue font at `0x3ED9B0`, strings end with code `0x0D`. |

## GBA ROM survey (first pass)
- Text bank layout by index: field dialogue (0-~2410; the SNES has 2160
  entries), ability names, battle messages and battle dialogue, commands and
  descriptions, item names, summons, job descriptions and names (3597-3622:
  the 22 SNES jobs plus Necromancer, Oracle, Cannoneer, Gladiator), spell
  descriptions, map titles (3760-4300), menu labels (4300-4560), spell and
  attack names, monster names (4859-5261: includes Omega Mk.II, Neo Shinryu,
  Enuo), item descriptions, rare items, load screen and location names.
- Control codes still to be traced (newline, key wait, page end, Bartz's name,
  speaker tags).

## Next
- P1: ROM expansion to 4 MB, then fonts and VWF, then the script import.
