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

### SRAM banks $32-$34 (2026-12-10)

SRAM is 64 KB. While a battle runs, banks $32-$34 ($6000-$7FFF each, the last
$6000-$74FF) hold the field's $7F:0000-$54FF (map layouts), which the battle's
proportional windows use (BattleWrap_ext, ex-main.asm). Not part of any save.
