# Ultimate save block

The SNES game saves $0500-$0AFF ($600 bytes) per slot; the four slots sit
$700 apart in sram ($30:6000, $6700, $6E00, $7500), so $600-$6FF of each
slot was never written. Ultimate keeps 192 bytes of extra state in work ram
at $7E:FF40-$7E:FFFF (never touched by the field, menus or battle: measured
with `test/ramuse.lua`, and outside the proportional menu buffers
$7E:E000-$FF3F) and saves it right after each slot, at slot + $600.

- Save (`SaveSram_ext`) and load (`LoadSram_ext`) replace the menu's sram
  copies with same-size calls; the save-slot preview still loads only
  $0500-$0AFF and restores it, so the block is not touched there.
- New Game clears it (`InitEventFlags_ext`, with the event flags).
- Old saves: the block reads as whatever was in sram (0 on a new file).

| Offset | Size | Use |
|---|---|---|
| $00 | 1 | reserved (format version) |
| $01 | 1 | available jobs 24-25 (P3a) |
| $02 | 32 | job level / ABP of jobs 22-25, 4 characters x 4 jobs x 2 bytes (P3a) |
| $22 | 2 | Dark Arts learned, bit i = attack $F3 + i (P4) |
| $24 | 8 | not saved state: who killed each monster this battle (Dark Arts learning) |
| $2C-$2D | 2 | not saved state: index of the chest being opened (UltChestIdx, field) |
| $2E-$2F | 2 | free |
| $30-$5F | 48 | not saved state: cursor memory of the battle lists of Dark Arts, Condemn, Predict (cleared each battle) |
| $60 | 1 | not saved state: battle Mix menu in Combine mode |
| $61-$62 | 2 | not saved state: btlgfx, drawing Condemn's list (its names) |
| $63-$6A | 8 | not saved state: Predict countdown per party member (u16) |
| $6B-$72 | 8 | not saved state: Predict outcome, MP digit at the input (x4 each) |
| $73-$7E | 12 | not saved state: HP digit of each combatant (Predict) |
| $7F-$8A | 12 | not saved state: Condemn effect per combatant ($FE none) |
| $8B-$A3 | 25 | not saved state: the out-of-turn action (saved action, timer, spell...) |
| $A4-$A5 | 2 | not saved state: btlgfx, end of the school being listed |
| $A6-$AF | 10 | free |
| $B0-$B3 | 4 | not saved state: the menu's tile copy (`mvn bank,$7E; rtl`, P3c) |
| $B4-$BC | 9 | free |
| $BD-$BF | 3 | battle scratch: Finisher element, Bladeblitz hands, Open Fire shot |

Tested: a value poked into the block is saved on the world map, and comes
back after a fresh boot and loading the slot.

## Extended save block (P6, 2026-12-09)

SRAM is 16 KB. $31:6000-$63FF: the live block (1 KB) the game uses with long
addressing; $31:6400 + slot x $400: each slot's copy (load/save copy it).

| Offset | Size | Use |
|---|---|---|
| $00 | 2 | magic $3555 (no magic: the block loads empty) |
| $02 | 1 | flags: $01 the game was cleared (ex/clear_save.asm; the file shows a star) |
| $10 | 12 | achievements unlocked: bit n = achievement n (ex/achieve.asm) |
| $1C | 1 | achievements: tablets seen (bits 0-3) |
| $1D | 1 | achievements from battle: Enuo $01, Omega Mk.II $02, Neo Shinryu $04, Neo Exdeath with no one dead $08, walked away from the final battle $10 (the last floor after the tree scene, then a world map); $20 marks the last floor seen after the scene, cleared when the final battle begins |
| $1E | 2 | achievements: legendary weapons seen (bits 0-11) |
| $40 | 646 | bestiary kills, u16 per entry (323) |
| $300 | 64 | not saved data: the Bestiary's and the Achievements' work variables |

### Outside the blocks ($31:7400-$7FFF)

| Address | Size | Use |
|---|---|---|
| $31:7400 | $700 | the save data ($0500-$0BFF) kept when the last battle begins |
| $31:7B00 | 2 | $3555 while that copy is valid (cleared once used) |
| $31:7B02 | 2 | menu mode for the cleared game's save screen (cleared at power on) |
| $31:7B04 | 2 | "The End": fade state, buttons last frame |
| $31:7B06 | 2 | scratch |
| $31:7B10 | 20 | the load screen's Extra (ex/extra.asm): work variables; the first word (in Extra) cleared at power on |

