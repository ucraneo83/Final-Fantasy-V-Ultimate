# Final Fantasy V Ultimate: plan

Goal (user, 2026-12-07): the same scope as FF3 Ultimate, for FF5. The SNES
game, rebuilt from the disassembly, with everything Final Fantasy V Advance
added (script, jobs, items, monsters, dungeons, bestiary, music player, menus
in the GBA look, fixes), plus the PSX opening and ending movies through MSU-1.

As in FF3 Ultimate, no copyrighted data is committed: the SNES data is ripped
from the user's Japanese ROM (`make rip`), the Advance data, text and fonts are
read from the user's GBA ROM at build time (`vanilla_gba/ff5a.gba`), and the
movies are made from the user's PSX disc.

## What is different from FF3 Ultimate

- **There is no official English SNES release.** The base is the Japanese
  1.0 ROM. Upstream's `ff5-en` target is the RPGe fan translation; it is not
  used. The English text comes from the GBA script from the start, so the
  script import and the English fonts are the first phase here, not the last.
- **The Japanese engine draws fixed-width kana and kanji.** Name fields are
  sized for kana (items 1 icon + 8 cells, jobs 8 cells...). English names need
  proportional drawing (VWF) everywhere from the first English build; in FF3
  this was an upgrade of a working English game.
- **The dialogue renderer has no VWF.** The Japanese dialogue draws 12x12
  kanji/kana cells. A new English dialogue renderer with the GBA dialogue font
  (and its widths, so lines wrap as on the GBA) is needed.
- **Same TOSE engine on the GBA.** The FF6 Advance decoders carry over: the
  FF5A script is one `TEXT` bank of 6009 strings decoded with the FF6A method
  (`tools/gba_text.py`), and the three `FONT` blocks have the same layout.

## Phases

| Phase | Content |
|---|---|
| P0 Foundation | Disassembly (everything8215/ff5) building the Japanese ROM byte for byte; GBA script decoder; plan. **Done.** |
| P1 English game | ROM expanded to 4 MB (HiROM, banks C0-FF); GBA fonts (dialogue, menu, 8x8) read at build; VWF for dialogue, field menus and battle; the whole GBA script imported (names, menu labels, dialogue, battle messages and dialogue, descriptions, map titles). Result: the SNES game, fully in Advance's English. |
| P2 GBA data and fixes | Advance's changes to jobs, abilities, items, spells, monsters, shops and formations (table diffs against the GBA ROM); the SNES bugs Advance fixed. |
| P3 New jobs | Gladiator, Cannoneer, Oracle, Necromancer: job and ABP data, commands and abilities, stat/equipment tables, menus, field and battle sprites for all five characters, where Advance hands them out. |
| P4 New items, spells, monsters | Advance's new equipment and items, the Necromancer's Dark Arts, the new monsters (stats, AI, graphics). |
| P5 New content | Sealed Temple, Cloister of the Dead and its boss rematches, Omega Mk.II, Neo Shinryu, Enuo; maps, events, dialogue, formations, chests. |
| P6 Extras and menus | Bestiary, Music Player (unlocked by a cleared save), dash, Advance's Config options, the GBA menu look, cleared-game flag. Quicksave not ported (as FF3). |
| P7 Movies | PSX opening and ending through MSU-1 (port of FF3 Ultimate's player and tools; needs the PSX disc). |
| P8 Regression and play-tests | Vanilla build kept byte-exact (`make check`); data tables against both ROMs; event sweeps; full play-through. |

Each phase keeps the vanilla Japanese build available (`make check`), so every
engine change can be compared against the original game, as in FF3 Ultimate.
