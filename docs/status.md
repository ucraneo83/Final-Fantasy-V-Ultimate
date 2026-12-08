# FF5 Advance port: status (2026-12-07)

Plan: docs/plan.md.

## Done
| Area | What works |
|---|---|
| Base (P0) | everything8215/ff5 disassembly with its history; `make rip` from the Japanese 1.0 ROM, `make check` builds it byte for byte (CRC32 `C1BC267D`). Two unused stale regions in bank C3 (`$C30170-$C301FF`, `$C3A06F-$C3A2FF`) are ripped as padding so the match is exact. The romtools submodule is pinned to the version the rip needs. |
| Test harness (P1a) | Headless Mesen2 (`test/`): deterministic runs (zeroed RAM, no frame skipping), button input, pokes, dumps, screenshots; `compare_roms.sh` compares two ROMs frame by frame. FF5 Advance boots with the user's GBA BIOS (kept outside the repo). |
| 4 MB ROM (P1b) | `make` builds `rom/ff5-ult.sfc` (4 MB HiROM, banks E0-FF free, `ULTIMATE=1`). Against vanilla: title, New Game and the prologue, 12,000 frames, all 25 screenshots identical. |
| GBA script (P0) | `make gba-text` decodes the whole FF5 Advance script (6009 strings) from `vanilla_gba/ff5a.gba` to `build/gba/text.en.txt` (untracked). Same format as FF6 Advance: `TEXT` bank at `0x36DD54`, dialogue font at `0x3ED9B0`, strings end with code `0x0D`. |

## P1c: English dialogue renderer (in progress)
- The Japanese field renderer already draws at pixel level (a glyph shifted
  into a 32-pixel buffer, 16-pixel blocks sent to VRAM); it always advanced
  13 px. The Ultimate build keeps it and changes, under `ULTIMATE`: the glyph
  source (GBA dialogue font, `tools/gba_font.py`, made at build from the GBA
  ROM into `build/gba/`), the advance (the GBA width of each letter), and the
  page buffer (4 lines of 60 bytes at $1B00, as RPGe; $1AD1-$1CFF is never
  touched in the prologue). New code: `src/ex/ex-main.asm` (bank E0).
- Encoding: Japanese control codes unchanged ($00 end, $01 new line, waits,
  names, items); letters $20-$AC = GBA glyph + $20; the MTE word codes stay
  available for a dictionary later.
- Text width stays 208 px (13 blocks of 16 px): widening needs the window
  frame, yes/no and gil tiles ($3D0-$3FF) moved; for later (GBA look). The
  importer re-wraps the 438 of 6642 GBA lines (6.6%) wider than 208 px.
- Tested: the king's first prologue line replaced at run time
  (`test/dlg_poke.py` + `PRGPOKE`): four lines of English in the GBA font,
  proportional, correct line starts and page end. A line wider than 208 px is
  cut at the window edge (the importer must prevent it).
- Left: letter shadow (the Japanese window has none; FF3 kept the GBA shadow),
  names and items inside dialogue (still kana tables), map title centering
  (by character count), menus and battle text.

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
- P1c: GBA fonts and proportional text (dialogue, menus, battle). The RPGe
  build's `LANG_EN` blocks mark the 124 places a translation touches
  (battle graphics 66, field 28, menus 25, text 5).
- P1d: the script import.