$31:7C00-$7C3F: Advance's battle effects (ex/effect_u.asm), each thread's last
picture; and in work RAM $7E:7D09-$7D28, the entries of sprites 0-7 in the
effects' oam copy, which the game never uses. Neither is saved data.

### SRAM banks $32-$34 (2026-12-10)

SRAM is 64 KB. While a battle runs, banks $32-$34 ($6000-$7FFF each, the last
$6000-$74FF) hold the field's $7F:0000-$54FF (map layouts), which the battle's
proportional windows use (BattleWrap_ext, ex-main.asm). Not part of any save.
$34:7500-$78BA: the menu windows' gradient (GradBuild_ext, ex/menu_u.asm), made
again at every menu's start. $31:7B30 and $7B40-$7B4F: that file's scratch.
$34:78C0-$7DFF: the field's and the battle's gradient tables (ex/grad_u.asm),
made when a map or a battle is loaded; $31:7B50-$7B54: its variables.
$31:7B60-$7B7F: the shop's marks (ex/shop_u.asm), not saved data.
$31:7B80-$7BDF: the title's menu (ex/title_u.asm), not saved data.
$34:7E00-$7E2F: the battle background's third palette (BBG_BASE3).

## Who writes Ultimate's RAM and SRAM (R1c, 2026-12-19)

Measured with `GUARD` (test/probe.lua: every writer of a range, by pc, once
per pc or once per `GBUCKET` frames) and test/guard_report.py (the pc named
by its routine and segment). Runs: the 16 suite cases (power on, title and
load screen; New Game, the opening with dialogue, portraits, a battle and
name entry; field and world-map battles; every field menu, Achievements,
Config; save; load) and the whole ending from the Rift's last floor (the
final scene, Exdeath and Neo Exdeath, the prophecy, the epilogue, the staff
roll, the four character scenes, "The End", the cleared game's save).

| Area | Use | Other writers seen | Why it is safe |
|---|---|---|---|
| $7E:FF40-$7E:FFFF | ULT_SAVE (saved at slot + $600) | none: only Ultimate code (ex, btl_ex, and Ultimate's lines in bank C0 `_c05cbd` UltChestIdx, C1 `_c1UltCursorClear`, C2 `Monster` kill table) | persistent; nothing else touches it |
| $30:6600-$66BF, $6D00, $7400, $7B00 (+$BF) | ULT_SAVE's copy per slot | SaveSram_ext only | |
| $31:6000-$7FFF | extended block, its copies, the cleared game's data | ex code only (achievements, bestiary, config, clear_save, SaveExClear) | |
| $32:6000-$34:74FF | the field's $7F:0000-$54FF during a battle | BattleWrap_ext only | |
| $34:7500-$78BA | the menu windows' gradient | GradBuild_ext only | apart from the battle's copy |
| $34:78C0-$7DFF | the field and battle windows' gradient | GradFldInit_ext, GradBtlInit_ext only | the same |
| $7E:E000-$7E:FF3F | the field menus' proportional text (vwf_menu.asm) | the battle's graphics code (bank C1) and the title's program (ram code at $7F:8000) | other contexts; VwfInit_ext starts over at every menu |
| $7E:FA00-$7E:FBFF | battle: BV_QLINE; menus: VWF_TILES/VWF_Q | each by its own context | as above |
| $7F:0000-$7F:54FF | the battle's proportional windows (vwf_battle.asm) | in the field only: map layouts (`_c016b7`, `_c03cd3`, `LoadWorldTilemap`, `FillTilemap`, `ModBGTilemap`), the decompressor (`Decomp`) | during a battle only btl_ex writes there (checked every 200 frames); the field's data is saved to SRAM $32-$34 and back around each battle |
| $7F:0100-$7F:03FF | the ending's character scenes (credits_vwf.asm) | the staff roll's mode 7 (`_c1ebe9`, `_c1ecc1`) after the last scene; the title's program before them | none between the first scene and the last |
| $00:19D5, $19E0-$1A4F, $1CF0-$1CF5 | field dialogue: bank of the text, portraits and letter shadow (face_u.asm), the code drawn | the field's ram clears (`_c0490a` $0000-$1CFF at power on, `_c0491d` $0B00-$1CFF); Ultimate's lines in the dialogue code | the portrait state starts over by its two magic bytes ($19E0 = $A5, $19EB = $3C) |

Not measured: $7E:1B00-$1B43 (BTL_NAME_BUF, battle only: the field's
dialogue page) and $7E:5000 (the Bestiary's text, its own screen). Not run:
vehicles (airship, chocobo, submarine), shops and inns, the movies (no MSU-1
in the harness: their code does not run).
