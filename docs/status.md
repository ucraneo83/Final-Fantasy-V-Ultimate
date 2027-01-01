# FF5 Advance port: status (2026-12-08)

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

## P1d: field dialogue imported (2026-12-08)
- Advance reordered its script: 87 new entries in front, the five identical
  inn messages merged into one, new lines inserted, and its events use a
  format of their own (no SNES event bytes found, raw or LZ77). The mapping
  SNES id -> GBA id is found by content (`tools/gba_dlg_align.py`: banded
  alignment on speakers, name/item/gil/spell variables, digits and length,
  merges only for identical Japanese entries) and committed as numbers only
  (`assets/dlg_map.txt`, 2160 entries; 1 hand fix: 8 "unlocked"). Checked:
  the 14 most uncertain pairs, 14 random pairs, the start and the end.
- `tools/gba_dlg_import.py` converts each mapped GBA entry at build (170 KB,
  banks E1-E3, 24-bit pointers): portraits dropped, boxes become 4-line pages
  (a box ends with new lines to the next page), lines wider than 208 px are
  word-wrapped (centering spaces trimmed first), the Japanese wait values are
  kept where both versions have as many waits, `{0B8}` (close without a key)
  is kept only where the Japanese entry has `{page}`, em dash glyph $AD.
- Engine: all dialogue reads go through `DlgReadByte_ext` (bank in $19D5, as
  RPGe), `DlgGetPtr_ext`, page checks for the 240-byte page (show, inn,
  yes/no). Two fixes found by the test: the wait code needs the accumulator's
  high byte clear (the Japanese glyph loader leaves it 0); letters before a
  pause stayed hidden (a 16-pixel block is sent only when full): before a
  pause and at the end the unfinished block is sent once and the NMI moves the
  VRAM pointer back (`DlgFlush_ext`, `DlgNmiUndo_ext`).
- Tested: the prologue from New Game to the pirate ship (16,000 frames):
  every line in Advance's English, timed scenes advance by themselves, letters
  before pauses shown. Not yet: Bartz's name, item and spell names inside
  dialogue (still the Japanese name tables), map titles, the rest of the game.

## P1c: English menus (2026-12-08)
- **Encoding (FF5U, `tools/ff5u_charmap.py`):** one code table for dialogue,
  menus and battle; digits, punctuation and the big-symbol capitals keep the
  Japanese codes the engine writes directly; other GBA glyphs fill the kana
  codes below $E0; the menu icons ($E3-$F4) and gauges stay.
- **8x8 font:** the Japanese small font with its letters redrawn from the GBA
  menu font (`tools/gba_small_font.py`); no dakuten rows in English.
- **Text:** the 139 menu labels (`tools/gba_menu_text.py`, hand mapping to the
  GBA labels), the 12 name tables (`tools/gba_names.py`: GBA lists found and
  spot-checked; short forms in the Japanese fixed fields), item, job and
  ability descriptions (`tools/gba_desc.py`: items by item id, Advance
  describes every item), Bartz-free item/spell names inside dialogue. Text
  tables in bank E4, made at build, never committed.
- **Proportional menus (`src/ex/vwf_menu.asm`):** the menu text routine draws
  runs of letters in the GBA menu font with its shadow into a 286-tile pool;
  digits and number symbols stay 8x8 so number columns line up; a column code
  ($1E n) keeps multi-field labels on their Japanese columns; the full GBA
  name replaces a shortened one wherever it fits (Freelancer, Attack). Tiles
  go out in the menu NMI (queue of vram-contiguous segments, 2 KB a frame).
- Tested: main menu, items and descriptions, config, save, status.
- Left: digits look loose (centred 8x8 GBA digits); name entry still kana;
  battle text and battle menus; map titles; the screens reached later in the
  story (job, abilities, magic lists, equip lists, shops) to be checked.

## P1: battle, map titles, name entry (2026-12-08)
- **Battle:** big text (attack, command, item names; messages; battle
  dialogue) in the GBA dialogue font with GBA widths; every name escape
  draws the full GBA name (`BtlGetName_ext`); attack names centred by pixel
  width; the 99 battle messages (GBA 2546 + id) and 234 battle dialogue lines
  (GBA 2691 + id) imported with their variables. Battle windows (8x8): no
  dakuten; FF5U letters kept out of the tiles battle uses as a work area
  ($10-$4F). Tested: event battle 1 (Wing Raptor: Breath Wing, Claw, its
  two hint lines).
- **Map titles:** SNES title index -> GBA 5811 + index, centred by width.
  Not yet seen on screen (rendered during a map load).
- **Name entry:** English letter grid (A-Z, a-z, punctuation, digits).
  Not yet tested.
- **Job screen:** job grid, "Knight L-0 0/10", GBA descriptions (tested
  with all jobs unlocked by poking $0840-$0842).
- **Test tools:** `test/make_states.sh` (world map, meteor area, battle 1
  savestates per build), probe `FORCEBATTLE` (calls a field routine from the
  field loop), `TRACE`, `VDUMP` with work RAM.

## P1 open items (for later phases)
- Battle windows still show the short names (WingRptr, Attck): proportional
  battle menus as FF3 Ultimate (GBA look, P6).
- Digits look loose (centred 8x8 GBA digits); long config labels touch
  (Advance's Config layout, P6); dialogue has no letter shadow (P6).
- Not yet seen: map titles, name entry, shops, magic and ability lists,
  equip lists; checked in the play-through checkpoints.

## P2: Advance's data changes (2026-12-08)
- Every SNES gameplay table was located in FF5 Advance and compared record by
  record after undoing Advance's layout changes (docs/gba_map.md).
  `tools/gba_tables.py` converts the GBA records back to the SNES layout and
  patches the linked Ultimate ROM (before the checksum); the list of what it
  changed is written to `build/gba/tables_report.txt`. Nothing ripped is
  committed, only table locations and layouts.
- Advance changed very little of the SNES data: monsters 44 (Jackanapes,
  byte 23), 266 (Liquid Flame, byte 23) and 291 (Gilgamesh, status byte 19);
  weapons 0, 56, 60, 61, 88, 92, 103 (equip-note index and the empty hand's
  "not throwable" bit; display only). Identical: items, armor, spells and
  attacks, commands, monster items, control, specials, formations, encounter
  groups, shops, prices, chests, job stats and abilities, level-up tables,
  passives, AI scripts (format only: `$FC` random-choice marker, battle
  structure offsets 6 lower).
- Advance's new entries (weapons 111-120, armor 81-90 and 95, attacks
  242-252, commands 83-95, specials 97-104, equip types 31+, event battles
  85-93 and 112-127, monsters 256-287 and new bosses, chests on new maps,
  the Cannoneer shop) are listed per table and left to P3-P5.
- Encounter rates (resolved in P3b): Advance's dungeon rate values are
  $E0, $40, $CA, $3A (SNES $E0, $40, $180, $200; world values unchanged),
  and it moved 20 maps (Ship Graveyard, Fire-Powered Ship, Jachol Cave,
  Desert of Shifting Sands) from index 0 to 2: both imported.
- Tested: `make check` (vanilla still `C1BC267D`); the Ultimate build boots
  through the prologue to the world map and the meteor area.

## P2b: SNES bugs Advance fixed (2026-12-08)
- Each bug the disassembly marks was checked in Advance's ARM code
  (docs/bugfixes.md). Advance's port is faithful (it keeps the knife, Scan,
  Sword Slap, berserk, Power Drink and Giant Drink bugs) and fixes six:
  negative equipment stat bonuses, the Old status (0 -> 255), the barrier
  branch and the wrong loop in party reactions, the AI "dead" test on the low
  HP byte, and the monster HP Leak timer read from Status3. Ultimate fixes
  those six (`ULTIMATE`): same-size patches in bank C2 and two routines in a
  new bank E0 segment `btl_ex`; the battle code keeps its size.
- Tested: `make check` (vanilla `C1BC267D`); bank C2 differs from vanilla
  only at the patched bytes; forced event battle 1 played for 1,900 frames
  (attacks, Wing Raptor's AI and form change, its reactions, defeat).

## P3a: the four new jobs' data (2026-12-08)
- Advance's Necromancer, Oracle, Cannoneer and Gladiator are Ultimate jobs
  22-25 (Mime 20 and Freelancer 21 keep the ids the engine tests). Job
  stats, equipment, default commands, innate passives and ability lists
  for 26 jobs are made at build from the GBA ROM (`tools/gba_jobs.py`;
  jobs 0-21 equal the SNES tables byte for byte) and read from bank E4.
- Ultimate save block (docs/save.md): 192 bytes at $7E:FF40 saved after
  each slot (the free $100 bytes of each $700-byte sram slot): availability
  of jobs 24-25, level and ABP of jobs 22-25 for the four characters.
  Tested: saved on the world map, back after a reboot and a load.
- Abilities: commands $57-$62 and passives $A1-$A6 have names (bank D1
  free space; the menu's name pointers extended), descriptions, learned
  bits (bytes 17-19 of each character's 20, unused by the SNES; Dark Arts
  levels listed as one entry like the magic levels), and are learned in
  battle.
- Job screen: 26 jobs in Advance's order in four rows (7/6/7/6), cursor
  table in the freed stale bank C3 bytes. Tested with every job available:
  all icons, cursor moves, Necromancer chosen (commands Fight, Dark Arts,
  Item; level 0, 15 ABP to the first ability), names in the main menu.
- Left for P3b-P3c: the new commands and passives do nothing in battle yet
  (and Gladiator's $62 is past the SNES command table); Advance's jobs use
  the Freelancer sprite on the job screen and garbage in the main menu.
- Test harness note: the emulator's sram file for the Ultimate ROM must not
  be all zeros (an all-zero slot counts as a save and the load menu then
  skips New Game); it is a copy of the Japanese ROM's random file.

## P3b: the new commands in battle (2026-12-08)
- Ultimate uses Advance's attack encoding (attack type $00-$8F in byte 4,
  "hits dead targets" in byte 0 bit 2): item and attack records are written
  that way, battle commands (99), special abilities (170), command delays,
  stat bonuses, command map and battle menus are relocated tables with
  Advance's entries (`tools/gba_battle.py`); the engine reads the flag from
  byte 0, the full type, commands up to $62.
- Command routines $35-$3B and attack types $80-$8F dispatch to bank E0;
  E0 code calls bank C2 helpers with a trampoline (`c2call`). Advance's
  routines are translated call by call (docs/gba_map.md).
- Done and tested on the Wing Raptor (forced event battle, Bartz in the
  job, the command poked into his command slot): Open Fire (Cannoneer,
  attack type $84: 780 damage, victory), Bladeblitz (Gladiator: each hand
  hits every target), Finisher (Gladiator, attack type $81: level-4
  Gladiator, wind, 9999), Oath (Necromancer: Release with a random demon,
  160 damage). Advance's battle messages to $90 imported. Animations:
  placeholders until P3c.
- Passives: Long Reach (back row modifier; tested: 15 damage from the back
  row without, 32 with), Lure and Read Ahead ($A3) in the field random
  battle check (both maps; Advance 0x0A3684), with Advance's dungeon
  encounter rates. Not yet seen in play: the encounter changes (the test
  savestate rides a chocobo; P8).
- ABP Up and EXP Up (Advance 0x0573A0, 0x0573F8: x150/100 per character
  with the ability, rounded down) in GetLootExp. Tested on the Wing Raptor
  (its EXP poked to 101): 5 ABP and 101 EXP without, 7 and 151 with.
- Undead ($A1, and Necromancers): Advance adds "party member with Undead or
  a Necromancer" (0x05726C) after each of the eight SNES undead tests
  (creature type or undead armor); Ultimate sets the undead armor bit in
  ApplyGear instead, which those same tests read. Tested: the bit is set
  for a Necromancer and a Knight with Undead, not for a plain Knight. Two
  more Advance calls sit in its own new attack code and come with it.
- Moved to P4: Dark Arts, Condemn and Predict open Advance's list menus
  $1F-$21, which need battle spell lists past the SNES's 130 entries
  (docs/gba_map.md); Predict's countdown (Advance 0x058968, 0x05A334,
  0x05A3D0, attack types $82, $83) comes with them; Combine (menu $22,
  attack type $85) needs Advance's items above $FF.

## P3c: the new jobs' graphics (2026-12-08)
- Battle sprites and palettes of Advance's four jobs for the five
  characters, made at build (`tools/gba_sprites.py`): Advance's sprite
  sheets (LZ77, pointers at 0x130008, 57 tiles of which the SNES uses 48 in
  a fixed order: checked on 113 of the 114 SNES sheets) and palettes
  (0x23EDC6). Galuf never takes these jobs in Advance (empty sheets there):
  his SNES Mime sheet, taken instead, is empty too (he has left before the
  jobs can be earned: never seen). Ultimate keeps 26 jobs per character in new
  tables (banks E8-EB, palettes EC) read by battle and menu.
- The menu's sprite tile copy picked its source bank among D2-D4; it now
  copies from any bank.
- Tested: Bartz in each new job in battle (Necromancer, Oracle, Cannoneer,
  Gladiator), Lenna, Faris and Krile as Oracles, the main menu with each
  new job, a Knight unchanged, the job screen with 26 sprites.
- The field sprite does not depend on the job (as the SNES).
- Animations: the new commands use SNES ability animations (fight for
  Bladeblitz, Finisher and Open Fire, Release's for Oath). Advance's own
  ($50-$54, its summon for Oath) are not a SNES-style table of routines
  (no matching pointer table in its ROM): left for later polish (P8), with
  credits poses ($46+) for the four jobs if Advance's ending shows them.

## P3d: getting the jobs (2026-12-08)
- Event command $C6 (give job) takes the bit number of the job bits, which
  the job menu reads bit 7 first; Ultimate sends $18-$1F to the save
  block (jobs 24-25) instead of $0843. Tested by calling the command from
  the field loop: $1F sets job 24 in the block, $11 job 22 in $0842.
- Advance's events that give the four jobs are in its new content (the
  Cloister of the Dead for Cannoneer, Gladiator and Oracle; the Sealed
  Temple for Necromancer): moved to P5. Advance's event script index and
  interpreter located (docs/gba_map.md); its opcodes differ from the SNES.

## P4: new items, spells, monsters (in progress, 2026-12-08)
- Advance's new equipment sits in the SNES's unused item slots: weapons
  $6F-$78 (Gladius ... Fairy's Bow) and armor $D1-$DA (Royal Crown ...
  Hyper Wrist) plus $DF; their records are now imported (names and
  descriptions were already in). Their equipment types, element and status
  indices stay within the SNES tables. Only Buckshot, Blastshot, Blitzshot
  and the Medal of Smiting are past $FF in Advance.
- Attack type $8E (Demon's Rod, Advance 0x05C4AC): the rod attack ($3B)
  with Param2 0 and element $08. Tested on Fight against three Goblins
  (event battle 1 pointed at formation 2): Demon's Rod kills its target
  (16 HP) on two timings, as the Magus Rod does. Against the Wing Raptor (a
  boss) it always misses, as the SNES Lilith Rod does there.
- Dark Arts spells: Advance's attacks $F2-$FC imported (empty in the
  SNES) and their names (attack names 156-168, which the Japanese ROM only
  filled with repeats). Attack types ported from Advance (0x05BF14-
  0x05C46A): $87 Drain Touch (drain, no undead reversal), $88-$8B (magic
  damage, then status 1/2/3/4 with hit level - (target level + bonus) + 50;
  $8A 100%), $8C Curse (one of 13 statuses at random), $8D Doomsday (magic
  damage, halved against the party, then attack type $19). Tested through a
  weapon carrying each type against Goblins with poked HP: Drain Touch
  drains (16 damage, Bartz healed to full), $88 404 damage and poison on 2
  of 6 timings, $8A Stop on 6 of 6, Curse paralyzes, Doomsday 532 damage.
- Battle spell lists: 152 slots a character (Advance's layout: Dark Arts
  $7F-$88, Condemn $8C-$93, Predict $94-$96), one array of 4 x 152 per
  field in the SNES's $2D34-$375B; the Targetting array is gone (the menu
  reads byte 0 of the spell's attack data, as the battle start stored it):
  no free work RAM was needed. Measured: during a battle no 608-byte gap
  is safe elsewhere ($7E:F9xx-$FExx and $76D0-$79F8 are animation and
  monster AI space, bank $7F holds decompression buffers). Tested: a Black
  Mage's list (greyed spells, MP), Fire on a Goblin (MP 5 -> 1), Cure on
  Bartz (party target, HP 24 -> 36). The vanilla build assembles the same.
- Dark Arts command (L1-L5, $57-$5B): battle menu $20 opens a two-column
  list (as blue magic, attack names) of slots $7F-$88, filled at battle
  start with the Dark Arts learned (Ultimate save block + $22), spell
  levels 1-5 two by two, castable up to the command's level, costing MP.
  Tested: a Necromancer with L5 casts Drain Touch from the list (336 to a
  Goblin, healed 336, MP 99 -> 84); with L1 only Drain Touch and Dark Haze
  are castable. Fixed on the way: three spell-path tests still read the
  SNES "hits dead" bit 7 of the attack type and masked it away (Advance's
  types $80-$8F became SNES types $00-$0F).
- Dark Arts learning (Advance 0x0E2A20): a monster killed by a party
  member (recorded in KillCharacter) who is a Necromancer teaches its Dark
  Art at victory, announced with message $7B. Advance's table (0x12CDC4)
  is imported for the SNES monsters; its new monsters and bosses come with
  P5. Tested: a Necromancer kills a Zombie Dragon (formation patched for
  the test): "Gained Evil Mist!", learned bit 3 set.
- Combine (Cannoneer, command $60, Advance 0x058098 and attack type $85,
  0x05BB50): Advance's ammo (its items $100-$102) are Ultimate items
  $79-$7B (unused SNES weapon slots; the Medal of Smiting $103 is $7C),
  with Advance's names and descriptions. Battle menu $22 is the SNES Mix
  menu with Combine's eligible items (ammo and the 16 items of Advance's
  0x05705C); the two items are used up as Mix's; shot = special ability
  $6B + 3 x item + ammo, cast at all enemies; attack type $85 (shot
  formula, element or creature crit, status at Param1 % by kind) and the
  48 special ability names (Advance's name table is shifted there).
  Tested on three Goblins: Flame Shot (Buckshot + Flame Scroll) kills all
  three; Chaos Shot (Buckshot + Dark Matter) ~800 damage and Confuse on two
  of three (75 % each); Chaos Cannon's Death misses (Goblins are immune).
  The Mix menu still asks for a target (ignored).
- Fixed in passing: the c2call macro defines an anonymous label, so a
  branch to `:+` must never cross it (named labels in the dispatch chains).
- Seen in passing: the battle "Miss" sprite is still Japanese (P6, GBA
  menu look).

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
- P3b: the rest of the new commands and passives (see above).

## P4: Condemn and Predict (2026-12-09)
- Ported from Advance (0x0583B0, 0x05B8DC, 0x0E1094, 0x05858C; 0x0F1212,
  0x05820C, 0x05CE30, 0x07F31C, 0x058968, 0x0590BC): list slots $8C-$93
  (Condemn, special abilities $A0-$A7, names CondemnName9) and $94-$96
  (Predict's ranks, IDs $FD-$FF, MP 1/3/7); menus $21/$23; attack types $82
  (rank), $83 (Condemn), $86 (Predict outcome, Ultimate), $8F (Condemn's
  effect when the countdown ends, Ultimate); the countdown ticker and its
  messages after the timer effects; outcomes and effects run as an action
  outside the turn (UltTimerAction). RAM: docs/save.md.
- The countdown is the SNES Countdown status (Haste/Slow by StartTimer, as
  Advance); its length 20 minus 0/5/10/13/15 by the Oracle's job level.
- Advance's own outcome animations are replaced by SNES spells played
  without the caster ($FC $07): Flare (Cleansing, Divine Judgment), Aqua
  Breath, Firaga, Meteor, Gravity, White Wind, Regen, Aeroga, Bio. Holy
  cannot play that way (it corrupts the screen).
- Fixed on the way: the two-column lists (Dark Arts too) used the
  three-column menu setup, so the cursor moved by 3 and an MP change
  redrew them as three columns; entries past a school's end are blank; an
  action hitting both sides lost one target (the SNES counts monsters OR
  party bits): the out-of-turn action sets the real count.
- Tested vs Goblins (4095 HP) and Bartz: Condemn Brimstone (2250 fire),
  Rejuvenation (+3700 HP), Recuperation (poison, darkness, mute cleared),
  Salientia (toad), Doom (dead), Still Wing (stop); Predict First and Third
  Rank (MP, countdown 155/95, "Countdown to ...5" messages) and all ten
  outcomes by MP digit: Cleansing (enemies only, ~4700), Deluge (+toad),
  Eruption (+sap), Starfall (+death, Bartz too), Rockslide, Divine Judgment
  (enemies hit, party healed), Healing Wind and Blessing (+regen) on the
  party only, Hurricane (+mute), Pestilence (party only, poison). Ranks a
  character cannot afford are greyed as the SNES spells.
- Combine polish: each shot plays a SNES spell's animation by its item
  (CombineAnim: Firaga for Flame Scroll, Aqua Breath, Thundaga, Bio, Comet,
  Death, Slowga, Flame Thrower, Confuse, Gravity, Berserk, Break, Banish,
  Curaga, 1000 Needles, Mini) instead of special animations past the SNES
  table; CastSpell shows no AttackMessageTbl message for Advance's special
  abilities ($69 and up: those IDs are magic messages). Tested: Buckshot +
  Flame Scroll, "Flame Shot" with Firaga, three Goblins killed.

## P4: Advance's new monsters (in progress, 2026-12-09)
- SNES ids 384-511 hold Advance's new monsters (docs/gba_map.md): its new
  bosses (boss flag + $80-$D5, as it numbers them) at 384-469, its 25 new
  ordinary monsters (ids 256-280) at 470-494. tools/gba_monsters.py builds
  their stats, items, Control commands, special attacks, AI scripts (its
  format converted: $FC random choices, struct offsets +6; the converter
  reproduces 382 of the SNES's 383 scripts byte for byte, the other shares
  its tail with the next one) and graphics properties at build.
- The monster tables (stats, items, Control, special attacks, short names,
  graphics properties) hold 512 records in bank F0; bank D0 keeps its SNES
  addresses. AI scripts of 384-511 in bank F0 (AIScriptPtr_ext).
- Battle start (MonsterInit_ext): the id's high byte is per slot (the
  boss flag, or BattleHiU's bit for Advance's new ordinary monsters among
  SNES ones); the stats come from each slot's own record (the SNES took
  slot 0's table for all); the SNES's "slot 0 is a boss" tests (preemptive
  and back attacks, attacks that miss bosses) read ULT_BOSS, the formation
  flag; name ids per slot.
- Graphics: Advance's own for its 36 new designs (table 0x130790, sizes
  0x145D40), converted at build to SNES 4bpp tiles with their own stencils
  (small 8 x 8 or large 16 x 16 cells, empty tiles dropped) and 16-colour
  palettes; MonsterGfxProp byte 2 bit 5 points the graphics at bank F2
  (_c1UltGfxBank); palettes and stencils extended in bank F0/F1. The
  Cloister rematches keep their SNES bosses' graphics (as Advance). Neo
  Shinryu and Enuo, which Advance draws its own way (a 1 x 1 dummy in its
  table), show the SNES Shinryu and Neo Exdeath for now (P8 polish).
- Tested: Omega Mk.II, Archeodemon, Grand Aevis and Guardian with
  Advance's art; Medusa (7500 HP, an ordinary monster through BattleHiU)
  beside a Goblin in an ordinary formation (preemptive strike possible);
  Goblins unchanged.
- Next: the formations $200-$245 come with P5 (Advance's new dungeons).
- Tested: Goblins and Wing Raptor load as before; Omega Mk.II (386,
  formation poked) has 65000 HP, its name, casts Barrier Change and
  defeats a level 1 Bartz.
- Harness: WRITES logs each write to an address with the writer's pc.

## P5: new content (in progress, 2026-12-09)
- Formations: Advance's $200-$245 (70) follow the SNES's 512 in BattleProp
  (bank D0's space freed by the moved monster tables; the SNES addresses
  after it unchanged), their monster positions (Advance's table 0x15408C,
  laid out for its screen) after MonsterPos; its new ordinary monsters as
  $D6 + n with BattleHiU's slot bit. The small-text monster name added 256
  when the formation's high byte was 2 (never so in the SNES): skipped.
  Tested: formation $22C (Soul Eater, Skull Eater, Nutkin) through event
  battle 1.
- Maps (P5.2, in progress): Advance's 35 new maps 512-546, generated at
  build by `tools/gba_maps.py` into build/gba. Layers: Advance's own
  compression ported to Python (`tools/gba_lz.py`, the same output as the
  GBA routine run in the emulator on all 380 layers), re-packed as SNES-LZ;
  the layer table has 380 entries in banks F4-F7 (65 new layers, 8 of them
  filling empty SNES slots). Map properties for 547 maps (bank CE);
  exits, event triggers and NPCs as 547-map tables in bank F3 (SNES maps
  unchanged); chests: a u16 first chest per map and 337 chests, chest
  flags by a 16-bit index (chests 256-336 in $09F4-$09FD, never used by
  the SNES); random battles: Advance's groups 256-283, per-map groups and
  rates (moved to F3, bank D0's other addresses unchanged); map titles
  164-197 (Sealed Temple ... Lethe Court).
- Not yet (P5.3): event triggers pointing past the SNES's 704 event
  conditions are left out and NPC scripts past the SNES's 928 become
  script $7F (Advance's own for decorative objects), until Advance's event
  conditions, NPC scripts and events are translated.
- Tested (harness, from the meteor site): map 512 loads with its colours
  and the player at the given spot; its door leads to 513 and back; chest
  256 on map 515 gives an Ether and sets $09F4 bit 0. Maps 525, 529, 533,
  536, 541 and 543 load (layers, NPCs, the placeholder-slot layers 118-119
  and the last layers 379-380).
- Fixed (P3b regression): the party ability check of Lure / Read Ahead
  looped forever (8-bit sum over 4 x $50 bytes), so the first random
  battle check on the world map or in a dungeon hung the game; it also
  left X with a stray high byte. The opening now reaches the meteor site
  again. Harness: MAPHOOK loads another map at the first map load after a
  frame.
- Also tested: a random battle on map 513 (event flag $1FF, which keeps
  battles off this early, cleared): Red Dragon and Yellow Dragon, one of
  Advance's new formations, on the temple background; an NPC of map 525
  with the stand-in script does nothing when spoken to; chest 254 (map
  513) gives Buckshot and sets $09F3 bit 6. The treasure percentage (small
  text code $10) counts the 337 chests in 16 bits (not yet seen on screen).
- Events (P5.3, in progress): `tools/gba_events.py` translates Advance's
  event language to the SNES's at build. Advance's tables: event id ->
  script index + 1 (0x142C58; ids keep the SNES's, 1940-2200 are new),
  scripts (0x3C08D8/0x3C2B58), command lengths (0x144B70). The command
  mapping was worked out by translating Advance's versions of the SNES
  events back: 1696 of 1940 come out identical to the SNES (the others are
  events Advance changed). Events 0-2200 (bank F8), conditions 0-815
  (bank F3), NPC scripts 0-1151 (bank CE); 140 new dialogue entries (2160+,
  Advance's texts, `tools/gba_dlg_import.py`).
- Advance-only parts as Ultimate commands: a third flag bank $02xx (flags
  0-63 at $0A0C-$0A13, never used by the SNES): commands $DE/$DF set/clear,
  conditions $F4/$F3 in event triggers and NPC scripts; $EC n skip (Dark
  Arts fortune teller: Advance's $FB); a yes/no question that runs an event
  (Advance's $73) as $F0 + $CD + $FF; tile blocks taller than 16 rows split;
  job grants $18-$1B mapped to Ultimate's jobs 25, 24, 23, 22. Left out:
  one $F2 condition test (condition 742).
- Tested: the opening reaches the meteor site with the moved event table;
  on map 521 a floor trigger runs event 2140 (fade, warp to map 522); on map
  543 the crystal shard NPC runs event 1951: "Resting within the shard, a
  warrior's spirit...", "Cannoneer" (new dialogue 2160), job 24 available
  (save block + 1 bit 7) and flag $0200 set.
- Access (P5.4, started): SNES maps take Advance's records where Advance
  changed them: event triggers on world map 4, Gohn (206) and the Sealed
  Castle 1st floor (319); NPCs on maps 42, 149, 189, 266, 306, 319 and 343
  (the ammunition merchant, event 2124, in three inns; an earthquake rumour
  in the Sealed Castle); Advance's changed conditions 90 and 688. Advance's
  hidden objects with empty scripts (about 30 maps) are left out. New Game
  clears $09F4-$0A13 (chests 256-336, flags $02xx).
- NPC switches at New Game: Advance's table (switches 936-1023 are its new
  NPCs; the ammunition merchant's, 962, starts off and an event turns it
  on). Tested: the merchant's script on an NPC of map 543 with switch 962
  on: Advance's line, yes/no, the shop opens.
- The field's yes/no window is in English ("Yes"/"No" drawn from Advance's
  dialogue font into the window tiles at build, `tools/gba_yesno.py`).
- Seen: Advance's lines are wider than the SNES box (208 px); where one
  wraps, Advance's own line break follows and leaves a short line ("...
  looking to / buy / ammunition"). For the dialogue polish (P8).
- Tested: flags $0200-$0202 poked on, the floor trigger at (36,15) of map
  543 (conditions $F3 12, $F4 00-02) runs its event (the party is moved);
  without them it does not.
- Not yet tested: the Dark Arts fortune teller; reaching the new areas
  through Advance's own story events from a real save.

## P5b: battle backgrounds (in progress, 2026-12-09)
- `tools/gba_battle_bg.py` reduces Advance's repainted backgrounds (34, the
  SNES's order) to what the SNES battle screen gives a background: BG
  palettes 1 and 2 (monsters use 4-7, one per monster type; 3 is the
  target flash; 0 the text) and 208 tiles: VRAM $0800-$0FFF and rows 0-19
  of BG2's two unused lower tilemap screens ($1800-$1A7F, $1C00-$1E7F;
  from about row 22 they are shown under the battle field, where the menu
  windows' top edge is, $1F80-$1FFF). Two palettes of 15 colours (k-means,
  each tile to the palette that fits it), tiles reduced by k-medoids with
  the four flips; rows 17-19 repeat row 16. Records in banks FA-FE.
- The loader (`BattleBGU_ext`, bank E0) writes the tilemap words into the
  SNES's buffer, palettes 1-2, the tiles to VRAM, and tiles 0-63 into the
  buffer the 8-tiles-a-frame transfer copies to $0800; then the SNES's own
  back-attack mirroring and tilemap upload run.
- Kept as SNES art for now: backgrounds with tile or palette animation (4,
  7, 11, 18, 20, 22, 23, 26) and Neo Exdeath's (31).
- Tested: random battles on backgrounds 0, 8, 12 and 27 (grassland,
  temple, castle, ruins): whole pictures, the menu windows' edges intact.
  An earlier try (BG2 tilemap made 64 x 32) hid the windows' top edge.
- FF4 Ultimate did the same reduction (its G4: 160 tiles, two palettes);
  this one adds flips and real-tile medoids.

## P5c: battle menus with full names (done, 2026-12-09)
- `src/btlgfx/vwf_battle.asm` (bank E0, btl_ex): every battle window
  transfer goes through a shadow of the whole BG3 tilemap in bank $7F
  (the cells as sent, $7F0000, and converted, $7F2000). Runs of letters
  are drawn in the field menus' GBA font with their full names (the same
  VwfLongTbl) where they fit the run's cells and the blanks after it (a
  name may use the blank before a count, keeping 3 pixels free). The pool
  is the 8x8 font's 104 letter codes $60-$CA; runs are cached by text, so
  the same name anywhere shares its tiles.
- Hooks (Ultimate only): `_c14622` (transfer request), `_c14a68` (the
  battle nmi's sender), the two list scroll lines (`inc $cd74`), the first
  draw of the main window in `_c13cff`, the reset before the battle's font
  loads, `_c137ef` (every frame).
- The battle nmi reaches its sender late (lines 239-255), so it sends only
  what fits the rest of vblank (counted from the scanline): new tiles first
  (one dma), then rows; what does not fit waits.
- Conversion runs on the main thread: the nmi's own requests (menus) are
  queued, and the nmi sends nothing while the main thread converts, so the
  battle nmi never runs late (0 skipped frames in a 1100-frame item test,
  as before; holding the nmi off cost 130). Cells that change between
  non-letters (HP digits, the ATB gauge) go straight to the converted rows.
- Pool short: runs no converted row shows are freed; then rows off screen
  (from the BG3 scroll HDMA table) are dropped, sent with their text blank,
  and drawn again when they show (the item list and the main window).
- Tested (forced event battles from the meteor state, inventory and spell
  lists poked): monster names (Ice Commander, Flying Killer, Sergeant, Cur
  Nakk 3, Manticore), commands (Attack, Items, Black, White), the item list
  with 23 items scrolled down and closed (Phoenix Down, Maiden's Kiss,
  Ancient Sword; the greyed Turtle Shell keeps its colour), a three-column
  spell list (Blizzara, Thundara). `make check` matches.
- The BG2 labels (8x8, copied at battle start: "Def." and "Row" of the
  row/defend window, "Uses MP" of the spell list's MP box) were still in
  the old English encoding ("G- o MP"); now made in the FF5U encoding at
  build (`BtlLabelTiles`, tools/gba_names.py), without the Japanese
  dakuten marks above "Def." and "Row". Tested in battle.
- Seen, older than this: spell lists stay empty from this save unless the
  battle lists are poked (the save has no spells).
- RAM: bank $7F $0000-$3FFF is also written by the ending's credits
  (`_c1ebe9`, `_c1906f`), which reuse the battle engine; not in battles.
  To check with the ending (P8).
- Also checked: Mix (two-item list, second cursor), the row/defend
  window, target selection, closing the item list (blank text for a frame
  at most, never wrong letters). Old/new comparison against 026b53c.

## P5b: the animated backgrounds (2026-12-09)
- Advance's battle backgrounds do not animate: its loader (0x08083928,
  the table at 0x081305F8) sets up no tile or palette animation; its one
  per-frame task mirrors the tilemap for back attacks; background 31 (Neo
  Exdeath) is a 32 x 32 special case. So the backgrounds the SNES animates
  are converted as well (beach 4, water 7, 23, torch halls 11, 20, 26,
  machinery 22), and with Advance's art loaded the SNES's tile and palette
  animation is off (`BattleBGUAnim_ext`, `BattleBGUAnim0_ext`; bank C1 has
  3 bytes left).
- Kept as SNES art: the airship deck (18; its fine lines do not survive
  208 tiles, and the SNES's own is close to Advance's and animated) and
  Neo Exdeath's (31). 32 of 34 now Advance's.
- Tested: a forced battle on each of the seven, the picture whole and
  still after 120 frames; the deck (18) unchanged and animated.

## P5.4: access to the new areas (in progress, 2026-12-09)
- Advance's way in, from its data: flags $0217 and $0218 (set by two
  moogle events, 1547/1548, "Kupo! Kupo! ... Are you thanking us?") arm
  two triggers. Tested with the flags poked:
  - Sealed Castle 1F (map 319) at (13,12), just inside the door: event
    2065, "I heard there was an earthquake down south! ..." (sets $021D).
  - Sea floor (world map 4) at (161,243), in the submarine (vehicle set):
    event 2063 plays: the submarine, "Geh--some incredible force is coming
    up from the sea floor!", the sea floor with the new shape, a red alarm,
    "Urg... It's like time and space are being twisted! It's sucking us
    in!", "You've finally arrived...", "Come on, let's check it out."; it
    ends in map 343, as Advance's script does (sets $021C).
- Into the Sealed Temple (map 512): event 1956, from the yes/no of NPC
  script 119 in Zok's House (map 39, the man whose wife saw a dragon) or
  script 938 on map 518. Not yet run: the NPC wanders and the harness
  cannot face it reliably.
- Dark Arts fortune tellers ($EC): Quelb's werewolves (map 281, scripts
  686-690, events 2099-2105) and the throne room of map 300 (script 605,
  event 2198); hidden until their NPC switches (switch = script number,
  low bit first, $0A54) are on. Shown with the switches poked; not yet
  spoken to (they wander too).
- NPC records (7 bytes): script (14 bits), graphic, x, y (low 6 bits),
  movement, palette/flags. (An earlier note here read x and y from bytes
  2-3.)
- Fixed on the way: map titles showed the previous page's letters after
  the title (padded with blanks now).
- From a real save (the user's SNES saves, 2005 English patch; side
  quests slot 4, World 3 at North Mountain): an old SNES .srm loads in
  Ultimate. Map 343 (13,12), condition 90 (Advance's), with $021B set by
  the sea floor event: event 2060 loads Lethe Court - Docks (map 542) and
  the party walks on into map 543. With Advance's moogle flags poked
  (the SNES save never ran Advance's versions of events 1547/1548), the
  whole way in works: Kuzar Castle trigger, sea floor, map 343's door.
- Correction: the Quelb werewolves and Zok's script read GBA text ids
  after $F0 (2099-2101 are texts there, not the Dark Arts events). The
  fortune teller's events are called from Advance's new NPC scripts
  934-936 (new maps); not yet tested.
- Seen with old saves: names come out garbled (the 2005 patch's letter
  codes, not FF5U's); on the load screen, job names (4 slots) were seen
  as "e" once, not reproduced. Harness: MAPHOOK now also sets the live
  position ($0AD8/$0AD9).
- Old SNES saves (P5.4, 2026-12-09): the Ultimate block after each slot
  is all $FF in them (the SNES game never wrote there), which read as
  every Dark Art learned and wrong levels for jobs 22-25. LoadSram_ext now
  clears an all-$FF block (as New Game) and converts the five names
  ($0990) from the 2005 English patch's letters to FF5U codes
  (`OldNameU`, tools/gba_names.py). Tested with the side-quests save:
  Butz, Lenna, Cara, Faris in the menu; block zero.
- Fortune teller: Advance's NPC script 959 in the Crystal Room (map 543,
  39,7), event 2095 -> the $FB chain (events 2096-2105). From the real
  save with $021A poked: "Beings filled with the power of darkness...".
  (Seen with the cleared block bug: "you have already obtained all their
  powers".)
- The menus showed a glyph instead of the job name: the Float status icon
  ($051A bit 3 in that save; the SNES draws status icons $3A-$41 there).
  Correct. Those codes are also in the field menus' VWF pool (used only
  after its first 128 tiles); taking them out broke the Rare list (pool
  tiles written past a run, not understood), so it was reverted. Open.
- $F2 (condition 742, map 543 at 39,4): decides between event 2057 (the
  Sealed Temple's hordes beaten: "you may pass to the Cloister of the
  Dead", sets $021A) and 2058 (clears $0220: fight again, "in one fell
  swoop"). Its meaning is not decoded; without it the success branch is
  always taken. Left for P8.
- Harness: a run that LOADs a state writes that state's battery RAM to
  Saves/<rom>.srm on exit; copy a real save back before loading it.
- Menus, leftover Japanese strings (Ultimate builds without LANG_EN, so
  any `.if LANG_EN` data with no ULTIMATE branch is the Japanese one):
  the job level label "Lv" (was L + the Japanese small v $35) and the key
  item names of the Rare list (were Japanese kana): now Advance's (GBA
  texts 5550 + slot; 8 cells, full names where they fit). Tested with the
  side-quests save: Galuf's Bangle, Pendant x2, Whisperweed, Sealed Tome,
  World Map ("Guardian Branch" stays "GrdnBrnc": 8 cells). Only other such
  string: _c0f7a8 ("anything", kana, at the optimize/equip screen).
- Job screen crash with old saves (2026-12-09, local PC): choosing Job in
  the field menu went to a black screen with the CPU at $00:0002. Cause:
  the menu-state tables `_c0e6af` and `_c0e6e8` (cursor id, handler) were
  raw bytes holding the Japanese ROM's bank C2 addresses; the Ultimate menu
  code has moved, so the handler for cursor id 3 ($A918) landed mid-code
  and ran a BRK. Both tables are now `.byte id` + `.addr label`, with
  labels added at the five unlabeled targets (_c2a8c1, _c2a8d3, _c2a918,
  _c2afb2, _c2b063). `make check` still C1BC267D. Tested with the
  side-quests save (slot 4): Job -> Butz shows the 26-job grid. A scan of
  every source `.byte` table for raw bank C2 code addresses found no
  other such table (the hits left are plain data).
- Config screen layout (2026-12-09): "Command Settings" ran into
  "Standard" and "Unequip" ran past the window. Ultimate only (`.if
  ULTIMATE` in the tilemap script _c3b66e): the battle sub-labels Speed,
  Messages, Command Settings and Gauge start at tile 4 (in line with Battle
  Mode); Command Settings and Gauge put their options at columns 11/18
  (tools/gba_menu_text.py), so they stay under Active/Wait; Reequip's "All"
  and "Unequip" move one tile left (tiles 21/24). The cursor hand stays at
  x $68 (the selected option is shown by its colour), so no cursor data
  changed. Tested with the side-quests save: every row fits; Reequip set to
  Unequip highlights it. Advance's own Config layout is still P6.
- "Any" (_c0f7a8) seen on the Job screen (Freelancer). It came out as
  "Can EquAny": the label (GBA "Can Equip:") has only 4 tiles before the
  item field (the Japanese 「そうび：」), so it is now "Equip" (own wording;
  "Equip:" put its colon into the field). Checked for all 26 jobs: the
  icons or "Any" follow "Equip" cleanly. Seen on the way: job names cut at
  7 cells on that line ("Summone", "Red Mag"); not changed.
- Menu VWF pool and the status icons (2026-12-09): the real cause of the
  Rare list breaking was not the icons. The menu nmi (VwfSendQueue) used
  the drawing code's scratch words V_TMP/V_TMP2; an nmi inside WriteCells'
  copy loop changed its count, so the loop ran on and filled the rest of
  the row and the rows after it with every pool tile up to the end of the
  pool (seen as 8x8 font letters and status icons after "World Map" in the
  Rare list; it depends on where the nmi lands, so some runs were clean).
  The nmi now keeps its budget and segment size on the stack. With that,
  the status icons $3A-$41 are out of the pool again (286 -> 278 tiles).
  Tested with the side-quests save: the Rare list opened at ten different
  frames (the old build broke at 2050): no stray tile; main menu (Float
  icon in place of the job), Items, Rare, Job unchanged.
- Status screen: the Japanese table bug above crashed it too (pc $000002
  before ff77a6f/f25472b); now it opens but its windows are garbled. Open.
- Status screen (2026-12-09): garbled (labels as other words, black
  boxes). The menu VWF gave it the name-entry pool of 128 tiles: VwfInit
  compared the menu state $43 with 5, the name-change *command*; the state
  that command shows is $0D, and 5 is the Status screen. With 128 tiles the
  screen ran short, the sweep found nothing to free and the pool started
  over under labels still on screen. MENU_NAME is now $0D. Also the
  captured monster's name (_c2c9bf area) read the raw D0/5C00 table; in
  Ultimate MonsterName is elsewhere (monster_name_ult_ex): now the label.
  Tested with the side-quests save: every label in place, "Stingray" under
  Captured Monsters. Still Japanese layout: "Learned" touches "Ability",
  the colon of "Current EXP:" sits at the end of the row (P6 layout). The
  other raw D1 addresses in the menu (_c2a247: item and spell names) still
  match: those tables did not move.
- Battle windows with a real save (2026-12-09, side-quests save, world
  map, event battle 1 forced: FORCEBATTLE 20:01:C000AD:C0BE00, Butz's
  commands poked at $0516-$0519):
  - Two-column lists (Condemn, Predict): a run joined words over any single
    blank, so the two names of a row (8-9 cells, one blank, the next column)
    were one run; past 16 cells the rest stayed apart ("Rejuvntn Recupe
    rtn"). A blank now joins only when both words fit BV_JOIN (9) cells,
    and a digit between letters is part of the run ("Levl5Deth": the full
    "Level 5 Death" then fits). Now: Rejuvenation / Recuperation,
    Brimstone / Black Frost, First / Second / Third Rank, Level 5 Death.
  - Dark Arts with none learned showed "Third Rank" in every slot: an
    unlearned slot is $FF, now also Predict's attack $FF. The two-column
    list blanks $FF except in Predict's list (SpellListEntry_ext, btl_ex:
    bank C1 has no room). Also covers unlearned Blue Magic.
  - Command names: battle read BattleCmdName (96 entries), so Combine
    ($60) showed "Lenna" and Bladeblitz/Finisher ($61/$62) nothing; the
    battle now reads the menus' CmdNameEx ($00-$62, bank D1).
  - Seen fine: Catch shows Release when a monster is held, Mimic, Mix,
    Blue. Not judged: Combine's item list all greyed (no GBA capture);
    the monster window shows "WingR" while the command window is open.
- Load screen names of old saves (2026-12-09): the slot list (_f4ef) and
  "Start with this data?" (_ae6f) drew the names straight from the SNES
  save, in the 2005 English patch's letters. OldPreviewName_ext (the slot
  list: direct page $f0-$f5) and OldConfirmNames_ext (the five names at
  $0990 after the slot copy) convert them with OldNameU when the slot's
  Ultimate block is all $FF, the same test OldSave uses on loading; slots
  saved by Ultimate are untouched. The working copy only: the SRAM keeps
  the old letters until the game is saved. Tested with the side-quests
  save: all four slots read "Butz", and Butz, Lenna, Cara, Faris in the
  confirm window.
- $F2 condition (2026-12-09, partly decoded; Advance code 0x0AB820, the
  condition reader, and 0x0B1330, the same switch for NPC scripts; jump
  table at 0x0AB884, entries $F2-$FF):
  - $F2 takes two operand bytes, u16 = b1 | b2 << 8. It tests one bit of
    a bit array in the save data (the structure at [reader arg + 8], the
    one $F7 uses for the facing byte at +0x7F9): bit (b1 & 7) of byte
    (b1 >> 3), in the array at +0x622 when b2 bit 0 is set (0x100 in the
    u16), else at +0x4C0. True: the condition goes on; false: the next
    condition. It is not one of the $02xx flags ($F3/$F4 use the flag
    structure at +0x318) and not in the SNES layout.
  - Condition 742 (map 543, the Sealed Temple door), four alternatives in
    order: (1) $F7 0, $F4 $1A, $F3 $15, $F6 -> event 2147; (2) the same
    with $F4 $15 -> 2061; (3) $F3 $1A, $F4 $20, $F4 $13, F2 0x81F3 (bank
    +0x622, bit 243) -> 2057 (success, sets $021A); (4) the same without
    the F2 test -> 2058 (clears $0220: fight again). With $F2 dropped by
    gba_events.py, (3) always wins. ($F4 = flag set, $F3 = flag clear.)
  - Not found: what writes bit 243 of that array (no event script uses
    0xF3/0x1F3 as an operand of a flag command; the +0x622 array is also
    read by code at 0x0F2A30 with small per-character indexes), so the
    Sealed Temple door cannot yet be told to require the hordes. Next
    step: a GBA run to the Sealed Temple with a watch on [P + 0x640]
    bit 3 (P = the pointer at [reader arg + 8]); the harness boots the
    GBA game but the exec trace of the reader never fired in a 20,000
    frame New Game run (it is not reached in the prologue).
- Ending credits (2026-12-09): the ending's character scenes are event
  battle 81 (group $01B1, event command $E8; forced from the world map with
  FORCEBATTLE 20:51:<FieldLoop>:<_c0bde6>). The battle VWF's bank $7F
  area is not a problem there: no battle text window is drawn, the row
  states ($7F5300) stay zero, and the scene ran to the end with no stray
  tiles. Two Ultimate defects found and fixed: (1) the background was
  garbled (Advance's battle background art does not fit the credits'
  tile layout): battles $01B1 now keep the SNES background
  (BattleBGU_ext / BattleBGUAnim_ext return "none"); (2) the "learned
  abilities" label (_d0dbd4) was Japanese kana (only LANG_EN had an
  English branch), shown as "+J..Z&C": now "Learned:" in FF5U codes
  (build/gba/credits_label.inc, tools/gba_names.py). Left: the ability
  names of that scene are the short 8x8 names ("Summnl_B", "Equpbows");
  the Japanese build's scene was compared frame by frame.

- P7 (2026-12-09): see docs/movies.md. Opening checked at power-on; ending forced from the world map (event 1749): the movie plays for its 163 s and the game resumes into the original credits scenes (staff roll shown twice). Audio and a real MSU-1 emulator not checked here (harness).

## P8: regression (2026-12-09, local PC)

Done:
- `make check`: the Japanese build matches C1BC267D after every change of
  this session (run before each commit).
- Data tables against both ROMs: `build/gba/tables_report.txt` (76 records
  from Advance) lists only the intended differences: Advance's monster,
  weapon, armor, item and attack changes (new entries 111-120, 242-244...).
  No unexpected record.
- Event sweep: `build/gba/events_report.txt`: 2201 events, 816 conditions,
  1152 NPC scripts, 140 new dialogue lines; one command dropped (the $F2
  test of condition 742, see above), nothing else unknown.
- Raw bank C2 addresses: no table in the source still holds a Japanese
  code address (the scan that found the Job screen crash).
- New Game (no save): the title, the prologue, the world map on Boko, the
  meteor area and the first forced battle (Wing Raptor on the ship) run
  with the movies absent (`test/make_states.sh`).
- Old SNES save (side quests, slot 4): the load list, the confirm window,
  the field menu (Job, Config, Status, Items, Rare), a forced battle with
  every new command, and the ending's character scenes.
- Movies: the opening at power-on and the ending at event 1749 (video
  only; no audio in the harness).

Not done:
- A map-by-map load sweep: poking the map index from the harness does not
  load a new map unattended (the poke only works while walking); it needs a
  proper warp helper.
- The full play-through (the user's).
- Known open items: the $F2 meaning (the Sealed Temple door skips the
  hordes), Advance's own Config layout and field-menu layouts (P6 extras),
  the audio of the movies, the real-hardware behaviour of MSU-1.

- P8 map sweep (2026-12-09): all 542 maps (5-546) loaded one by one from
  the same New Game state with a warp helper in the harness (write the
  map to $0AD4/$0AD6, the position to $0AD8/$0AD9/$1088/$1089 and call
  LoadMapNoFade from the field loop top; the position is a destination of
  an entrance trigger leading to the map, (8,8) for the 69 maps no
  entrance leads to). 100 frames after the load, one screenshot a map:
  - no crash: the CPU never ended in a BRK loop or stopped;
  - 22 maps came back to the world map (the (8,8) fallback of maps without
    an entrance: 41, 42, 105, 117, 122, 212, 232, 253, 254, 293, 297, 312,
    325, 356, 364, 464, 465, 505-509) and show the ocean;
  - the dark pictures at 100 frames were fades (46 maps; all but 13, 14,
    371 and 526 show a map after 400 frames). Maps 13, 14, 371 and 526 stay
    black (event-only rooms probably: not looked at in the SNES either).
  Not judged by this sweep: dialogue, NPCs, events, music. The sweep
  scripts are test/map_sweep.lua and test/map_positions.py (test/README.md).

- P8 dialogue sweep (2026-12-09, test/dialogue_sweep.py, static): all 2,300
  imported dialogue entries parse to their end; every code is a control
  code or a glyph of the dialogue font (nothing outside the FF5U charmap
  except the em dash $C7); no line over 208 px or 59 bytes. Entries with
  the same pointer (9-12 and 13; 180 and 181, whose Advance text 267 is
  empty and whose Japanese text is the same "Kweh!") share one text on
  purpose. Not covered: how the lines look in the box (wrapping,
  portraits), and the battle, menu and map-title text, which their own
  importers build.

## P6: dash and Auto-Dash (2026-12-09)

- Dash on field maps (not the world map), as FF3 Ultimate's
  (ex/dash_ex.asm there): B held, or the new Config option Auto-Dash,
  doubles the walking speed; with Auto-Dash on, holding B walks (FF3
  Ultimate's choice; on the GBA B keeps dashing). The Thief's Sprint
  (passive bit $08 at $0520 + character) doubles it again while dashing,
  as FF3 Ultimate's Sprint Shoes stack with its dash (the guide: Sprint
  stacks with B dashing and Auto-Dash on the GBA). A speed forced by an
  event ($0AFA, e.g. the Karnak escape) wins, as in the SNES. Speed taken
  once per tile; capped at 16 (the SNES's fastest). `UltDash`,
  field-main.asm.
- Config: the Sound row (Stereo/Mono) is now "Auto-Dash Off / On" (Advance
  has no sound option); the bit is the SNES's mono bit ($0973 bit 1) and
  the sound always stays stereo. An old save set to Mono starts with
  Auto-Dash on.
- Tested on map 32 (forest path), from the side-quests save, holding up:
  walk 16 frames a tile; B or Auto-Dash 8; with Sprint (Lenna has it in
  that save) 4; Auto-Dash + B 16. The Config row switches $0973 bit 1.
- test/map_sweep.lua: SAVEAS saves a state after warping to one map.

## P6: Config rows as Advance (2026-12-09)

- Advance's Config screen captured from the GBA ROM (the harness can save
  GBA states now; Start opens its menu): rows Battle Mode (Wait/Active),
  Battle Speed, Battle Message, Command Settings, ATB Gauge, Reequip
  (Optimize/Unequip all), Cursor Position, Auto-dash (On/Off), Window Color
  (R G B values), Bestiary; a top bar with the row's name and a bottom
  window with the row's help line (GBA texts 3122-3148) and "A Select / B
  Cancel". Reference: ~/ff5-ref/gba_config.png (+ .mss, local).
- Done now, in the SNES window: the rows in Advance's order and with its
  names (Battle Speed, Battle Message, ATB Gauge, Reequip "Optimize /
  Unequip All", Auto-Dash "Off / On"); Sound, Controller and Single/
  Multiple gone (the cursor skips their place); no Fast/Slow labels. The
  6th and 8th rows swap their option bits (_c0f0a5): Reequip stays $0973
  bit 0, Auto-Dash bit 1. The highlight widths are the English build's
  (whole option names light up). Tested: every row reachable, Reequip and
  Auto-Dash set $0973 = 03.
- Left for the GBA menu look: single-spaced rows, the top bar and the help
  window, Wait before Active, the compact window colour, the Bestiary row.

- Window Color moved up two rows into the Controller rows' place (label,
  R/G/B, their gauges _c0f0bd and cursor stops); the window's uneven row
  heights leave B 4 px lower than the R-G step (fixed by the single-spaced
  GBA layout later). Sliders tested.

- Config rows evenly spaced: the screen's v-scroll table (_c3b93e; each run
  of lines scrolls the bg 4 lines further) now has a run boundary in every
  row gap, so all 11 rows (Battle Mode to B) are 12 px apart; cursor stops
  34 + 12 x row. Tested: every row, the cursor on each.

## P6: Bestiary, part 1: data, storage, counting (2026-12-09)

- Advance's bestiary table found (ROM 0x12EB94, read by its list builder
  0x070390): 323 entries of 8 bytes (u16 monster id; flags bit 15 = a
  group, its ids in 0x12F5CC); its "Monsters slain" % is slain x 100 / 323
  (0x0705A0). tools/gba_bestiary.py writes BestMonEntry (the entry of
  each of Ultimate's 512 monster ids; 411 monsters in the 323 entries) and
  BestEntryMon (each entry's first monster) to build/gba/bestiary_u.inc.
  Advance's ids map to Ultimate's as tools/gba_monsters.py: 0-255 same,
  256-280 -> 470+, boss records 512+k -> 256+k (SNES) / 384+k-$80.
- Extended save block, as FF3 Ultimate's: SRAM 16 KB (header $04); live
  block $31:6000 (1 KB), a copy per slot at $31:6400 + slot x $400, copied
  in SaveSram_ext / LoadSram_ext; magic word $3555 at +0 (a slot without
  it, e.g. an SNES save, loads an empty block); New Game clears it. Kills:
  u16 per entry at +$40 (323), at most 9999; achievements planned at +$10.
- Counting: KillCharacter (battle-main.asm, the Ultimate block that also
  records the killer) calls BestKill_ext with the monster's id.
- Tested (side-quests save): the forced Wing Raptor battle won -> entry
  243 = 1; a count poked to 5, saved to slot 1 from the menu, reboot, slot
  1 loads 5; slot 4 (the old SNES save) loads 0; the .srm is 16 KB.
- Seen on the way: the Save screen's overwrite question is cut ("Are you
  certain you want to overw"): to fix (GBA text too long for the window).

## P6: Bestiary, part 2: screens (2026-12-09)

- Config's last row is Bestiary (the hidden controller row, cursor id 9,
  under B; its option fixed to one value so left/right change nothing);
  A opens ex/bestiary.asm, which runs its own loop on the menu's nmi
  through four calls in the menu bank (BestWaitC2, BestTfrC2, BestOamC2,
  BestReturnC2: leaving fades out as leaving a screen, then Config again).
- In the Config window (rows 12 px apart): the list ("Monsters slain n%",
  9 entries a page: number, name or "? ? ?", kills; up/down with the hand,
  left/right and L/R turn pages; A an entry with kills); the detail as
  Advance's three pages (stats, Gil/EXP, Steal and Drops / elemental
  immune, weak, absorbs / type and status immunity; A next page, L/R or
  the d-pad the previous / next slain entry, B the list). Labels, element,
  type and status names are Advance's (GBA texts 4511-4564, FF5U encoded
  by tools/gba_bestiary.py). An entry shows its first monster.
- Tested (side-quests save, kills poked: Goblin 3, Steel Bat 1, Killer Bee
  7): the list; Goblin's three pages equal Advance's (LV 6, HP 16, MP 3,
  Strength 5, Magic Defense 5, Gil 20, EXP 10, Steal Potion, Drops Leather
  Cap; no elements; type none; immunity Death); page 2 of the list; B back
  to Config, B to the main menu.
- Not yet as Advance: its windows and the monster picture on its battle
  background (the GBA menu look), the list's stars, the cursor back on the
  Bestiary row after leaving.

## P6: Achievements (2026-12-09)

- The old Steam FINAL FANTASY V's list (app 382890, 2015, not the Pixel
  Remaster), less its store achievement: 95, the master achievement first.
  Names and descriptions come from the untracked
  `assets/achievements/achievements.txt` (tools/gen_achievements.py; without
  it the build shows "Achievement n"). Code: ex/achieve.asm.
- Main menu: Advance's Quicksave place, between Config and Save. To fit nine
  rows at 16 px, Job and Ability join the command column (rows 3-19, the
  rows the menu's scroll table shows whole) and the column is one tile
  wider ("Achievements" is 56 px); new script and cursor table in bank C3
  (MainMenuScriptU, MainCursorU; Achievements is cursor entry 16).
- The list: the Config screen's window with a wider title window
  ("Achievements n/95"), nine a page (number, name, grey until unlocked),
  the selected one's description below; up/down, left/right and L/R, B back
  to the main menu. Its text is drawn in the proportional font throughout
  (vwf_menu.asm V_PROSE: digits and marks as letters).
- Kept per save file in the extended block ($10: 95 bits). The field checks
  one achievement a frame (all in about 1.6 s), the list all of them when it
  opens; nothing is shown when one unlocks.
- The checks (achieve.asm AchTbl, from the SNES event scripts and Advance's):
  story points by event flags (pirate ship 21, Faris 32, Hiryu 36, Sarisa 43,
  Cid 45, Gilgamesh 69 and 331, airship 74, Galuf's world 85, moogle 93,
  Kelger 100, Exdeath 121, Ghido 336, Necrophobe 376, pianos 391, the Rift's
  servants 370-373/375/377, the Cloister's last stage 522; the submarine:
  15 set and 193 clear), crystals by their jobs, Krile in the party, the
  dwarves' map 317, levels (Krile counts as Galuf), gil, monsters defeated
  and bestiary entries (the Bestiary's kills, counted from this build on),
  job mastery (all four at the job's last level, the four Advance jobs
  included), chests (270 of the 336 flags: 80%, as FF3 Ultimate), Shinryu,
  Omega and Neo Exdeath by their kills. Remembered once seen: the four
  tablets (the game clears their flags when the weapons are unsealed; all
  twelve weapons also count) and the twelve legendary weapons (inventory or
  in hand). From the battle: Enuo, Omega Mk.II, Neo Shinryu killed; Neo
  Exdeath killed with no one dead; an escape from Exdeath's last battles.
- Tested (side-quests save): the main menu row and cursor; the list, its
  pages, up/down/L, B back to the main menu; 33/95 unlocked from the save
  and right (kill-based ones locked; levels, crystals, story points up to
  the third world, pianos, Mime, the twelve weapons and with them the
  tablets); kills poked (33 entries x 4): achievements 4 and 11 (100 monsters,
  32 entries) unlock from the field alone (block dumped before opening the
  menu); a battle won (Magissa) with the kill hook: counted, no crash.
- Not tested: an escape from the final battle and the three superbosses
  (no state there yet); the endgame ones are kept in the live block and
  reach the save file once the cleared-game save exists (P6 to do).

## Main menu spacing (2026-12-09)

- The user found Ability and Item oddly spaced: the menu skipped 4 lines
  between them (12 px instead of 16). The main menu now has its own scroll
  table (MainMenuScrollU: the skip below Save, the window border still
  shown), the cursor rows follow, and Job to Save are one window (a line
  between Ability and Item could only touch Ability). The character panel
  is on another layer: unchanged (checked pixel for pixel).
- The Play time and Gil windows are one tile wider too, so the three
  right edges line up (user: the bottom right corner was not aligned); Gil
  moved one tile right, by the edge as before.
- User: no border below Save, only the time and gil windows; time and
  gil lined up on the left too. The command window now reaches the time
  window (whose top border closes it); the gil window starts at tile 23 as
  the time window, its amount one column right ($66f0), and the panel mask
  (_c3ac86, the panel hidden right of x 175 on the gil lines) moved to 183.

## P6: the cleared game's save (2026-12-09)

- Advance: after "The End" a button leaves it and asks "Save cleared game
  data?"; the file then shows a white star (Djibriel's guide, Load Game).
  Advance does not change the SNES ending events (translated and compared:
  1749 is the same), so its prompt is native code, and what its file holds
  could not be read from a running game (no state at the end).
- Ultimate (ex/clear_save.asm): when the last battle begins (event battle
  58, only event 1924: Exdeath) the save data ($0500-$0bff) is kept in
  SRAM ($31:7400). On "The End" (btlgfx _c1f475, its frame routine) a
  button fades out and the menu's save screen opens (menu command 0, the
  save screen in place of the main menu: hook in _c2a06b); the file saved
  holds the kept data (it loads just before the last battle) and the
  extended block as it is at the end (endgame achievements, last kills)
  with the cleared flag. B leaves for the title screen (Reset, the sound
  chip kept running as a game over does). Cleared files show a star (the
  8x8 font's '*') after the leader's name in the load and save screens.
- Space: bank C1 had 2 bytes; _c1f475's long branch to the next line
  became a short one (3 bytes) for the 4-byte call. Bank C2: 4 bytes.
- Tested (side-quests save; test/probe.lua FORCECALL, a new long-call
  option): the kept data taken by the battle hook's routine; The End's
  check called each frame: A fades out, then the save screen; saving to
  file 4 (the overwrite question, Yes), the save screen again with the
  star on file 4, B: the title screen, the load screen with the star, the
  file loads; the flag in file 4's block (dumped: $3555, flags 01).
- Not tested: the real ending (no state there): the battle's nmi may set
  the brightness itself during the fade; the file loading at the last
  battle's place.

## Old saves: Bartz and Krile (2026-12-09)

- User: the English names are Bartz and Krile. Saves of the 2005 English
  patch keep its defaults, Butz and Cara; a name that is exactly one of
  them becomes Advance's (ex-main.asm RenameOld) in the load screen, on
  loading and in the start question. Tested (side-quests save): Bartz and
  Krile in the load screen, the question and the main menu.

## P6: Music Player (2026-12-09)

- Advance has it in the title screen's Extra (Djibriel's guide); the SNES
  has no title menu, so it is Config's last row, under Bestiary (cursor id
  10, the second hidden controller row; its option fixed). It opens once a
  save file cleared the game (any file's extended block, or the game being
  played); before that A buzzes.
- Advance's 68 titles (ASCII, pointers at 0x70953C) in its order; their
  SNES songs (tools/gba_music.py): the SNES order (the disassembly's song
  list) less Silence $11 and the ambient $45-$47, with Run! $31, Spreading
  Grand Wings $1D and The Day Will Come $3E at the end; checked with the
  events that play them (pirates $04, the Adamantite fanfare $29, Exdeath's
  entrance $2D, the comic scenes' What? $25, Bahamut's Book of Sealings $24).
- The list: the Config window with the wider title window ("Music
  Player"), nine a page (number, title), "Now playing" and the title below;
  up/down, left/right and L/R, A plays (as the event command $B4), B goes
  back to Config and the song playing before starts again. The label row
  is menu label 139, after the japanese table's (gba_menu_text.py EXTRA).
- The text clear of the Bestiary, Achievements and Music Player screens
  now reaches the window's last text row (30): Config's row 12 label stayed.
- Tested (side-quests save): locked, A stays in Config; unlocked (file 1's
  block marked cleared): the list, A on the third (the song byte $1D05: $3F
  the world map, $02 Opening Theme, $3F again after B), the page turned, B
  back to Config.

## P6: GBA menu look, part 1: Config (2026-12-09)

- Advance's Config (captures ~/ff5-ref/gba_config.png and the Window Color
  screens): the selected row's name in a window above the list, beside
  "Config"; Battle Mode's options Wait then Active; Window Color in one row
  ("R n G n B n"), whose A opens the three gauges (up/down a colour, right
  more, left less, B back to Config); the row's help (Advance's texts,
  tools/gba_config_u.py) below the list, one or two lines.
- Here (ex/config_u.asm): the menu's frame routine calls CfgFrame_ext; in
  Config it draws the name, help and colour row when the cursor's row
  changes or the screen was drawn again, and asks for the bg3 transfer as
  _c2a698 does, without waiting. The Bestiary, Music Player, Achievements
  and gauge screens set CFG_EX while they use the Config window. The list
  window is as wide as the two above it; the help is in its last two rows
  (Advance has a window of its own: the SNES screen keeps the 12 px rows,
  and the bg has no rows left for one more window without a new scroll
  table). Window Color's left/right do nothing (step 0); the list draws no
  gauges (two calls of _c2f810 removed); the gauge screen draws them
  (_c0f0bd: its rows 1, 3, 5) and applies the colour as the SNES does
  (_c2f71c, _c2d447, _c2faf0). The achievements' and music player's title
  window is as wide as Config's list.
- Tested (side-quests save): the name and help follow the cursor (Battle
  Mode, Command Settings, Window Color, Reequip's two lines); Wait first;
  the colour row; the gauge screen: R 0 to 3 with right x3, G picked with
  down, its value kept at 0 with left, B back with "R 3 G 0 B 16"; the
  Bestiary and Achievements screens with the new windows.

## Play-test fix: the field garbled after a battle (2026-12-10)

- User (new game on the phone): after the first goblin battle the forest
  came back garbled, Lenna drawn as a monster. Reproduced: the side-quests
  save, a random battle in the forest canyon (map 59): the map came back as
  rows of letter tiles (previous build F274C370); an event battle forced in
  the opening's forest (FORCEBATTLE, then NMI on, ReloadSubMap, FadeInMap as
  EventCmd_bd does): the forest in vertical strips, as the user's picture.
- Cause: the battle's proportional windows (btlgfx/vwf_battle.asm, P5c) use
  $7f:0000-$54ff, measured unused by the battle; but the field keeps its
  map layouts there across a battle (ReloadSubMap does not load them again).
  The world map is rebuilt, so battles there were fine.
- Fix: the field's three battle calls go through BattleWrap_ext
  (ex-main.asm), which keeps $7f:0000-$54ff in SRAM banks $32-$34 while the
  battle runs (three mvn each way). No RAM is free in both the field and
  the battle for 21.75 KB (test/ramuse.lua: the battle leaves only about 7
  KB of bank $7f). SRAM is now 64 KB (header $06); saves stay where they
  were (banks $30-$31), old .srm files load.
- Tested: the new build, a state warped into map 59 (map_sweep), walking
  until random battles: the forest intact after each.
- Harness: FORCEBATTLE takes an optional X; BADPC "lo-hi" logs the first
  instruction run in a range and stops.
- Seen while testing, to check: in the side-quests save a battle whose
  summon (Shiva) was followed by a black screen for 2000+ frames.

## Play-test fixes: "???", name entry (2026-12-10)

- Bartz before naming: "???" as Advance (user), not "?" (field _c04528).
- Name entry (user: hiragana/katakana shown, letters not under the cursor):
  the name and the letter grid are drawn in fixed 8x8 cells on this screen
  (vwf_menu.asm IsLetter: state $0d, below row 4); the labels become
  Advance's Default and End (texts 4433, 4467): Default writes Bartz's
  default name (CharName) with the name cursor after it, End finishes as the
  old third option; the second option has no label and is not reached
  (the two sets were the same letters). Tested: Default (Bartz), B (Bart),
  a letter typed at the end (BartC); the grid letters under the hand.

## Play-test fix: the battle HP label (2026-12-10)

- User: the HP digits look clipped in battle. The party window's small HP
  label is written as codes $5E/$5F (btlgfx _c1405b), the Japanese font's
  small h/p halves; FF5U puts the letters m, h, p at $5D-$5F, so the label
  showed letter fragments over the digits. The Japanese halves are kept at
  the spare codes $CC, $D0, $D1 (ff5u_charmap.py LABEL_CODES,
  gba_small_font.py), the label writes $D0/$D1, and the battle's BG2 label
  list uses them too (gba_names.py). Tested: one member (HP 36) and four
  (the side-quests save): a clean HP label as the Japanese game.
- Still open: a black band at the top of the battle screen alternates 7/9
  lines in Ultimate (7/8 in the Japanese game); not the battle VWF's nmi
  uploads (a 6-line margin there changed nothing).

## R1a: story checkpoints (2026-12-15)

Plan: the reworked steps R1-R6 (docs/plan.md, audit 2026-12-15).
- Tools (test/README.md, "Story checkpoints"): `test/story.sh` (probe.lua
  with this build's addresses from the .dbg, `SRM=` battery save),
  probe.lua `FIELD` (flags, pokes, warps, events, dialogue, waits) and `WIN`
  (monsters to 1 HP each battle nmi), `test/story_states.sh` (the states),
  `tools/story_events.py` (every event: where it starts, its dialogue,
  flags, battles, maps), `tools/event_diff.py` (Advance's versions of the
  SNES events against ours).
- States made and checked on this build (CRC 910558F4): ng_worldmap (map 0
  at 157,150), ng_meteor (map 122 at 10,25, on Boko), ng_lenna (map 122 at
  36,20: Boko left, the goblin battle, name entry with End = "Bartz",
  Lenna in slot 2, "Over there!"), w3_world (the side-quests save, slot 4,
  map 2), w3_lethe (Lethe Court docks, map 542, with Advance's access
  flags), w3_rift_end (map 509 at 30,22). From w3_rift_end, walking up plays
  the final scene (Exdeath, the Void swallowing the towns).
- Seen on the way: after the first goblin battle the field is intact (the
  4d5130f fix), unnamed Bartz shows "???" in battle.
- Learned: the field runs with the direct page at $0B00; a scene's event
  started from another point of the story runs without its NPCs (event 44
  from the World 3 save never reached its battle): states are made by
  warping next to the scene's trigger and stepping on it.
- **Found: Advance's edits to the SNES events are not imported.**
  gba_events.py keeps the SNES script for events 0-1939. tools/event_diff.py
  lists 79 of them whose flags, switches, battles, maps, items, calls or
  jobs differ in Advance. Real edits among them: 1547/1548 (the moogles)
  set $0217/$0218, which the sea-floor and Kuzar triggers need, so a New
  Game never reaches the Sealed Temple or the Cloister (P5.4 poked them);
  1548 turns on NPC switch $3C1; 1924 sets $0214 and uses another battle;
  1896 and 1929-1935 are new. Others look like translation artifacts
  (calls missing, map y off by one). New plan step R2a.

## R1b/R1d: two battle bugs found by the first regression case (2026-12-15)

Case: the side-quests save warped into the forest (map 59, 36,48), the
encounter counter $16A9 set to $FF, one step down: a real random battle
(Rock Slug, Gaelicat), won, back to the field. Compared with a run that
takes the same step without a battle (control) and with the Japanese
build on the same save.
- **The field came back garbled** (the user's play-test report: "Lenna is
  a monster sprite and screen is garbled"): broken tiles along the tree
  trunks, the party sprite scrambled. Cause: three instructions of the
  field's tile-property lookup (field-main.asm, around line 3238) used the
  disassembly's code label `_c010c8` as the RAM address $10C8. In the
  Japanese build the label is at $C010C8, so they wrote $10C8; in Ultimate
  the field code before it is longer and the label is at $C0110C, so they
  wrote $110C, the first word of the map properties (the map's NPC set).
  After a battle the field reloads the NPCs from that word: another map's
  set, 29 graphics slots instead of 14, the last ones past the end of VRAM
  (word $8000 wraps to $0000: sprite tiles over the map's first 16 tiles).
  Now `$10c8`; the Japanese build is unchanged (C1BC267D). A scan of all
  sources for code labels used as data operands found no other case (the
  menu's `_c0effb` is a real data table). The earlier fix (4d5130f, the
  battle windows' $7F area) was a different overlap and stays.
- **The settings bytes $09C1-$09C6 were zeroed by every battle with empty
  monster slots**: for an empty slot (id $FFFF) the AI loader reads a
  pointer past the end of the AI pointer table, as the SNES does; in the
  Japanese ROM that lands on data with an end code soon, in Ultimate on a
  long run of zeros, so the copy ran on for about 9 frames a slot through
  battle RAM, over $7E7C74+ (the battle's copy of $09B4-$09D3, copied back
  to the field at the end). AIScriptPtr_ext now gives empty slots an empty
  script ($FE $FF). Battle start is also about 45 frames faster with 3
  monsters.
- Tested: the same case after both fixes: the field is the control's
  picture (map tiles 0-15 identical in VRAM), $09C0-$09C6 = 3C 03 5C 00 00
  FC 80 as the Japanese build.
- Seen in passing (R1d): the battle's "wait for a key" loop takes two
  frames every fifth pass, so presses 45 frames apart all fell on the
  skipped frame (a harness artifact; the suite presses every 44 frames). A
  player loses one press in five there; to compare with the Japanese game.
- Harness: WMAP (work RAM written between two code addresses, start.wram),
  RESTORE/RESTOREFILE, VSNAP (vram, cgram, wram, ppu, screenshot at a
  frame), TRACEFROM, WFROM/WTO, VWFROM; TRACE logs 6 more stack bytes.

## R1b: the regression suite (2026-12-15)

`test/regress.py` (test/README.md, "Regression suite"): one command makes the
checkpoint states for the ROM and runs 15 cases on real game paths, about 6
minutes: the opening (goblin battle, name entry, Lenna joins), random battles
in the forest and on the world map with the field checked against a
no-battle run, the field menu and its nine entries, a save in slot 4 and a
boot that loads it. Screenshots are compared with a baseline kept outside
the repo (~/ff5-regress/baseline), blessed after checking them by eye.
- All 15 pass on this build (E3756338), twice in a row (deterministic).
- The battle check fails on the ROM before df6b09f (map tiles and sprites
  after the battle), so it would have caught the user's report.
- Not covered yet (later cases): summons (R1d: the Shiva report), the
  dungeon battle background art, shops, the movies, Advance's new areas
  (R2), the ending (R5).
- R1d finding: the Ultimate battle runs over its frame budget one frame in
  five (its "wait for a key" loop runs on 4 of 5 frames; the Japanese
  game's on every frame, same battle). Players lose key presses at battle
  messages; likely the same cause as the top black band that flickers
  (user report). Next to look at.
- Story states: ng_lenna now confirms the name entry when the menu state
  $0143 is $0D (ONCE) and presses A every 44 frames.

## R1d: the battle over its frame budget, the top black band (2026-12-15)

Measured on the same random battle in both builds (the side-quests save in
the forest), with traces of the scanline at each routine of the battle nmi
and an instruction profile by routine.
- **Key presses lost at battle messages**: the battle's "wait for a key"
  loop ran on only 4 frames in 5 (the Japanese game's on every frame): a
  press lands in a frame the loop skips and is lost. The Ultimate battle
  ran about 3,400 instructions a frame more than the Japanese one; the
  proportional battle text's idle routine (BvIdle_ext) scanned its 128 rows
  for a changed one every frame (~770 instructions with nothing to do). It
  now keeps a "a row may need converting" flag (V_MAYD), set by the two
  places that mark a row, cleared when a scan finds none. Skipped frames in
  key waits over a whole battle: 41 of 197 (20.8 %) -> 3 of 149 (2.1 %).
- **The top black band 7/9 lines** (user report; the Japanese game: 7 on
  every frame): the nmi turns the screen on after its transfers; the battle
  text's row sender (SendRows in BvNmiSend_ext) scanned the row table from
  row 0 before sending, up to 19 lines of cpu its byte budget did not count,
  so on every other frame the transfers ended at line 263-265, past vblank.
  It now starts at the first pending row (V_PFIRST, lowered wherever a row
  becomes pending). The band is 7 lines on every frame (61 of 61), as the
  Japanese game. The send budget also ends at line 254 now, 128 bytes a line
  (the old 261 at 160 was not the cause, but left no room for the rest of
  the nmi).
- Regression suite: new case battle_timing (the band on 61 battle frames,
  the key-wait loop over a whole battle: at most 5 % skipped). It fails on
  the ROM before these fixes (band 7/9/11, 20.8 % skipped) and passes now.
  All 16 cases pass (the opening's pictures re-blessed: the battle's timing
  moved by a few frames, its self checks unchanged).
- Shiva summon then a black screen (from an earlier harness run on the
  side-quests save): that run pressed A every 45 frames, the pattern that
  lost every press in a key wait; likely the same cause, not reproduced
  yet: none of the user's saves has a character with Summon, and poking the
  command alone gives an empty list in both builds (the battle takes the
  spell levels from the equipped abilities). To check with a real summon in
  R2/R5.

## R2a: Advance's edits to the SNES events and NPC scripts (2026-12-15)

Until now the build kept the SNES scripts for events 0-1939 and NPC scripts
0-927; Advance's changes there were lost. tools/event_diff.py compares
Advance's versions (translated) with the SNES ones; every difference is now
decided in tools/gba_events.py (ADV_EVENTS, EVENT_PATCHES, KEPT_SNES, with
the reasons in its header); event_diff.py lists 0 undecided.
- Translator: Advance's $72 (a yes/no question with a script for each
  answer, SNES $F0 + $CD yes $FF + $CD no $FF) was dropped; with it 30 of
  the 79 apparent differences were the same script. NPC scripts: bit 15 of
  an entry is a flag of the entry, now kept apart from the text id (it had
  made 13 NPCs look changed).
- Taken from Advance: events 1547 and 1548 (the Sealed Castle's third and
  fourth tablets: they set $0217 and $0218, the flags the Kuzar and sea floor
  triggers need: **without them a New Game never reached the sea floor, the
  Sealed Temple or the Cloister**; P5.4 had poked them; 1548 also turns on
  NPC switch $3C1), the SNES's empty events Advance fills (33, 537, 1077,
  1093, 1151, 1896, 1903, 1929-1935; 1930 runs from Advance's condition 688,
  1931/1932 from its NPC 735), event 1924's flag $0214; NPC scripts 46
  (event 2062 once $021B is set), 735 (events 1931/1932 by facing), 922 (event
  1945) and 481-485 (the moogles' own lines, translated by Krile; the SNES
  had them all say Krile's line about the two towers).
- Kept SNES (28 events): Advance's staging for its 240x160 screen (object
  moves and map-load positions 1-3 tiles off, waits), its battles' manual
  fade bit, flag $01FE set around scenes, command order, and its $A5
  battle-with-a-script-on-defeat (the SNES does the same with $E2 + $CD).
- 145 new dialogue lines (was 140: the moogles' five).
- Tested by real triggers from the side-quests save (flags before each
  scene set as the story would have them): tablet 3 (map 310, 48,51) sets
  $0217, tablet 4 sets $0218 and switch $3C1; Kuzar (map 319, 13,12) sets
  $021D ("If only we had a submarine..."); the sea floor (map 4, 161,243, in
  the submarine) sets $021B/$021C and plays its scene to the submarine's
  bridge (map 343); its door (13,12) loads Lethe Court - Docks (map 542).
  This is now the w3_lethe checkpoint (test/story_states.sh): no Advance
  flag is poked.
- Learned: the flags $0108-$010F are cleared by every map load (set them
  after a warp); the tablets, not the moogles, set $0217/$0218 (an earlier
  note in P5.4 said moogles). Harness: FIELD action k:btn (a press right
  after the previous action, e.g. a step after a warp).
- Left for R2: the $F2 test of condition 742 (the Sealed Temple door still
  opens without the hordes), the run through the temple, the Cloister and
  the superbosses.

## R2 (first part): the $F2 condition, and the event battles that were missing (2026-12-15)
- Advance's condition $F2 (reader 0x0AB820, handler 0x0AB8BC; its NPC-script
  twin at 0x0B1330): `$F2 lo hi` passes if bit `lo` of a 256-bit array of
  the save data is set. With bit 0 of `hi` the array is the spells learned
  (save structure + $622: the same array the magic shops set, 0x0FF360,
  which also sets the Spellblade twin of a spell bought, table 0x1572D4);
  without it another array (+ $4C0) that no condition uses. Its one use,
  condition 742 on map 543 (39,4), is `$F2 $F3 $81`: attack $F3, the first
  Dark Art (Drain Touch), learned.
- What it does in the story: after Enuo, the NPC before the Cloister's door
  starts event battle 142 (formation $27E, monster $D1, which teaches
  Drain Touch to a necromancer's final blow). Back on the field the party
  steps onto the door's tile: with the Dark Art learned event 2057 opens
  the Cloister ($021A); without it event 2058 clears $0220 and the fight
  can be had again. (Not "the hordes", as earlier notes guessed.)
- Ultimate: the condition becomes `$F2 n` (2 bytes: Dark Art n learned, the
  bits at the Ultimate save block + $22), read by UltCond in
  src/field/field-main.asm through DarkArtLearnedA_ext; tools/gba_events.py
  converts it and still reports any other $F2 form. Condition 742 in the
  build: `f3 1a f4 20 f4 13 f2 00 ff 09 08`.
- **Found on the way: Advance's new event battles were never in the build.**
  Its event battle table has 144 entries (the SNES 128); tools/gba_tables.py
  skipped 85-93 and 112-127 as "later" and never reached 128-143, and
  tools/gba_monsters.py stopped at formation $245 while those battles use
  formations $250-$258 and $260-$27E (boss flag set). So Omega Mk.II, Neo
  Shinryu, Enuo, every fight of the Cloister and the fight at its door
  would have started formation 0 (or, for 128-143, bytes of the next
  table). Now: 127 formations $200-$27E with their positions (monster_pos
  moved after battle_prop in bank D0: 639 x 8 bytes no longer fit before
  the AI scripts at $D09C00), 144 event battles (41 records from Advance).
- Tested from w3_lethe (build 5F0342AE): Enuo's trigger (map 541, 38,15)
  plays event 2005: the fight starts with Enuo (named, casts Blizzaga), is
  won, the scene goes on to map 543 (38,6) and sets $0225 and $0213; the
  event ends where its script ends.
- Seen, not fixed here:
  - Enuo is drawn as Neo Exdeath on Neo Exdeath's background: a stand-in
    chosen in P4 (tools/gba_monsters.py GFX_STANDIN) because Advance keeps
    Enuo's and Neo Shinryu's graphics in a format of their own (their
    table entries are 1 x 1 dummies). It looks wrong (user, 2026-12-15):
    decode and convert them (R4).
  - Line breaks of dialogue 2185 on the SNES width ("you must" / "defeat
    he who...").
  - Not reached yet: the fight at the door in play (both outcomes of the
    new condition), the Cloister. One run from a savestate made while a
    dialogue was open ended at the load screen; not reproduced or
    explained before the emulator's temporary folder was lost.
- Harness: WSL's /tmp is a tmpfs, emptied when WSL restarts (it did during
  this work): test output goes under ~/ff5-work now.

## Play-test fixes: menus and battle backgrounds (user's New Game run, 2026-12-15)
Reported from the first hour of a New Game (build 5F0342AE), each
reproduced from a New Game save, compared with Advance's own screens (its
New Game, captured with the harness) and fixed:
- **Lenna's and Galuf's names were garbage** (a key icon, "K?n"): the join
  event copies the name from a table of kana in the field code. It copies
  Advance's (CharName) now, and loading a save gives every joined character
  but Bartz Advance's name (FixedNames in ex-main.asm), so saves made
  before the fix are repaired.
- **Job, Ability and Save were only half greyed**: the Ultimate main menu's
  labels start one cell left of the SNES's and the grey ranges did not
  follow.
- **Text next to a label lost its first letters** ("Broadsword" as
  "adsword", names in the Magic screen): a label cleared as many cells as
  it has letters, and English labels have more letters than the Japanese
  fields have cells ("Right Hand" in 3). Every label field now carries its
  Japanese cell count (`$1D n`, tools/gba_menu_text.py) and clears that and
  no more (vwf_menu.asm DrawRun).
- **Magic screen**: the SNES composes "white" + "magic" and "magic" +
  "sword", which came out as "WhitMagic" and "Magic Sword" over the window
  border. Advance lists White, Black, Time, Summon, Spellblade, Blue,
  Songs (its battle command names): one label a kind now. A run whose last
  column is only the last letter's shadow no longer takes a tile for it
  ("Spellblade" is 5 cells, inside the window).
- **Equip screen**: "Unequip All" is one label ("All" + "Unequip" read
  "All UnequipEnd"); the five slots show full names ("Sasuke's Katana",
  "Assassin's Dagger" were "Ssk'Katn", "AsssDggr"): a name may use the
  blanks of its own field, and in the Equip slots the one free cell after
  it.
- **Save prompt**: Advance's own words ("Overwrite / existing file?", its
  string 5583) instead of three lines that ran out of the window; the gil
  under the prompt is back inside its window.
- **Status and Ability screens**: "Abilities learned" (was "Learned" +
  "Ability" run together), "Attack" and "Defense" without the leftover of
  the SNES's "magic power" underneath, "Magic Defense" as one label.
- **Config**: the grey side borders at the top of the list (the Battle
  Mode row was greyed 13 cells from its right-hand option, over the border
  and into the next line).
- The "%" is Advance's small glyph (the 8x8 font has none); the dots after
  the Equip screen's values and the "!" before command names are as
  Advance shows them.
- **Battle backgrounds** (first step, same 208 tiles): the picture is
  resampled to the SNES's 160 lines (rows 17-19 repeated row 16: the
  streaks at the bottom), the palettes are fitted from Advance's palette
  rows, and the tiles are chosen by greedy elimination weighted by
  brightness (tools/gba_battle_bg2.py, FF4 Ultimate's method). Background
  0: RMS to Advance's picture 37 -> 28; skylines and tree lines keep their
  tiles. Measured for the next step: 288 tiles 24, 416 tiles 18, all 640
  11: the tile count is the limit, as in FF4. BG1 and BG2 share tiles
  $000-$3FF here and the monsters own $200-$3FF, so the tiles a formation
  leaves free can go to the background (not done yet: the loader, and a
  check of what the summon and transformation animations load there).
- Not fixed: the Equip screen's "MagicDefense" (the two SNES pieces; one
  label is 2 px wider than the 7 cells before the value); the longest
  names in 8-cell list rows still show their short form ("Ssk'Katn" in the
  Equip list); the monster name window under the command window cuts names.
- Tests: the suite's menu pictures all changed (reviewed pair by pair, new
  baseline). Menus are now checked from battery saves, which every build
  can load (a savestate is per build): the New Game save after Lenna joins
  and the side-quests save.

## R4b: battle backgrounds with the monsters' free tiles (2026-12-16)
The user's play-test (2026-12-15) asked for better backgrounds, the top and
bottom rows in particular. The first step (above) kept 208 tiles; the tile
count was the limit. Now a battle gives the background every tile the
monsters leave free:
- **Where the free tiles are**: BG1 (monsters) and BG2 (background) share
  tiles $000-$3FF. The monsters' graphics go one slot after another from
  tile $200 (`_c120c4`: one tile per stencil bit, every slot that is not
  empty, hidden ones too), so everything after the last one is free. Over
  the 639 formations the monsters use 79 tiles on average: the background
  gets 208 + the free ones, 600 or more in 575 formations, all it has in
  371 (budget median 640, lowest 246).
- **Encoder** (tools/gba_battle_bg.py, method as FF4 Ultimate's W3b):
  one progressive tile set per background (the greedy elimination of the
  first step, run to the end: each removed tile has a parent, an earlier
  tile, with the flips between them). Stored: the first T tiles, the
  fewest whose picture is within 0.3 RMS of all 640 (220-632, mostly
  560-630). RMS to Advance's picture, mean over the 32 backgrounds: 208
  tiles 23.8, 416 14.5, 600 8.9, all 640 8.4. A record is a head
  (palettes, the map by tile order, per tile its parent and palette, the
  chunk pointers) and chunks of 128 tiles, placed first fit in banks
  FA-FF, ED-EF and E6-E7 (660 KB in all; backgrounds 12 and 32 share one).
  Packing does not pay: the painted tiles shrink by 3 % with FF5's LZSS.
- **Loader** (`BattleBGU_ext`): at battle start it counts the monsters'
  tiles itself from the stencils (the background loads before the
  monsters), loads N = 208 + the free tiles (at most T) and writes each map
  entry with its tile, or the first parent below N. The first 208 go where
  they went before ($0800, $1800, $1c00); the rest to the free monster
  tiles, from $240 at least ($7fc000-$7fc7ff, tiles $200-$23f, is also the
  attack animations' tile pointer table) and into $7fc000, the monster
  tiles' buffer, which `_c12202` copies to $7f8000 with the monsters'.
  The effects that redraw monsters restore that whole buffer from $7f8000
  and send it, so the borrowed tiles survive them.
- **Found in testing: a monster's death ate the background** (black blocks
  over the desert after a Water Scorpion died): the dissolve (`_c1772c`)
  masks every tile whose byte in $7f7500 is 0, and the bytes past the
  monsters' tiles were never written. The loader sets them to 1 (keep).
- Checked: attack and spell graphics go to VRAM $7000 (sprites); the only
  other writer of $2000-$3fff is the credits' mode-7 scene, which keeps
  the SNES background. Neo Exdeath's background (31) and the airship's
  (18) stay the SNES's art.
- Tests: random battles from the New Game save (forest path: 618 of 618
  tiles, monsters 72) and the side-quests save (desert: 531 of 531, two
  Water Scorpions killed, background intact after each dissolve); the
  tiles in VRAM equal the buffer copy ($7f8000); the suite: 16 passed. The
  battle start takes about 4 frames more (the extra tiles go by DMA); the
  opening case was blessed again (its battle background changed and its
  later frames moved with the start), and the world-map battle check now
  compares with the control frame that matches best (the sand colour
  cycle, colours 81-85, can be in another phase: the check failed on a
  correct picture).

## R2: the Cloister's door and stages in play (2026-12-16)
Played from w3_lethe (flags of Enuo's scene set, NPC switch $3C0 on,
party jobs poked) with test/probe.lua; found two bugs that made the
door and most of the Cloister unreachable:
- **The monster at the door only growled.** Its NPC script (960) fights a
  party with a Necromancer: `$FA $10nn $14` four times, Advance's
  address $1000 + n being party member n's job (its address translator,
  0x08090944, maps $1000-$1003 to character n + 1, as the SNES's $0501 +
  $50 n) and $14 its Necromancer (Ultimate 22). The import copied the
  address as it was ($1500 on the SNES). tools/gba_events.py adv_ram()
  now writes `$FA $0001+$50n 22`; it is the only such use.
- **Advance's event battles 128-143 started battles 0-15.** The SNES's
  battle command keeps bit 7 of its battle number for the manual fade-in,
  so the door's battle 142 ran battle 14 (the Soul Cannon), and stages 1
  and 3-6 had wrong fights. tools/gba_events.py writes battle n >= 128 as
  n - 128 with the background byte | $40 ($FE for the map's own; SNES
  backgrounds are below $40) and EvBattleIdx_ext / EvBattleBG_ext
  (field-main.asm, event commands $BD/$E2) add 128 back. The SNES's own
  events keep their fade bit. tools/story_events.py shows the real number.
- Tested: the door fight is Mindflayer; a Necromancer's final blow shows
  "Gained Drain Touch!", stepping on the door then plays event 2057 (the
  Cloister's rules, $021A set); with the Dark Art cleared event 2058
  brings the monster back and the fight can be had again. Over (39,12)
  and back onto the door: the Cloister. Stage 1 played through (Wing
  Raptor, Garula, Siren with its second form (battle 143), Forza and
  Magissa, Adamantoise; $0205 set); stage 4 (Manticore, Adamantoise,
  Dragon Flower, Calofisteri, Twintania: battles 126-130; $0208 set);
  stage 5 up to Sandworm on the holes background; stage 6 opens with the
  four crystals. The test party (level 39, monsters at 1 HP) died in
  stages 5 and 6, so battles 134-140, the last stage's end and the Medal
  of Smiting are not seen yet.
- The earlier "run that ended at the load screen" after Enuo was a game
  over: Enuo's second form beats the level-39 party even with monsters at
  1 HP.
- Seen, not fixed: some Advance dialogue pages wrap badly on the SNES width
  ("You must defeat" / "them all.", a page with only "return.").
- Harness: a first edit of tools/story_events.py reused its step variable,
  looped and took all of WSL's memory (WSL restarted); fixed before
  anything was committed.

## R2: the Cloister played to the Medal; four bugs it showed (2026-12-16)
- Test aids (test/probe.lua, test/max_party.py): GOD=frame keeps the party
  at full HP (9999), full MP and 9,999,999 gil in every battle nmi and
  clears disabling status; max_party.py prints the POKE list for a maxed
  party: level 99, every job (all 26) at its last level, every ability
  and spell learned, Freelancer with CMDS (default Gil Toss, Fight, Black,
  Item; the first is what plain A presses use) and spell levels 1-6
  (field char +$3D-$3F, or the spell lists come up empty). TRACEW adds
  work RAM bytes to each TRACE line. With WIN (monsters at 1 HP) a Gil
  Toss kills Omniscient before it answers with Return (its AI is the same
  bytes as the SNES Omniscient: Return against anything but magic).
- **Atomos (stage 5) froze the game.** Advance added an AI target, $33
  "Krile if wounded" (the SNES table ends at $32, Faris; the SNES Atomos
  checks Galuf, the Advance Cloister Atomos checks Krile). Target $33 read
  past AITarget and jumped into data: a copy loop with Y = $36 wrote over
  all of bank $7E, then the attack-sprite loop ran with height 0.
  battle-main.asm has AITarget33 now; a scan of the 128 new AI scripts
  found no other AI byte past the SNES tables.
- **Self-target spells (Speed, Teleport, Return, Quick) froze the menu,
  and every spell's default target came from the wrong entry.** In
  SpellTargetting_ext (battle-main.asm) the label after the first rtl
  left ca65 at 8-bit A, so "and #$00ff" was 2 bytes and ate an asl: the
  index was id * 4 and b kept junk, and the party loop of _c1510e (tax
  with 16-bit X) never ended. .a16 at the label, and b = 0 on return. A
  scan of every listing (obj/*-ult.lst) for $xxxx immediates assembled as
  one byte found no other case.
- **The Medal of Smiting was a Mythril Knife.** The Advance give-item
  ($39) takes a 16-bit item; tools/gba_events.py kept the low byte ($103
  -> $03). adv_item() maps $100-$103 to $79-$7C as the monster tables do;
  event 2092 is the only one with a high byte.
- **Dialogue wrapping** (tools/gba_dlg_import.py): a box with a line too
  wide for the SNES window is joined into one paragraph and wrapped again
  (breaking each Advance line alone left stubs: "You must defeat" /
  "them all."), and a box longer than a page is split into pages of even
  length (5 lines = 3 + 2, not 4 + 1 with a page holding "return."):
  306 boxes reflowed, 15 split.
- Played (maxed party, GOD and WIN): stage 5 (Omniscient, Wendigo,
  Sandworm, Atomos, Halicarnassus; $0209 set) and stage 6 (the four
  crystals, Melusine, then the $1D1, $1D2 and $1D3 groups; $020A set),
  each stage started by its own event from (13,25). The medal event 2092
  ((13,15), $020A set, $0215 clear): back to map 543 (39,3), the hermit's
  lines, "Received "Medal of Smiting"!", item $7C in the bag. Melusine
  needs magic of her current weakness: the press pattern "a a down down a
  a a down a a down a" (Gil Toss / Black) beat her.
- Not done yet: Enuo (its second form), the Medal's effect, the last three
  stage 6 fights looked at on screen (only their ids were logged).

## R2: Enuo, the superbosses and the hordes in play (2026-12-17)
Played with the maxed party (test/max_party.py, GOD, WIN) from w3_lethe;
three bugs found and fixed:
- **After Enuo the scene ran on into the next events.** Advance's
  parallel blocks ($63 -> $CF) mix jumps with moves ("82 05 82 03 81 05
  81 04 84 05 84 01": each one hops down while it walks). The SNES's move
  command reads every command after a move in a parallel block as one
  more move: a jump there went to the object action code from inside a
  jsr, with the first command's object and action, the pointer 3 bytes
  on and a return address left on the stack. At the end of event 2005
  TerminateEvent's rts went back into the move loop: the script ran on
  into events 2006 (the Sealed Temple gatekeeper's lines) and 2007
  (moves), and the hidden party walked off through the cave into the
  black. The SNES's own scripts give the jumps first and then a block of
  moves only ("80 05 81 05 c7 04 81 00 80 00"): tools/gba_events.py
  (hoist_actions) now does the same for Advance's blocks run once
  (events 2005, 2027 and 2063, the only ones).
- **Enuo's "The power of the Void is increasing!" showed "d KissHoly
  Water".** Advance has four new battle dialogue lines (234-237: Omega
  Mk.II's armor destroyed and restored, Enuo's Void, "Your magic has been
  taken away!"); tools/gba_battle_text.py stopped at 233, so ids 234-237
  read past the pointer table. BattleDlgEnPtrs has 238 entries now; no AI
  script of the 128 new ones uses a text id past 237.
- **The Omega of the hordes had no name**, and the other rematches named
  below 256 would show none or a SNES boss's (names 2, 32, 44, 179, 252
  Shinryu, 253 Omega, 255). The battle took the high byte of a monster's
  name id from its monster id (256-383 are named 256-383), but Advance's
  monsters 384-511 can keep SNES names. MonsterNameHi_ext
  (battle-main.asm) reads it from MonsterNameHiU (tools/gba_monsters.py,
  monster_namehi_new.dat, 128 bytes after the AI scripts).
- Played, by their real triggers unless said:
  - Enuo (event 2005, map 541): both forms beaten, "The power of the Void
    is increasing!", the earthquake, "Something's pulling...", the party
    on the floor of map 543 and up again; the event ends with Bartz at
    (37,6) and the shard of darkness (NPC 968) two tiles left. Talking to
    it (event 2133): "Resting within the shard, the power of darkness...
    Necromancer" ($0842 bit 1: job 22), then the old man's scene.
  - Omega Mk.II (NPC 944, map 535 (32,10), event 1978): Gil Toss, Fight
    and Fire do nothing to it (defence 200, magic nullified); X-Fight
    beats it, and the event clears NPC flag 944. Its NPC is hidden in the
    test state: the w3_lethe save predates Advance's NPC flags (a New
    Game sets them from init_npc_switch), so the test sets flag 944 first.
  - Neo Shinryu is the monster in the chest at (31,11) of map 538 (chest
    333, type $B2: event battle 114, formation $254); Meteor; won.
  - Event battles by their events: 85 (event 2039, map 517), 87 (the
    statue, 1989: Grand Aevis and two Dark Elementals), 90 (Guardian,
    Launchers, Wave Cannon: 2038), 91 (Archeodemon in the jail, 1986,
    then the moves to maps 530 and 513), 93 (the hordes' Omega, 1945:
    X-Fight).
  - The three shards on map 543 (NPCs 934-936, events 1951-1953): each
    shows its lines and grants its job: Cannoneer ($7EFF41 bit 7, job
    24), Gladiator (bit 6, job 25), Oracle ($0842 bit 0, job 23). With
    the Necromancer from Enuo's shard, all four of Advance's jobs.
- Checked against a superboss guide the user gave (2026-12-17), data and
  play: Omega Mk.II 65,000 HP, starts with Reflect, Shell and Protect,
  absorbs most elements, Barrier Change in its AI, drops Force Shield;
  Neo Shinryu 65,000 HP, Mighty Guard and Maelstrom, Almagest, Tidal
  Wave, its last form ($185) Meteor and Giga Flare; the chest gives the
  Ultima Weapon after the win (seen in the bag); Enuo 60,000 HP, two
  hands ($18E, 60,000 HP each) beside it from the start, Almagest, Grand
  Cross, Meteor, Giga Flare. Formations equal Advance's. Levels are
  Advance's own (97; the guide's 119 is the Rift Omega's). The hands have
  no name in Advance's data either (name 304 is empty), so the name window
  lists only "Enuo".
- Seen, not fixed (R4): Enuo, Neo Shinryu and the background of Enuo's
  fight are stand-ins (Neo Exdeath's, Shinryu's); the monster-name window
  cut by the command window ("OmegM").

## R2: the Dark Arts "fortune teller" is the Cloister's old man (2026-12-18)
- An earlier note took Quelb's werewolves (map 281, scripts 686-690) for
  the Dark Arts fortune tellers: their scripts and lines are Advance's
  ordinary ones (Drakenvale, Tsuze). The visions come from the old man at
  the Cloister (NPC 959, map 543 (39,7)) once $021A is set: event 2095
  picks one of 16 starting points at random, and each chain of "if Dark
  Art n is learned, call the next test" ends on a hint for one not yet
  learned ("Lurking deep within the Underground Waterway...", "Swimming
  around the sunken Tower of Walse...") or on "it seems you have already
  obtained all their powers".
- **Only the first of the 16 visions was in the build.** Advance's $74 n
  is the SNES's $F1 (jump to one of n + 1 options of 4 bytes, each "call;
  end"), but the importer stopped reading a script at its first end ($77):
  event 2095 had one option, so the random jump usually landed past the
  script, and a second talk showed nothing. tools/gba_events.py (tokens)
  reads on through the options; events 2095 and 2106 have all of theirs
  now (the other $F1 uses are SNES events, unchanged).
- **With all ten Dark Arts learned the scene hung.** The chain nests up to
  16 calls; the SNES keeps 8 levels of calls and blocks ($1126-$1165), so
  the ninth wrote over the next arrays (the line repeated, empty windows
  opened and closed). A call that is a script's last command is now a
  tail call (UltTailCall_ext, field-main.asm, from _c0a380): the callee's
  $ff returns where the caller's would, so the chain stays at depth 0. Not
  when that $ff ends an enclosing block, which must still end there.
  Bank C0 had no room left (the hook is 7 bytes; the routine is in
  field_ex).
- Played: no Dark Arts, three (0-2) and all ten; each talk shows another
  vision, talked to again and again (about 30 talks per run); with all
  ten one line and the event ends. The event stack stays at 0.
- **A save of the SNES game had none of Advance's NPCs.** Advance's NPC
  switches 936-1023 (InitNPCSwitch bytes 117-127, all 0 in the SNES's
  table) start on in a New Game, but an SNES save loaded in Ultimate kept
  them off: Omega Mk.II, the Cloister's old man and the shards stayed
  hidden. OldSave (ex-main.asm, run when a slot's Ultimate block is all
  $FF) now copies those 11 bytes from InitNPCSwitch. Tested: the side
  quests save (2005, slot 4) loads with $0AC9-$0AD3 = the table's bytes.
- Event sweep (a script outside the repo: every event 1940+ with a map
  trigger or NPC, 180 events, each run from its spot with the maxed party,
  GOD, WIN, X-Fight first and A presses for 3000 frames): no event ran on
  past its own calls and none went past the SNES's 8 levels. The 13 it
  flagged at first were A presses starting the next event (a neighbouring
  horde, the pit's triggers, the doors' tile changes of 2089/2090, which
  tools/story_events.py lists as garbage because it does not size $F3/$F4)
  and the statue's flicker after its fight still running at the cutoff.
- Tests on the final build: suite 16/16 on 38C6728C (tail calls, the 16
  visions); on 503E524A (the old-save change) the save, load, menu_save,
  menu_main and battle_world cases; make check matches.

## R4: Enuo's and Neo Shinryu's own graphics; the Void background (2026-12-18)
- **Which picture a monster has was taken from its name.** Advance's new
  monsters named as an SNES monster drew that monster's graphics, and the
  ones with a 1 x 1 entry in Advance's graphics table got a stand-in
  (Shinryu, Neo Exdeath). The table (0x130790, tiles and palette per
  monster id) is what Advance goes by, and it reads differently:
  - Enuo's sprite is there (14 x 17 tiles), on monsters $18C (the body of
    the first phase, unnamed) and $18F ("Enuo", the second). $18D
    ("Enuo") and the hands $18E are hidden controllers with the empty
    tile of the SNES's own hidden parts (SNES 363), as "Neo Shinryu"
    ($196) is: the dragon seen is $185, Shinryu's tiles with a new
    palette. The old rule drew a Neo Exdeath part for $18C, $18E and
    $185 (name 304/305) and Shinryu for the two controllers.
  - 21 more monsters drew another monster: the six summons fought in the
    Cloister ($190-$195), $19A-$19F, $1A9, $1AA, $1AD, $1C6 and the
    Guardian's launchers ($188, $189: the SNES launchers' marker tile
    with the Guardian's palette).
  tools/gba_monsters.py now takes the SNES monster with the same (tiles,
  palette) entry, and converts everything else (GFX_STANDIN is gone; a
  picture shared by two monsters is stored once).
- **17 rows.** Enuo is 136 lines tall; the SNES draws 16 rows of tiles
  per monster (and so does every loop behind it). The last row is left
  out and Enuo stands 2 rows lower (y 4 in formation $257), its feet at
  the command window's edge: on Advance's 160-line screen the window
  hides more of it. The picture is pixel for pixel Advance's otherwise.
  (Shrinking it to 128 lines by seam carving was tried and looked close,
  but changed the art.)
- **The Void (background 31, an SNES one) showed stray tiles** in the
  final battle and in Enuo's: its tile set is $960 bytes, the loader
  copies $1000 from the decompression buffer ($7fc000) and its map uses
  tiles past the set's end. The SNES game happened to leave zeros there;
  Ultimate's field and backgrounds leave data. BattleBGU_ext clears
  $7fc000-$7fefff before an SNES background (31, the deck 18, the
  ending's) is decompressed. Compared with the original ROM (the same
  forced battle, 30 pictures): no stray tiles there, none here now.
- Seen: Enuo (both phases, the outline as it appears, the dissolve), Neo
  Shinryu (gold and blue, no crystal beside it), and the first picture of
  each of Advance's 41 event battles (85-93, 112-143) for the monsters
  whose picture changed. The four crystals of stage 6 have no name in
  Advance's data either.

## R4: menu leftovers: cut monster names, long item names (2026-12-18)
- **Monster names under the command window** ("OmegM", "GilTu", "LiqdF"):
  the window covers the names after 5 cells and what stayed was the
  start of the 8-letter short name. A run with no blank after it that
  starts the short name of a monster of this battle (MonsterNameID,
  $4038) and stops before its end is now drawn from the full name, as
  many letters as fit its cells: "Omega M", "Gil Turtl", "Liquid Fl"
  (CutName, vwf_battle.asm). The original cuts its names the same way.
- **Item names a little too wide for a list's 8 cells** (64 pixels:
  Sorceror's Mantle 72, Assassin's Dagger 70, Dragon's Whisker 68,
  Sasuke's Katana 66, Medal of Smiting 65) fell back to the 8-letter
  form ("Ssk'Katn"). VwfLongTbl may now hold a second entry for a short
  name, a middle form tried when the full name does not fit ("Sorcer.
  Mantle", "Assassin Dagger", "Dragon Whisker", "Sasuke Katana", "Smiting
  Medal": MIDDLE in tools/gba_names.py); both renderers go on to the next
  entry instead of giving up (vwf_menu.asm, vwf_battle.asm).
- **The Equip list cut its long names with the ":"** ("Sasuke's Katan:"):
  the ninth cell the five slot rows may use was given to the list rows
  too, whose ":" is drawn into it afterwards. Only the slots' layer
  (below $6000) gets it now. Slots: "Sasuke's Katana", "Assassin's
  Dagger"; lists: the middle forms; Item menu the same.
- Looked at and left: "Magic Defense" (reads as two words now); seven
  weapons have no icon in the SNES font (Rising Sun, Twin Lance,
  Moonring Blade...: a blank icon in the SNES data too).
- In battle the same list rows: a full name of 16 letters or more made
  LongName give up before the middle form was tried ("AsssDggr"); it goes
  on to the next entry now ("Assassin Dagger", "Dragon Whisker", "Smiting
  Medal", "Sorcer. Mantle" in the battle Item list).
- **The suite's battle_timing failed on the way** (a top band of 10 lines
  on one frame, not 7), and not because of the names: the battle nmi came
  in late (line 245), SendRows walked 40 rows with nothing to send before
  the pending ones (4 lines the budget of the nmi's start did not count)
  and their dma ran past the end. A few cycles more or less in the main
  thread move which frame a late nmi meets, so any change could bring it
  out. Now the budget is measured again (Budget, the scanline latch) when
  a pending row is found, and the scan stops at the last pending row
  (V_PLAST) instead of row 127. (Charging the scan to the budget row by
  row was tried first: it made the scan twice as slow, bands of 16 lines.)

## R3: dialogue portraits (2026-12-18)
- Advance draws the speaker's portrait at the left of the dialogue window
  and starts the text after it. Its art: 14 portraits of 32 x 40 (Bartz,
  Lenna, Galuf, Faris, Krile, Boko, Cid, Mid, Dorgann, Kelger, Xezat, King
  Tycoon, Gilgamesh, Exdeath), a table of six pointers each at 0x1446E8
  (three LZ77 tile sets of 20 tiles and three palettes: the dialogue's, a
  grey and a blue one). In its script the codes $0A5-$0B2 pick the
  portrait, which stays on every box of the speaker up to $0D1 (1113 of
  the 2305 dialogue entries have one; 1875 pages).
- Data (tools/gba_portraits.py -> build/gba/portraits_u.bin, 800 bytes a
  portrait, bank E4): the tiles as the two tile rows of six 16 x 16
  sprites, and the palette.
- Text (tools/gba_dlg_import.py): a page with a portrait starts with
  `$18 n` and each of its lines with `$F0 $F0 $F1`, blank letters of 16,
  16 and 8 pixels (tools/gba_font.py): 40 pixels in, 168 left for the
  line (Advance's boxes are wrapped again to that; 766 boxes reflowed
  in all, 20 split). The dialogue data grew 14 KB past bank E3: ex_text
  now starts at $E42000.
- Engine (src/ex/face_u.asm; four hooks in bank C0, which has 27 bytes
  left): the window is bg1 tiles over the map; bg2 and the sprites are
  masked in its rectangle by window 2 (hdma: $7f6a8a its edges, $7f6abb
  the sprites' mask setting, an entry of 16 lines a tile row). The
  portrait is six sprites of priority 3 in the window's first three rows
  (lines 8-47 of the window, level with the first text line as on
  Advance): in those rows the sprites' mask setting is the one used
  outside the window, and every other sprite reaching into them is hidden
  each frame (none can be seen there). Tiles: sprite tiles $1E0-$1FB
  (vram $7e00, $7f00), free on every map looked at, the world maps too.
  Palette: one no sprite on the screen uses (3 to 0 first; 4 to 7 are
  their copies with colour math), saved and put back. If all eight are in
  use the page shows no portrait (its indent stays).
  - `$18 n` in the page loader asks (FaceCode_ext); after the page is
    loaded the request becomes the page's portrait (FaceApply_ext, at the
    three callers of LoadDlgText); closing the window drops it
    (FaceClose_ext in _c094a8).
  - The work is done in the main thread, where it waits for the frame
    (FaceFrame_ext in WaitVBlank); the nmi only sends the 24 tiles
    (FaceNmi_ext in TfrSprites). A first version did the pass over the
    128 sprites in the nmi: 27 lines of the vertical blank, and the
    letters, sent after it, never reached the screen.
- Not on a world map in mode 7 (the scenes that start there, Bartz and
  Boko at the meteor among them, load a map of their own and show
  them).
- Seen: the opening (Lenna, King Tycoon, top and bottom window), Bartz
  ("???"), Boko and Lenna at the meteor; a speaker's second box keeps
  the portrait; the window closing leaves nothing behind.
- Tests: suite 14 of 16 with the two pictures that had to change (the
  opening's, with portraits now; the load's, where the world map's water
  animation is a frame apart: the hook in WaitVBlank moves the timing),
  renewed after a look; then 16 of 16. A scene of six characters with
  five speakers (event 134: Cid, Mid, Faris, Bartz, Galuf) and Enuo's
  (no portrait: its text is not indented).

## R3: the dialogue letters' shadow (2026-12-18)
- Advance's dialogue font has a shadow pixel value: the letter one pixel
  right, one down and both, where the letter is not (105 of the 141
  glyphs exactly, the rest but for a pixel at the glyph's edge). The SNES
  window draws none.
- The text's tiles are 4bpp, plane 0 set everywhere (colour 1, the
  window's blue); the game sets plane 1 for a letter (colour 3), 16
  pixels of 12 rows at a time ($19a3, sent when $a7 is set). The shadow is
  colour 0: plane 0 cleared, the black backdrop showing (nothing else is
  drawn under bg1 in the window's rows).
- src/ex/face_u.asm, no new hook in bank C0: in the main thread's frame
  hook (WaitVBlank) the shadow of the block that waits is made from the
  block (ShadowBlock: 13 rows, the last one below the letters; the
  block's last column carries to the next block's first), and the nmi
  sends its plane 0 after the letters (ShadowNmi, from DlgNmiUndo_ext).
  The page clear zeroes plane 1 with one dma of 20 lines; plane 0 is set
  again in the nmi after it (a pattern, since the dma also crosses the
  words of planes 2/3: a fixed $ff there turned the window white).
- Seen: letters with their shadow on portrait and plain pages, pages
  clearing without leftovers (a frame every 12 over six pages), a yes/no
  question. Suite 15 of 16 with the opening's picture to renew, then 16.

## R5: the endgame played (2026-12-18)
- From w3_rift_end with the maxed party (GOD, WIN, X-Fight first): up the
  last floor, the scene (Exdeath, the Void swallowing the towns, the Dawn
  Warriors: "Dorgann: Now!", event 1827, $019F set), two steps up (event
  1924: "Exdeath! You'd better get ready", battle 58), Exdeath ("NOOO!
  WHY!?", "...forever!!!"), Neo Exdeath, the crystal prophecy over the
  stars, the party in space, the epilogue's towns, the credits.
- **The crystal prophecy after the last battle was garbage.** It scrolls
  40 lines of one string over the stars (btlgfx _c1f82b, the big text
  renderer, a ring of 16 lines). Ultimate drew the Japanese bytes
  (_d0e340) with the English font. Advance has it as its texts 3149-3157
  ("In the beginning, there was only the Void...", the four essences,
  Hope, Courage, Care and devotion, the passion for knowledge, "light
  will be born anew", "The four essences shall rise from the Void and
  weave the light once again."). tools/gba_battle_text.py builds
  ProphecyEn (battle_text_en.asm) with Advance's lines put on the
  Japanese text's lines: a line where the Japanese has a blank showed up
  again, dimmed, at the bottom when the ring came round (seen in a first
  layout with the paragraphs one after the other). _c1f7f1 (its centring,
  13 pixels a letter) is ProphecyCentre_ext in Ultimate: the pixel width
  in the dialogue font, centred in 208. Bank C1 gave back the Japanese
  routine's bytes for the call.
- Compared with the original ROM (the same save, the same run, forced to
  the last floor): the same scenes in the same order, the prophecy on the
  same lines.
- After the prophecy: the party in space, the epilogue (Tycoon, Walse,
  Karnak, Bal, Lix, the Guardian Tree, "Lenna: Let's go!"), the staff roll
  over the world (mode 7), the character scenes (each at level 99 with its
  Learned: list), the stars, "The End".
- **The cleared game's file went out to the world map when loaded.** The
  file holds the save data kept when the last battle begins (ex/
  clear_save.asm), and event 1924 had moved the party onto a tile of map
  509 (30,16) whose property marks a map exit: the field loop's exit check
  took the loaded party to the parent map (the world map, where the run's
  save had been). ClearSnap_ext now puts the kept position at (30,22), two
  steps below the battle's trigger (30,18). Tested with that file (the
  position and its checksum set in the file): it loads on the last floor,
  two steps up give "Exdeath! You'd better get ready" and the battle.
- **The cleared file's star did not show.** The star ('*', code $84) was
  put in the buffer after the name field, where the proportional menu
  (vwf_menu.asm WriteCells) blanks the cells of a name's field that hold
  menu letters as old text ($84 is a letter code there). It now goes into
  the name itself (dp $f0-$f5, its first blank), so the name and the star
  are one run: "Bartz*"; a six-letter name gets it after the field.
  ClearStar is called after the old-save name conversion, not before.
- Tested: from "The End" a press fades out to the save screen; file 4
  saved (overwrite, Yes); the file's extended block has its magic and the
  cleared flag; B leaves for the title; the load screen shows "Bartz*";
  the save screen too.
- Seen, not changed: the character scenes of the credits show the short
  8x8 names ("LV99-Freelner", "Barehndd", "Two-Hndd", "Dual-Wld",
  "Phrmclgy"); their backgrounds are drawn as the Japanese build draws
  them.
- **No battle achievement was ever given.** ex/achieve.asm compared the
  dying monster's id (AchKill, from BestKill_ext) with name ids (Enuo 401,
  Omega Mk.II 397, Neo Shinryu 398) and with Neo Exdeath's first slot
  (334), which never dies: the battle ends when its four parts ($16B-$16E)
  are dead. Traced the kills: Omega Mk.II $182, Neo Shinryu's body $185,
  Enuo's second form $18F, Neo Exdeath's parts. Now those ids; "Neo
  Exdeath with no one dead" when the last of the four parts dies and no
  party member is dead. Tested on each fight (the bits of SAVE_EX_LIVE +
  $1D: $02, $04, $01, $08). The escape one still checks the battle's slots
  for Exdeath and Neo Exdeath (not tested: an escape from the last battle).
- Harness: a savestate holds the battery save, so a test of the cleared
  game's file needs a run that passes the last battle's start (its data
  is kept in the battery save then); the .srm file is written when the run
  ends.

## R5: the ending's character scenes (2026-12-18)
- The four scenes are event battles $51-$54 (event 1749: Krile, Faris,
  Lenna, Bartz), flag $80 of $3eef (the battle group's "credits" flag);
  only $51 is group $01b1. They draw in the 8x8 font: the header on bg1
  (name, "LV99-" and the job, HP, MP, EXP: _d0e169) and the learned
  abilities scrolling up on bg3 (_c1931a, one item every 16 frames into a
  ring of 32). The names were the short 8-letter ones ("LV99-Freelner",
  "Barehndd", "Phrmclgy", "Summn" and an "L" and a digit).
- btlgfx/credits_vwf.asm: each ability and the job get the full name
  (BtlGetName_ext) drawn in the GBA menu font (letters colour 3, shadow
  colour 1: the 8x8 font's white and black):
  - an ability: 11 tiles from column 21 (where the 8x8 name was), bg3 tiles
    512+, 16 a ring slot (vram $5000-$57ff: past the 32x64 bg3 tilemap,
    empty in these scenes); a magic level as "White L6", "Summon L5";
  - the job: bg1 tiles $41-$4e (codes the 8x8 font leaves blank).
  The tiles go through the battle's queued vram copy ($d0d6, the nmi's
  _c1fd9c), the cells into $bcb1 as the 8x8 text's. Two hooks in bank C1,
  same sizes: _c1931a's "lda $ff03 / and #$1f" and the start of _c13112
  (the job escape; only with the credits flag).
- Ram: bank $7f $0100-$03ff, measured untouched through a whole scene
  (test/probe.lua RAMUSE). A first try at $7f $4000 blacked the scene:
  that area is used there.
- Learned: the battle graphics code does 16-bit maths with the high byte
  of a left from before (the newline escape, the line's vram address): a
  hook must return with it 0.
- **Backgrounds**: BattleBGU_ext and BattleBGUAnim_ext tested group $01b1,
  so the first three scenes got Advance's battle art in the credits'
  layout: scrambled tiles behind Krile, Faris and Lenna. Both test the
  credits flag now: Krile in the forest, Lenna in the library, as the
  Japanese ROM (run to "The End" side by side).
- **Advance's jobs in the scenes**: each scene starts with the job's
  animation (command $54: ability animation $30 + job, 22 of them). Jobs
  22-25 ran past them: Bartz as a Necromancer got a scrambled forest with
  a winged sprite that had not ended by frame 111000. CreditsJobAnim_ext
  gives them the Freelancer's ($45). What Advance shows for its four jobs
  there is not known (its ending was not reached).
- Seen: Lenna as Freelancer and as Mystic Knight (forced scene), the list
  from Guard to Sprint (Equip Shields, Find Passages, Pharmacology, White
  L6, Summon L5, Red L3), "Learned: 116" after it; the whole ending with
  Bartz Necromancer, Lenna Mystic Knight, Krile Beastmaster, Faris
  Cannoneer.
- The escape achievement ("You escaped from the final battle", 78): the
  final battle says "Can't escape!" as the SNES game and Advance do, so it
  cannot be earned as things are. Left for the user to decide.

## R5: "You escaped from the final battle" as the old Steam version (2026-12-18)
- User: the achievement list is the 2013 mobile game's (the old Steam
  version, 2015), not the Pixel Remaster. There the final battle cannot be
  fled either ("Can't escape!", as here); players earn it by leaving the
  final area after Exdeath's tree scene and getting back to the world map
  (walking down the Rift's floors, then a teleport), not by fighting him
  (Steam community thread "Forget Something? Achievement", 2015).
- ex/achieve.asm: the battle escape hook is gone (battle-main.asm's
  CheckEscaped as the SNES again). AchWalkAway (every field frame): on the
  last floor (map 509) with flag $19F (event 1827's last command: the scene
  seen) a mark is set ($20 in the save block's byte $1D); on a world map
  (0-4) the mark gives the achievement ($10). The final battle's start
  (ClearSnap_ext, battle 58) clears the mark, since the ending shows world
  maps. In the save block, so a save in the Rift keeps it.
- Tested from w3_rift_end with the maxed party: the scene, then down from
  the tree and through the floor's exit to map 508 (the mark set when the
  scene ended), a warp to the world map: the achievement. The whole
  ending played to "The End": the mark set after the scene, cleared at
  the battle, the achievement never given.

## R3: the portrait 8 pixels further right (2026-12-18)
- User: the portraits were too close to the left border. Measured against
  Advance (its opening, Lenna): its portrait sits about 8 pixels inside the
  window frame and the text starts just after it; ours touched the frame
  and left a wide gap before the text. FACE_X 20 -> 28 (face_u.asm): the
  same margin as Advance, the text where it was.
- Also learned: the battle seeds its random numbers with the sum of ram
  $0000-$07cf, the stack included, so a change that moves code in the
  extension bank changes old return addresses there and so the opening
  goblin's damage: the suite's opening pictures change with no change of
  timing (the R3 portrait build's shift was that too).

## R2: the Sealed Temple's exits stepped on (2026-12-18)
- test/exit_sweep.lua (with test/exit_list.py): from the Lethe Court state
  (w3_lethe: Advance's NPC switches as a New Game sets them, given to old
  saves since b2c47aa), every exit of maps 512-546 approached from its four
  sides and stepped on: 86 exits.
- 77 reached their map by a real step (10 frames held: 63; doors need the
  button held while they open: 48 frames, 14 more).
- The ladder of map 532 to map 533 did not move from a warp (a warp puts
  the party on the layer the map loads with); by the real path it works:
  533 -> 532 (25,22) -> down -> 533 (38,8).
- Shut by the story, as Advance's script has them: the orb of map 530
  (NPC 964/948: with flag $20B, beating the prisoner of the dungeons,
  event 1991 warps to map 539; without it "a strong magical barrier
  prevents it", seen), the barred gate of map 512 (30,25) (events 2086/
  2087/2134 at 30,26), the statue warp of map 524 (events 2040-2043
  around it), the figure in map 529's doorway (event 2089), the Crystal
  Room's two doors on map 543 (events 2057/2058/2061/2135/2147: the
  hordes and Enuo).
- Map 544 (the hordes' crystal maze): its records at (13,6) and (40,29)
  lie in the void (layer-1 tile 01, properties 0: a step there would go
  to the parent map); the room's events (1979-1985, 2092, 2128-2131) move
  the party themselves. Not a fault.
- Learned: property byte 2 = 0 is "exit to the parent map" (the sub-map
  loop's first check); exits are matched on every completed step (StartMove
  clears the arrival flag $59), and an event trigger on the same tile runs
  first.

## R1c: who writes Ultimate's RAM and SRAM (2026-12-19)
- test/probe.lua GUARD (with GBUCKET), test/guard_report.py; the table is in
  docs/save.md. Runs: the 16 suite cases and the whole ending.
- Found: no other code writes Ultimate's persistent data ($7E:FF40-$FFFF,
  the SRAM blocks); during battles only Ultimate's battle code writes the
  battle text's $7F:0000-$54FF; the credits scenes' $7F:0100-$03FF is
  written by the staff roll only after the last scene. Areas shared by
  context (the menus' $7E:E000-$FF3F with the battle's graphics, the
  dialogue state with the field's ram clears) start over when used.
- No fault found; nothing to move.

## R6: release candidate 1 (2026-12-19)
- Build 06134908 (make check: the original ROM). Suite 16/16; event sweep
  of Advance's 180 events: 166 clean, 14 ending inside another event, all
  the sweep's A presses starting the next one (an NPC, the empty event
  1242, the orb's barrier, the pit's flag, a neighbouring horde), no crash
  and no stack past 8 levels; exit sweep of maps 512-546 as in R2 (77 by a
  step, the ladder by its real path, 6 shut by the story, 2 in the void).
- docs/release.md: what is in it, what was checked, what to play-test,
  known gaps (R4 menu layouts, the Advance jobs' ending animation).

## Play-test of RC1: three field bugs (2026-12-19)
- User's pictures: (1) the pirates' hideout entrance: the map showed
  through the top right of the dialogue window; (2) Faris's cabin at night:
  the top of the window darker than the bottom; (3) the ship's deck: peach
  blocks where the tied-up party should be.
- (1) and (2): the portrait's three window rows pointed the window-mask
  hdma (WOBJSEL) at the game's $33 bytes, which unmask the sprites but also
  take window 2 off colour maths, so a map's translucent water or night
  shade reached into the window there. face_u.asm now uses its own 16
  bytes of $b3 (sprites unmasked, colour window as inside the window) at
  $7f:5a00, a part of bank $7f the field never touches (RAMUSE: the
  opening, field, battle, dialogue).
- Also in face_u.asm: the palette the portrait borrows goes back only on the
  same map (an event that changes maps before the portrait goes put the
  cabin's palette over the deck's), and the sprite tiles it takes
  ($1e0-$1ff) are kept at $7f:5700 and put back when it goes, unless a map
  was loaded since (a busy map's objects can reach those tiles).
- (3) was not the portraits: map 42 is one of the 7 SNES maps whose NPC
  records Ultimate takes from Advance, and its first record (Faris,
  graphic $4D) lost the SNES's bits 14-15 of the script word. For the main
  characters' graphics ($4B-$51) they are the 16-tile blocks the field
  loads (0: all 4); 64 tiles instead of 48 moved every later object, and
  the tied-up party (its pose frames) drew filler tiles. tools/gba_maps.py
  gives such records the bits of the same map's SNES record with that
  script and graphic: map 42 is the SNES's again.
- Checked: the three scenes (hideout from the New Game state, the cabin
  and the deck from the side-quests save, with the original ROM's deck
  side by side), suite 16/16, make check.

## Play-test: Faris's portrait in Tule (2026-12-19)
- User: entering Tule (Faris goes for a drink) and leaving it (Faris won't
  be left behind), brief corruption on Faris's portrait.
- Reproduced from the New Game state after the ship scene (event 1094, the
  full party) and Tule's events 69 and 70, every frame captured: on frames
  the field loop ran late (the pirates walking into the pub) the nmi sent
  the sprite buffer while the game was rebuilding it: the portrait's entries
  were empty or held another sprite (the old man showed in the portrait).
  Also, for two frames after the page opened, the portrait's lines were
  unmasked while its tiles were still on the way: the old man walked inside
  the window.
- face_u.asm: while the portrait shows, the nmi sends FACE_OAM, a copy of
  the finished buffer made at the end of the field loop ($7f:5b00, F_SHADOW
  a word $a55a), and returns to TfrSprites' rts (exported TfrSpritesDone);
  the same vertical blank as the game's send. HideBand runs from the frame
  the portrait is placed.
- Checked: both scenes every frame (the portrait identical in all of them;
  the old man shows only while the window grows, as in the original, run
  side by side), suite 16/16 with the opening renewed, make check.

## P6: Extra on the load screen (2026-12-21)
- User: a menu for the extras as FF6 Ultimate's; chosen: Bestiary per file
  and the Music Player (locked until a file has cleared the game), the
  Bestiary also stays in Config, the Music Player leaves it.
- The load screen (menu state $0C) has "New Game" and "Extra" in its title
  row (menu text 91); left/right move the hand (its cursor record's x, $28
  or $80), A on Extra opens ex/extra.asm: the Achievements' window with two
  lists (Bestiary / Music Player; files 1-4 with their level, "Empty" ones
  grey and refused). The file's block goes to the live block for the
  Bestiary (nothing is loaded at the title; New Game and loading a file set
  it again). The Bestiary and the Music Player return here through
  BestReturnC2 / ExtraReturn_ext. With no save files the game starts
  without a load screen, as before, so Extra needs one.
- Found while testing: the files' states were read 64 bytes apart instead
  of 32 (an empty file 2 showed as a file); raw rep/sep in the new file did
  not tell the assembler the register sizes (longa/shorta do).
- Checked (build 28B7016C): every step in and out, an empty file, a cleared
  file (counts, Music Player open, playing a song and back), New Game after
  viewing a file (its counts zero, the file's own intact), loading a file,
  Config's Bestiary. Suite 16/16 with Config's pictures renewed (one row
  less); make check.

## R4: the Item screen as Advance (2026-12-21)
- Advance's eight menu screens captured with a full party (the opening's
  state, its EWRAM poked: characters at 0xDABC, 100 bytes each, byte 0 bit
  $40 absent; items 0xDC4C u16, counts 0xDE6C; jobs 0xDF7C; job levels
  0xDF80 + 52 n; gil 0xE0D4) and ours beside them. Job, Ability, Magic and
  Equip are laid out as Advance's but for a few pixels. Item was not: its
  title was at the left and the description above the list.
- Now: Use, Sort, Rare, the title at the right, the list, the description
  below; "use on whom" over the list with the description still showing.
- How: the screens are tilemaps shown through per-line scroll tables, so
  the tilemaps and the code that draws in them stay; the tables show the
  lines in another order. The SNES's table format only steps forward:
  ScrollTbl_ext (ex/menu_u.asm) also takes raw tables ($ff, then count and
  offset). The clip windows, the cursor rows and the party's sprites are
  36 lines up; bg2 (the party's window) got a table of its own.
- Found while testing: after an item is used the party is drawn with an 8
  bit a; the new hook took it for 16 bits and the screen broke (fixed).
- Left as they are: the main menu's place name (its right column has 56
  pixels, "Underground Passage" needs about 100); one save file a page.
- Checked (build 857F9445): the list to its end, moving items, a potion used
  twice, Sort, Rare, Cure from the Magic menu (the same party window, not
  moved there); suite 16/16 with Item's pictures renewed; make check.

## R4: Status as Advance, the windows' gradient, the shop (2026-12-21)
- Status: a window with name, job and job level, LV / HP / MP and the
  experience, one below with the attributes and the commands, the title at
  the right. Equip Weight and "Can equip" / "Captured Monsters" stay on the
  first page (Advance: a second one, with the equipment).
- Gradient (GradBuild_ext, ex/menu_u.asm): hdma channel 1 writes the
  windows' fill colour (12 cgram entries, one a line) in 18 shades of 13
  lines, from the Window Color setting: 5 steps of 31 brighter at the top
  to 12 darker at the bottom, each channel with a little of its neighbours,
  after Advance's menu captured with six colours. The shades are near
  Advance's, not measured equal. The palette dma uses the same channel: the
  nmi sets it up for each (GradPal_ext, GradNmi_ext).
  Table in SRAM $34:7500, past what battles keep there.
- The shop froze on Buy (weapon, armor; seen in 857F9445, the code is the
  same in all builds before): _c2ab20 was disassembled with a 16 bits wide where it is 8, so the
  Japanese build matched but its two calls stayed as fixed addresses
  (instructions read as data), and in Ultimate, where the code moved, they
  led nowhere. Written out as code. A search of the other files' operands
  for the same pattern found no other place.
- The shop's labels: the Japanese game joins words from two labels
  ("have" + "-ing"); in English they overlapped. Now "Weapons", "Welcome!
  How can I help you?", "Sell", "Quantity", "Equipped", "What item would
  you like to sell?"; descriptions with lines of 28 letters.
- Found while testing: a freeze at power on (the window colour is 0 there:
  a division by 0), fixed before any release.
- Checked (build 1C23885F): Status with five characters and states, level 99;
  every field menu, Extra, load, save, the gauges, tutorial and loot menus;
  shops: weapon and armor buy, item buy and sell, magic opened and left,
  5 gil; each frame
  while the cursor moves (no flicker); suite 16/16 with the menus' pictures
  renewed; make check.

## R4: the gradient in the field's and the battle's windows (2026-12-21)
- As Advance (its dialogue and first battle captured and read row by row):
  each window has the whole ramp, fitted to its height, not one across the
  screen. ex/grad_u.asm: dialogue at the top and the bottom, map titles, the
  inn's gil and yes / no; battle's message window and its lower windows and
  lists. From the Window Color setting, by the same maths as the menus.
- Hdma that writes cgram: channel 0 in the field, 4 in battle, the nmi's own
  dma channels, set up after its last dma. Battle text has 4 palettes: one of
  the 4 colours a line, in turn.
- The field's nmi can end at line 8-18 of the picture (a page of text
  cleared): the hardware has started its channels by then, so channel 0 is
  also started by hand ($4308, $430A) at the right row. Without that the
  window was flat for a frame at each page. Whether a channel enabled in
  mid-frame sends its data on the first line is not certain on every console:
  the code looks and corrects. Not tried on a real console.
- Off while a fade or a flash changes the palette, and in the credits.
- The inn's gil window said "gil" in Japanese: "Gil" (tools/gba_yesno.py).
- Checked (build 79252195): every frame of the opening's dialogues with
  portraits (no flat frame), inn, map title, item list, messages, back
  attack, a green window colour, the final battle and the prophecy; suite
  16/16 with the opening's and load's pictures renewed; make check.

## Vehicles, the battle's speed, "MISS" (2026-12-21)
- test/vehicles.py: the same steps in the Japanese game and in Ultimate, ten
  cases (every vehicle; forest landing, sailing, diving to the sea floor and
  back): every change of map, position and vehicle table in the same order,
  no frame apart. The table: $0ADD, 4 bytes a vehicle.
- Found by it: the airship dropped a frame now and then (29 in 21 s flying
  down). The achievements' check, one a frame, counts the bestiary (323
  entries) or the chests in one go, and the view from the air leaves no time.
  Now it waits while the party rides on a world map (ex/achieve.asm); nothing
  is lost, all is checked on landing and when the list opens.
- Found while comparing summons: the battle's gradient (build 79252195) slowed
  battles, 1-4 % in most, 19 % in the desert's Water Scorpion fight. A pass of
  the battle loop takes just under 2 or 3 frames, and the hdma's part of each
  line pushed many into one more. The battle's nmi now runs in fast rom
  (BtlNmiFast_ext, ex/grad_u.asm: a wrapper around _c119ea; header $31), the
  loop itself in slow rom as before. Frames per pass, the original / now, in
  the same fights: 2.30 / 2.35, 2.14 / 2.14, 2.43 / 2.34.
- Both are now in the suite: battle_speed, airship_speed (18 cases). They fail
  on 79252195.
- "MISS": the Japanese sprite was two tiles of battle_sprites1; Advance's are
  read from its rom (tools/gba_miss.py).
- Not changed: a map change takes about 5 frames more than the original's 98
  (measured on two maps).
- Checked (build 6A1AB154): the above; the 15 summons and 54 white, black and
  time spells with the gradient; suite 18/18; make check.

## The shop's dance and marks, spell names (2026-12-21)
- The user asked whether the shop's characters react as in FF6. Advance's do
  (captured by pointing its "Boko, wait here" event at a shop): in weapon and
  armor shops who can equip the item dances and shows a mark, up, down or
  equal; the others stand, with no mark.
- ex/shop_u.asm. The dance is the original's raised arms after buying ($750F,
  17 frames each pose: also Advance's time), now while choosing too. The
  marks: sprites 24-27, tiles and colours read from Advance (tools/
  gba_shop.py), up and down moving 3 pixels every 28 frames as there. The
  SNES's step forward stays, so they are at the right of each character.
- The rule is Advance's code (0x080520E0): attack, or defense, against the
  piece in its place. One weapon in hand: that one; who can use two ($0521 bit
  0): the weaker hand, an empty one 0. Brave Blade and Chicken Knife in hand
  count with the battles fled ($09B5).
- Spell names: the tables have 5 letters, and a table gives the full name of
  each short form. "Blzzr", "Thndr" and "Poisn" were two names each, so the
  lists and the magic shops showed Blizzara, Thundara and Poison for Blizzard,
  Thunder and Poisona. They have their own forms now, and the build stops
  when two names share one.
- "Spellblade" is 41 pixels wide, a battle command has 40: "Spellbld.".
- Not ported: Advance's second description line made from a weapon's
  properties ("Can be used two-handed."), and its Held / Equipped counts beside
  the list (the SNES shows them after choosing the item).
- Checked (build 81911CD3): 288 marks in weapon and armor shops with random
  equipment against the rule computed apart from Advance's tables; buying,
  too little gil, going back, selling, item and magic shops, leaving; suite
  18/18; make check.

## R4: a third palette for the battle backgrounds (2026-12-22)
- FF4 Ultimate's newer palette fit (2026-12-18) gains 3-5 % here; a third
  palette gains far more: error with all the tiles 8.3 with two palettes, 5.4
  with three. No formation of the 639 uses more than three of the monsters'
  four palettes and none uses BG palette 7, so there is always one free.
- The third is BG palette 6, or 7 when a monster uses 6 (89 formations).
  Palette 7 is also that of the toad and mini figures and the Doom count: in
  those 89 they are drawn in the background's nearest colours (BBGPal7_ext).
- The effects on the background's colours (turn, white, fades, restore) do the
  third too (BBGTurn_ext, BBGWhite_ext, BBGFade_ext, BBGRestore_ext). The
  game's fade never lowers blue (_c17ffe does not keep the result): the same.
- Checked: all 31 backgrounds in play with both places of the palette; white
  and black magic and the summons against the build before, frame by frame;
  the third palette through three summons' fades. (Syldra's storm turns purple
  and brown every 4 frames, in both builds.)

## The title's menu, the letters' shadow (2026-12-22)
- As FF6 Ultimate (the user's request): over the title's logo "PRESS ANY
  BUTTON", then New Game, Load Game and Extra, the last two grey without a
  saved game (ex/title_u.asm; words in Advance's dialogue font and its hand,
  tools/gba_title.py). Sprites 0-15 of the title's cutscene, tiles $180-$1ff;
  sprite palettes 2 and 3 are kept and put back for the staff roll, which
  plays if nobody presses. New Game starts at once (without a save the SNES
  played the staff roll first); Extra opens without showing the load screen;
  B in both comes back, on the same choice.
- The cutscene's program is unpacked to $7f:8000 and holds a fixed address
  ($c500, its nmi): what the hooks added is taken from two routines not used
  any more, and the rest stays in place (.res).
- The letters' shadow was the SNES font's grey ($39ce, $2108 on grey text);
  Advance's and FF6 Ultimate's is black. Now $0421 in the menus' and the
  battle's text palettes. The icons used that grey as a colour: the mostly grey
  ones are drawn inverted (tools/gba_small_font.py); black magic stays dark.
- "Greyed out" in the main menu (Job, Ability, Save) was as Advance's; with the
  black shadow it reads as such.
- Tests: the scripts press through the new title (Start, A). The suite's menu
  pictures renewed: every changed pixel is a shadow's or an icon's.
- Checked (build 87C8C1F2): the menu with and without saves, every way in and
  back; the staff roll against the build before; suite 18/18 (5 at once, 13
  after renewing pictures); make check.

## Play-test: the exit of the Bestiary, icons, the hand, L and R (2026-12-22)
- Leaving the Bestiary, the Music Player or Extra (from the title) and the
  Achievements, "Battle Mode", "R 0 G 0 B 16" and "Set time flow of battle."
  were drawn over the screen for the last two frames of its fade out: these
  screens borrow Config's window (state 9) and let Config's text be drawn again
  (CFG_EX) before the fade. It is cleared now only when the menu opens its
  next screen, with the screen off (ClearSaveShow_ext, from _c2a06b).
- The icons were black where the SNES font has grey: Advance's have white, grey
  and the shadow, and a 2bpp tile over the window has room for two. The item
  and magic icons are now Advance's shapes in solid white with a shadow on the
  outside only; the three orbs keep their inner lines (gba_small_font.py).
- The hand's shadow on the floor (in the SNES's and Advance's) is black and read
  as a hole in the window's frame: taken away, the hand's outline closed below
  (tools/hand_sprite.py for the menus and battle, gba_title.py for the title).
- L and R show the previous / next character in Equip (commands and slots, not
  while picking an item), Status and Magic (the kinds): MenuPad_ext. Absent
  characters are passed over, and in Equip and Magic those the main menu
  refuses. Not in Equip opened by a job or ability change.
- "Left Hand" with a two-handed weapon is grey to its end (5 cells, not 4).
- In game, FF6 Ultimate and Advance have only the Bestiary (Config's last row),
  with the Music Player under the title's Extra: the same here already.
- Tests: exit_bestiary, exit_color, exit_achievements, exit_extra (every frame of
  the fade; the last two fail on 87C8C1F2), lr_equip, lr_magic, lr_status.
- Checked (build B719C5F4): suite 25/25 (12 at once, 13 after renewing or adding
  pictures: every changed area is a hand or an icon); the Music Player's exit
  on both builds; L and R with one character, one KO'd, from the slots; the
  hand in battle, the shop and the title; make check.

## The achievements' icons (2026-12-22)
- As FF6 Ultimate (the user's request): five a page, each with a 24 x 24 medal
  around art from the game, in colour when unlocked, dark grey when not.
  tools/gen_achieve_icons.py makes the 95 at build from the user's ROMs
  (never committed): the SNES's battle sprites (heroes, jobs), field sprites
  and vehicles pixel for pixel, Advance's monsters shrunk and three cuts of its
  portraits; the coin, the piano and the chest are drawn in the tool. The rim:
  red, gold for the two masters, and bronze, silver, gold, platinum (violet for
  level 99) for the steps of a series. assets/achievements/NN.png (untracked)
  takes the place of an icon.
- ex/achieve.asm: a page's tiles (1440 bytes) go to the one of two areas of the
  sprites' tiles that is not shown, in a frame of their own (AchTiles, from
  GradNmi_ext); the sprites, palettes 1-5 and the text then change in one
  frame. The party's tiles that were there come back with the main menu.
- Data: segment ach_icons, $eb1000 (33440 bytes).
- Checked (build 6F0F1D02): the 19 pages with all unlocked and with 34; every
  frame of moving and turning pages (each turn is one change); the main menu,
  Job, Equip and the field afterwards the same as after Config; suite 26/26 (24
  at once, the redesigned screen's two after renewing pictures); make check.

## The prologue in time with its music (2026-12-22, the user's report)
- From New Game to the meteor one song plays (the Opening Theme, event 38) and
  the scenes run by themselves. In build 6F0F1D02 they ran 1127 frames (19 s)
  late from the take-off on. Every step of the script took the original's time
  except three dialogues that close by themselves: 22, 23, 24 (1023, 660 and
  530 frames for 467, 316 and 304).
- Two causes. The English text has 8 pages where the Japanese has 4, each with
  its pause. And the pauses were too long: Advance's codes $0BA-$0BD are 1, 2,
  3 and 4 units of 64 frames (measured on Advance: $0BB 128 frames, $0BC 192),
  the importer had 1, 3, 4 and 6. This also stretched 28 other dialogues, most
  of them in the last battle's prophecy and the epilogue.
- Now (tools/gba_dlg_import.py): the right units, which give the Japanese
  totals nearly everywhere; PAGE_WAITS sets the castle's pages and brings the
  last battle's and the epilogue's to the Japanese totals. The castle's pages
  keep about Advance's pace: 450 frames come from the scene's idle waits
  (tools/gba_events.py, EVENT_WAITS).
- Advance itself is late here: it kept the SNES's script with its longer text.
  The SNES is the measure.
- Event 588 (Bartz's childhood) waits for a key on every page, as Advance.
- Checked (build 79D35DA6) against the original from the song's start: the
  take-off 5589 frames (5588), the ship 8410 (8408), the shrine 11065 (11071),
  the meteor's sound 13579 (13579), the next song 13853 (13853), the end of the
  scene one frame apart; the epilogue's event 330 within 20 frames of 6300.
  Suite 27/27 with the new case prologue, which fails on 6F0F1D02; make check.

## Play-test to the Wind Shrine (2026-12-22, build 30)
- "Other gained a level!", "Items gained a level!": Advance's codes $0C4 and
  $0C6 were swapped in tools/gba_battle_text.py (the character and the ability
  of the messages after a battle). "Gained <ability>!" showed a character's
  name. All the variables of the 99 messages and the dialogue compared with the
  Japanese ones: only these; the tool now checks them.
- Main menu as Advance's: Job and Ability in a window, the rest in another, and
  Order the size of the first (it lay across the list). The list's left edge
  was hidden: the clip of the party's side started at tile 24, the window at
  23. Rows packed in the tilemap and spread by MainScroll_ext, 14 lines each.
- Names after an item or magic icon start 2 pixels further (V_ICON, menus and
  battle); a full name that only fits without the gap keeps what is left of it.
- The ATB gauge (and Config's): its grey frame had become black with the
  letters' shadow. Now a light rounded frame, a solid bar. (Said here to be as
  Advance's; it was not: see build 33.)
- The small "HP" label in battle is gone, as in Advance (it touched the digits).
- The prologue's music, reported as still early: the sequence pointers inside
  the sound chip were logged in the original and in Ultimate (New Game at once,
  and after a long wait on the title), from the song's start to the forest:
  the same positions within one frame for 12800 frames. The title shows the
  build's number from now on, to know which ROM a report is about.
- Checked (build 30, 66C5BE2B): a won battle with four levels, four job levels
  and four abilities gained; the hand on the menu's nine rows, Order, an early
  save's grey rows; Equip, Items, Magic, a shop, Window Color, charging gauges;
  suite 28/28 (22 at once, six after renewing reviewed pictures); make check.

## Straight lines on the battle floors; New Game's stray song (2026-12-22, build 31)
- User, build 30: the prologue's music is in time; the lines of the Wind
  Shrine's floor "get a little twisted towards the bottom". Advance's pictures
  are 136 lines and the SNES's field 160: they were stretched straight down, and
  the row repeated every six made a step in every slanting line. Now each new
  row is made from the rows it covers moved sideways along the picture's lines
  (tools/gba_battle_bg2.py: slant, stretch), for all 32 backgrounds.
- In crowded battles the background has fewer tiles and the faint joints of dark
  floors were the first thing given up: lines now count apart from the colours
  when tiles are shared (lines, LINE).
- After New Game the load screen's song started and was cut two seconds later
  (the SNES always goes through that screen): not played now (TitleSong_ext);
  Load Game and Extra have it. The case prologue listens for it.
- Checked (build 31, CFA2C7C0): the 31 backgrounds in battle (eight with straight
  lines beside build 30, with one kind of monster and with three); New Game
  silent until its song (the case fails on build 30), Load Game's song as
  before; suite 28/28 (the opening's picture renewed: its background); make
  check. The ripple of backgrounds 26 and 29 is an effect, in build 30 too.

## Audit of builds 27 to 31 (2026-12-22, build 32)

Asked by the user ("Audit all work done"). Every code change since build 26
was read again (git diff e1d789f..f388c77) and its neighbours played, with the
original beside it where the original has the same screen.

Faults found and fixed:

- **"Achievements" half grey where saving is not allowed** (builds 30-31).
  _c2cfdc greys Save with _c2d6dc, count 3 and mode $01: the row and the row
  above it (the Japanese dakuten row). Since build 30's packed rows the row
  above Save is Achievements: its first three cells went grey. Mode $81 (the
  row only). Test `menu_nosave` (state ng_lenna, the menu's tilemap at
  $6360/$63A0): fails on build 31, passes on 32. The three battle faults
  below have picture tests (`battle_hands`, `battle_magic`, `battle_popups`):
  each fails on build 31.
- **Battle Item window, the row of the weapons in hand**: its labels were the
  Japanese "migite"/"hidarite" kana codes, which Ultimate's font shows as
  stray marks (since the first builds; nobody had opened that row). Now
  Advance's "Right Hand" and "Left Hand" (texts 4336/4337, tools/gba_names.py
  -> build/gba/btl_hands_u.inc; "Right Hand" goes as its 9-cell short form and
  is drawn in full through VwfLongTbl, as a run joins two words in 9 cells).
  The script _d83016::_4 is 11 bytes longer: bank $D8 is full up to the NPC
  switches, so it sits after them (segment btlgfx_data4b, $D8E080; ptr_tbl
  takes any place in the bank; the area is blank in Ultimate), and _c143ce
  writes the weapons at + BTL_HANDS_LEN - 9.
- **Small "MP" over the battle Magic window's numbers**: touched the taller
  digits, as the party window's "HP" did (taken out in build 30). Its three
  label tiles are blank now (BtlLabelTiles, gba_names.py).
- **The Defend and Row pop-ups** (right and left of the commands) read
  "D e f ." and "R o w", a letter a cell: they are BG2 tiles copied from the
  8x8 font at battle start (BtlLabelTiles). gba_small_font.py draws Advance's
  "Defend" (text 2940, 4 tiles) and "Row" (2939, 3 tiles) as the proportional
  fonts draw them, into spare codes (ff5u_charmap.LABEL_CODES: the three
  the "HP"/"MP" halves had, and $47-$50, no letter's; asserted). The MP box's
  "U s e s  M P" the same way ("Uses" 4 tiles, "MP" 2).
- **Spell list, third column**: the MP box (BG2) covers the cells after a
  name's five, blank on BG3, so a full name ran under it: "Thundar" and half
  an "a". ConvertRow tries a run that starts at cell 17 after an icon in five
  cells first, with less of the icon's gap and the last spacing column under
  the box: "Thundara" (1 pixel of gap) and "Thundaga" (none) are whole. Of
  the 87 spells only "Catoblepas" (45 pixels) is still wider and runs under
  the box as before.
- **Battle text cache** (vwf_battle.asm PlaceRun): a drawn run is found again
  by its text's hash; since build 30 the same text can be drawn 2 pixels to
  the right (after an icon). V_ICON is part of the hash now. No wrong picture
  was seen: no name is drawn both ways today.

Checked, nothing to fix:

- Order: two characters swapped through the new two-window menu, the party's
  data ($0500-$063F) equal to the original's after the same presses.
- The tutorials that open the menu (event command $DC; events 1047, 1610,
  1611): the menu's pictures as before beside the original's.
- L and R: nothing happens in the item list, Job, Config, or an equipment
  list; R held for 360 frames in Status changes the character once.
- Icon gap: all 286 names with an icon (items, magic, attacks) still fit
  their cells with the 2 pixels.
- Scene timelines beside the original (event pointer by frame): events 670,
  1842 and 527 within 10 frames. Event 323 (the poem of the Void) is 212
  frames longer: Advance's English poem has more lines to scroll than the
  Japanese one; its song is still playing when it ends ($B9 of the sound
  chip). Left as it is.
- New data at $D8E080 and scratch $317BE0-$317BEB, $317B34-$317B37: no other
  use (map file, grep).

Not a fault of these builds, seen while looking: the other 60 `.if LANG_EN`
blocks without an Ultimate branch are name lengths and layouts, where Ultimate
keeps the Japanese ones on purpose; the 14 with data were each read ("PAUSE",
"MASTER!", the character names, the menu text and the label tiles have their
Ultimate source; only the hand labels had none).

## The ATB gauge as Advance's (2026-12-22, build 33, the user's report)

"Atb bars still look weird". Build 30's gauge had been drawn without Advance's
beside it. Set beside it now (a battle of the GBA game, pixel by pixel), its
faults: black inside instead of the window's colour; when full, the frame's
top and bottom went yellow and its ends stayed white; a solid thick bar; a
line lower than the numbers.

- Advance's: 7 lines, a thin grey frame with round ends that never changes,
  the window's gradient inside, a bar of 3 lines (white between grey), and
  once full one yellow line. tools/battle_gauge.py draws it (28 pixels of
  bar; Advance's 32 do not fit between the numbers and the window's edge).
- Grey, white and the window's colour in one 2bpp tile need a palette without
  the letters' black: bg3 palette 3, which no text of the battle uses (every
  tilemap cell scanned through battles, summons, spells). Its colour 1 is the
  gradient's (it was already one of the hdma table's four), 2 the grey, 3 the
  bar's. White or yellow is set for each gauge by the same hdma table: one of
  palette 3's turns in the gap between two gauges (gr_ramp_cmd, ex/grad_u.asm).
- The "on whom" window's rows are 8 lines lower, past the next such turn: its
  colours go one entry later. The nmi sets the entries (GrBar) when a gauge
  was drawn (BtlGauge_ext) or the window changed (hofs of line 178, $7EB300).
- The tiles go over the font's in the battle's vram only ($0A-$0C, $50-$51,
  $CC, $D0-$D1, $F6-$FE), so Config's colour gauges are as before.
- GrBar must return with b = 0: with it left at the colour's high byte the
  first battle of a new game crashed (found by playing it, not released).
- Checked: party of 1, 3 (a gap in the middle or first) and 4; three summons
  and a black spell (palette 3 and the gradient never change); gauge off in
  Config; both windows every 2 frames through opening and closing. Test
  `battle_gauge`.

## Advance's L and R tabs (2026-12-23, build 34)

Asked by the user. In Advance the shoulder buttons are drawn as shaded tabs on
the window's top corners wherever they change the character (looked at in the
GBA game: Magic, Equip, Status, Job, Ability), in the lists too and with one
character. Ours do so in Equip, Status and Magic (MenuPad_ext), so the tabs
are there (MenuTabs_ext, ex/menu_u.asm); not in Equip after a job change,
where L and R do nothing.

- tools/gba_buttons.py takes them from the block the shop's marks are in
  ($3ECF48: L $188, R $208, their shadow $388), the shadow joined to them, in
  the hand's palette (its greys are within 3 of 31 of Advance's).
- Sprites 6 and 7, tiles $24-$27 and $34-$37 (blank in the menu's sprite
  tiles; loaded with the screen off when one of the three opens).
- The menu leaves its unused sprites (over 100) at 0, 0. A line shows 32
  sprites and 34 tiles, and past that drops the FIRST ones: the tabs never
  showed, and the hand lost its top 2 lines in Magic. On these screens they
  wait at y 240 now (TabsSprites).
- "On whom" (_c2af91) clears sprites 0-23 on the way back: MenuTabsBack_ext.
- In Magic the tabs are 2 lines higher: "White" is right below.
- Bank $C2 has 24 bytes left; the padding in _c2a33a went.
- Checked frame by 10 frames beside build 33: Magic with a spell cast and back,
  and after these screens the main menu, Job, Ability by a job change, Item,
  Config, Save: the only differences are the tabs and the hand's top. Parties
  of 1, 2 and 4. Test `magic_whom`; the tabs are in the pictures of menu_magic,
  menu_equip, menu_status and lr_*.

## L and R in Job and Ability (2026-12-23, build 35)

Asked by the user. As Advance (tried in the GBA game): L and R show another
character and the tabs are there, until a job or an ability is changed; then
the tabs go and L and R do nothing until that character's equipment has been
seen to (the original's path: Job, Ability, Equip, the main menu).

- MenuPad_ext takes menu states 3 (Job: cursor part 6, no job picked, $6F 0)
  and 2 (Ability: part 4, the slots). Who can be shown is the main menu's rule
  (_c2b429): not down, stone or a frog; for Ability someone who learned one
  ($08F3 + character).
- JobChanged_ext, AbilChanged_ext set $2D11, $2D12 as the original and move the
  tabs out of the picture.
- Checked: an ability and a job given after R leave $0500-$0AFF as the same
  change through the main menu in build 34, and touch only that character;
  browsing all four changes only what opening Job changes (the current job's
  points copied to its entry); a member down and one without abilities are
  passed over. Tests `lr_job`, `lr_ability`.
- A blue line down the left edge of Ability, the original's: its window table
  (_c3acce) had 0-0 above and below the list, which is column 0, not nothing.
  1-0 now. No other menu screen has one (columns 0 and 255 of every picture of
  the suite).

## Advance's A "More" and B "Back"; Status's second page (2026-12-23, build 36)

Asked by the user ("add the A and B button pictures"). In the GBA game A on
Status changes the bottom window for the equipment, what can be equipped and
its weight, and "(A) More" says so; "(B) : Back" is on Equip's help line while
its commands are chosen. Ours had no second page (A did nothing), so the page
was made with the button.

- The page (StatPage2, ex/menu_u.asm): the five slots with their full names,
  "Both Hands" and a grey other hand as on Equip (_c2cac8's rule), the icons of
  what can be equipped (also for who has a captured monster, whose first page
  shows that instead), the weight where it was. L and R keep the page, as
  Advance; the main menu puts it back to the first.
- Both pages are kept once drawn: their cells change places with a block past
  the second layer's visible rows ($7E:6900, StatSwap), inside what the
  proportional text's sweep reads, so the letters' tiles stay. A flip takes 3
  frames (redrawing took 46, with the top window's text broken for 6).
- The second layer begins at 128 on the first page; on the second at 144
  beside the icons and 152 below (StatMask, StatWin1U's copy at $7E:7209), for
  12 icons on the right and the longest names on the left.
- The buttons are sprites 3-5: Advance's pictures with the word drawn in its
  menu font (gba_buttons.py), tiles $4C-$4F, $5C-$5F, $6C, $6D, $7C, $7D.
- Room: the title's, the tabs' and the buttons' pictures are in the
  achievements' icons' segment now (bank $E0's code had filled up to the
  dialogue); the page's scripts are at the end of menu_tilemaps (28 bytes left
  before the palettes).
- Checked: 20 flips end on the first page's exact picture; every frame of a
  flip; the longest item names; a Freelancer's 12 icons; Equip after a job
  change; the party's data untouched. Tests `status_page2`, `equip_back`.

## Check of the new sprites and effects (2026-12-26, build 36, no change to the ROM)

Asked by the user ("did you check all new sprites and spell effects?").

- **Monsters.** All 495 used pictures against Advance's (0x130790): the same
  pixels, but for Enuo's 17th row and the two parts of Neo Exdeath and the
  tree, cut differently, and three with 9 pixels fewer. The new designs have
  Advance's colours; SNES monsters keep the SNES's, which Advance made
  brighter (0.06 of 1 on average, none darker, no other hue). In battle: the
  110 formations in use of $200-$27E, each monster's picture found on the
  screen pixel for pixel (Enuo 92 %, the missing row; hidden forms and one
  back attack, mirrored, looked at).
- **Jobs.** The four jobs of Bartz, Lenna, Krile and Faris: no tile of
  Advance's sheets is lost; in battle all 16 stand pixel for pixel, with the
  poses of attack, casting, weakness, KO and victory seen.
- **Effects of the SNES game** (test: every attack $12-$F1 cast in the
  original and in Ultimate; oam, attack tiles and palettes recorded): 206 of
  them and the 15 summons ($80, $81, $DE, $F1 have no effect in either) draw
  the same pictures. Different on purpose: the hand (its shadow) and "Miss".
- **Advance's new effects are not in Ultimate.** The table of effect records
  (SNES $D838EC, 5 bytes) is at 0x118858 in Advance, 8 bytes each: graphics
  type and index, palette, script, script's high byte, start function,
  sound. Equal to the SNES's up to $1AE, but for $F3-$FF (Dark Arts,
  Predict's ranks: empty in the SNES, so Ultimate shows nothing) and six
  sound or function bytes; $1AF-$1FC are 78 new effects ($1BF the caster's
  of Dark Arts, $1EE and $1EA Open Fire, $1F4 Bladeblitz, $1F5 and $1BE
  Predict, $0FF Condemn; Oath's demon casts an SNES attack, $0B6 seen in
  both games). Ultimate plays $082 for Condemn, $013 for Predict, no effect
  but the attack's for Open Fire, Bladeblitz, Finisher. They use scripts
  $106-$17F and mostly new graphics. The SNES's scripts are in Advance byte
  for byte, in the same format (around 0x1137xx), so the new ones can be
  ported as scripts. The loader takes the id in r0 at 0x08004348.

## Advance's battle effects: the Dark Arts (2026-12-26, build 37)

Asked by the user after the check above ("Go"). Not imitations: Advance's
scripts, routines and pictures, in the SNES's effect engine.

- **What Advance added** to the engine (its code keeps the SNES's order and
  variables, so each routine has its place): scripts $106-$186; the script
  command $BC n (58 small routines); start functions $3A-$3F; pictures made of
  sprites placed one by one (449 past the SNES's 1397) with tiles of their own
  for each script, up to 239; palettes of 32 colours. A script may go on past
  $FF: $F6 $0F takes the party's attacks to that second half.
- **tools/gba_effects.py** joins the SNES's records and scripts with
  Advance's, and makes the pictures 8 x 8 and 16 x 16 sprites with their tiles
  in sets. tools/gba_effects.json holds numbers measured in Advance: the
  threads each start function leaves, the pictures an effect shows, and which
  of them share a set. Places on Advance's screen are 8 to the right and 40
  down on the SNES's.
- **ex/effect_u.asm** has the routines. An effect's tiles have 128 places
  ($7000-$77FF), four units; a set takes one or two (or all four, loaded
  first) and is sent when a picture needs it, through the game's queue.
- Limits: 52 sprites at once and 128 tiles. The pool (Evil Mist), the ice
  (Deep Freeze) and the great pillar (Doomsday) have their nearest tiles
  merged; the pillar loses its top while many crescents show.
- Under the pool the monsters keep their priority when they change colour
  ($BC $3B, not Advance's: the SNES's $EE takes it away).
- The caster's sparks (record $1BF) play before $F3-$FC.
- Checked: each thread's pictures and places against Advance's, step by step
  (the same but for random places and the way back to the caster, which
  depends on where he is); the party, an enemy and a back attack as the
  attacker, two targets; cast from the menu; the frame's time (the top black
  band on every frame of Doomsday and Hellwind as in an SNES summon); the
  SNES's effects again in both games (210 of them, the same pictures). Tests `dark_arts`, `dark_arts_load`.

## Advance's battle effects: its new commands (2026-12-26, build 38)

The rest of Advance's own effects, the same way.

- **Which effect plays** was read from the callers of Advance's effect player
  (0x8019CEC): Condemn $1E1; Predict $1F5, then $1BE; its outcomes, table
  0x12CFA4 ($1D3-$1D6, $1FB, $1D8 and then $1D9, $1DA-$1DD); Open Fire by shot
  ($1EC-$1EF, whose scripts go on to $1E8-$1EB); Bladeblitz $1F4, each hand;
  Finisher by character, tables 0x12CFB8 and 0x12CFC2 (light $1F6-$1F9, blow
  $1F0-$1F3, end $1FA); Combine by ammo ($1E4-$1E6, going on to $1BB-$1BD),
  then by shot, table 0x12CEE4.
- **The queue's command $FC $0B** (Advance's type $20): effect $1AF + n, with
  the ones that follow (EffPlay_ext). UltSetEff puts it in the queue.
- **Script command $BC n is 1-based** in Advance's table (0x8004D94 + 4n).
  $17-$32 and $38-$3A are new here; $38/$39 are the SNES's shake ($81) and $3A
  its wave ($84). $37 stops Advance's sound players: nothing to do here.
- $87 $05 (a place on the enemies' side) is Advance's: the SNES has $00-$04,
  and jumped into data.
- **All of Advance's scripts ($106 on) draw with Advance's tiles**, also those
  whose pictures the SNES has: their graphics numbers mean nothing there. An
  effect with no picture has an empty sheet with one entry (the search needs
  one).
- Predict's wheel (104 x 104 pixels in three positions, 66 sprites and 256
  tiles each) is made from a quarter (upright) and a half (turned; mirrored for
  the third), each sprite in one palette: 45 sprites, 114 tiles.
- The comets ($1D6) use Meteor's start function, which loads the damage
  numbers' colours over the effect's and tints red: both kept from them
  (EffMeteor_ext, EffTint_ext).
- **Finisher's dash (build 40)** is the SNES's own: Advance's routine is that of
  the Samurai's Slash (_c19be3) with another effect in the middle.
  EffPlay_ext calls it with the queue's number $13 (its sound and pose), and
  EffSlash_ext gives the blow's effect there.
- The middle of Predict's wheel is Advance's as it is, in the three positions
  (the mirrored one had two lights on the gem).
- Checked: each effect played and looked at; the six commands from the battle
  menu and the ten predictions through their countdown; back attacks; the
  SNES's 210 effects again (the same pictures as the original's). Tests
  `adv_*` (12), which fail on build 37.
- **Whom an effect is aimed at (build 39).** Build 38 gave every effect the
  action's targets, so Pestilence showed four reapers and the healing after
  Divine Judgment was on the monsters. Advance (0x058968) aims every
  prediction at the party ($A0) and at one target ($80, one picture), but
  Divine Judgment at all four ($F0); Combine's gun at one ($80), its shot at
  all. EffPlay_ext does the same for the time of the effect. Found by the
  user's question; set beside Advance's with a party of four and two goblins,
  its countdown at the last tick (all ten).
- **A set of threads for each target (build 39).** Start functions $3B and $3C
  (the healing after the judgment, eleven of Combine's shots) and $1E2's keep
  the engine's thread for each target and make sets of them (threads 0, 8, 16,
  24 on), each with its script, place and delay. Build 38 had the set of one
  target, as recorded with one goblin; now TargetSets, from recordings with
  one and with four targets. $3B runs its 32 threads each frame and $3C 16 (the
  two were swapped). Open Fire's $1E8 and $1E9 share scripts with two of the
  shots, but start with $3F: the engine's threads only.

## Advance's sounds past the SNES's (2026-12-26)

- Advance plays the SNES's sound n as its song n + 100 (0x80E0224); the SNES
  has 177 ($00-$B0), and all 48 of the new effects' are among them.
- $B1-$BD are Advance's 13 more. $B1, $B2, $B7, $B8: the SNES's system sounds
  ($10/$11/$14, $12, $18/$19, $1F), which are in another list there. $BC and
  $B4: the effects of Hellfire ($064) and Earthen Wall ($066), the SNES's have
  $76 and $1E. $B6 is empty. $B3, $B5, $B9-$BB, $BD: no effect, event or
  constant plays them.
- $B8 is also in event 2005 (before Enuo's fight), as a game sound: $48 B8 is
  now the SNES's $D0 1F 00 (tools/gba_events.py; it was $B5 B8, no sound).
- **$B4 and $BC (build 41)** are scripts for the SNES's sound program,
  sound/sfx_u.inc: a low tone shaken by noise that comes near, and a tone that
  dips and climbs over rising noise, five seconds each as Advance's. The
  script area ($2C00-$47FF) is full to 3 bytes, so they are after the sounds'
  waves ($490E on, 102 bytes); the songs' instruments load where that block
  ends. The biggest song (64) then ends at $D1D3.
- Measured, not heard: both games' sound was recorded (Mesen's WaveRecord, a
  runner of its own) without the music, and loudness, balance and spectrum
  compared every quarter of a second.
- Effect $167 has Advance's sound too ($09, the SNES's had $A1).
- Saved states keep the sound chip's memory: the tests' states play nothing for
  the two; a state made from power-on does.

## Advance's own opening, the ribbon (build 42, 2026-12-27)

Advance plays an opening of its own after the logos when no button is pressed
(107 s); left alone, its title goes on to the SNES title and staff roll as ours.
Found by letting it run; nobody had waited.

- **What it is**: hard-coded, no event scripts. Ten scene lists at 0x12D2A8
  (records: time, op, arguments), captions 5544-5548 (table 0x12D654), night
  palettes 0x3E4840 + 0x108 x k (crystal room, flight, camp fire, house, castle,
  red room, world map), the world's own tiles 0x272CF0 and sea colours 0x13C9CA,
  "Square Enix presents" 0x263340, crystals 0x31745C, meteor 0x254E60, stars
  0x2F592C, sparks 0x318410. The scenes are SNES maps 10, 59, 15, 77, 7, 121, 9,
  the characters SNES map sprites. Song $28, sounds 93 and 2.
- **Here**: `tools/gba_intro.py` works out every frame (from the user's ROMs and
  the measured numbers in `tools/gba_intro.json`) and writes a list of commands
  for each part; `src/ex/intro_u.asm` carries them out: sprites, graphics, scroll,
  brightness through tables, mode 7. At power-on, unless the MSU-1 movie is there.
  The world map and the meteor are mode 7; captions are a layer, or sprites
  where the map has three; the flight's clouds are the map's BG3 at half.
- **Not the same**: the star field (its layout was not found in the ROM: Advance's
  stars, strewn at random), the crystals (sizes in steps of 9 %, Advance scales
  them freely), the haze (light added; Advance blends towards white), the ten
  frames after a part's start while its graphics are sent (black).
- **Room**: 360 KB in what banks C8, CB, CD, E5, E7, EB, EC, F1, F2, F3 and F7
  had left. About 40 KB remain free, in pieces of 8 KB and less.
- **Checked**: a picture each second beside Advance's (its screen colours put
  aside: a pixel is off when its colour stands for another one than elsewhere):
  0 % in the crystal room, castle and red room, under 1 % on the ship and in the
  house; the camp fire scores as Advance's own data does. The song by its notes: it starts
  with Advance's frame (43.8 to 43.6) and has faded out half a second after it;
  the SNES's own tempo is 2.5 % slower.
- **The title's song**: Advance's title plays its song 8, The Prelude, until New
  Game is chosen or the staff roll comes; the SNES's was silent (it loads the
  roll's song at volume 0). `TitleMusic_ext` plays $08 after that load, so both
  songs' instruments are there: the roll's song starts as many frames before the
  logo turns as in build 41 (62-63), the opening's first notes 5506 frames before
  the wind drake's take-off (the same). Not compared: Advance's load screen.
- **Ribbon** (builds 42 to 56; taken off in 57): our own drawing, sprites
  16-51, 16 tiles more, sprite palettes 0 and 1, all put back for the staff roll.
- **Tests**: `intro`, `title` (with its songs), `title_menu`; `prologue` counts from
  the song's first notes (its loading is 24 frames shorter now); the cases from power-on press A at 160.
- **The battle cases' pictures** depend on the start state: a battle seeds its
  luck with the sum of the first 2000 bytes of work ram. With states made
  through the new opening 18 battle cases and the opening (Boko's run) come out
  with other luck; from build 41's states build 42 gives all 19 pictures again to
  the pixel, and in banks C0-C2 only the addresses of moved routines differ. The
  old pictures stay: run those cases with `--states` of build 41 (C2BD5F55) as
  long as that holds.

## The opening: clouds over people, Lenna in bed (build 43, 2026-12-27)

From the user's play test of build 42.

- **Clouds**: the SNES blends sprites with a see-through layer only if they use
  sprite palettes 4-7, and Bartz and Boko had 0 and 1: now 4 and 5, with the
  sprites' bit in the colour math ($2131 = $73).
- **Lenna's bed**: all characters were drawn over the whole map; now as Advance
  has them (its priority 2 -> the SNES's 2): the sheet covers her, the yard the
  ship's crew, all but the one at the bow. She was missing for the scene's first
  23 frames too (the recording's picture memory was a moment old): every frame of
  the seven scenes compared with Advance's sprite list, no other gap.
- `intro` has pictures of both (2294, 3434, 3494).

## The black chocobo stopped the game (build 44, 2026-12-27)

Found by the scripted playthrough: mounting it (event 759, song $1a) hung on a
black screen in builds 41-43, not in the original.

- Build 41's two new sounds made the block of sound effects 102 bytes longer, so
  the music data after it moved. `song_script_41`, `sample_brr_33` and
  `sample_brr_2f` lie in segments of their own and did not, but their pointers
  were counted from the start of the block that moved. Wrong: the instruments
  $1e and $22 (songs $1a, $32, $38) and the song $41. Song $1a asked for 90 KB of
  instruments: more than the sound chip has.
- The pointers now come from those three pieces' own labels
  (`sound_ptr_tbl`, src/sound/song-data.asm).
- `test/music_data.py` compares every song and instrument, through the tables,
  with the original's; `black_chocobo` in the suite plays the ride.
- Dialogue import: a line that ends in a hyphen within a word joins the next
  without a space, and a box too long is split at a sentence's end (14 of the
  2305 texts).

## World map battles came from any region (build 45, 2026-12-27)

Found by the scripted playthrough: Ifrit, Wing Raptor and two Grand Aevis in one
battle beside the Library of the Ancients, over a broken background.

- `EncounterCheck_ext` (Advance's Lure and Read Ahead, since P3b, 2026-12-08)
  kept its random number in $0f. The world map's check has the terrain's offset
  into the battle groups there and uses it afterwards, so the group was a random
  one, at odd offsets even no group at all. The number is in y now. The routine
  is as long as before, so the ROM differs from build 44's in 10 bytes: those
  six and the header's checksum.
  Dungeons do not use $0f and were right.
- Battles forced in 8 places of World 1 with changing random seeds, compared
  with the original's tables: 176 of 176 right (build 44: 3 of 208).
- 18 cases of the suite walk into a fight at a spot whose battle is another one
  now; they are given the battle of before ($19f) and match their old pictures.
- `world_encounter_0..3` in the suite; no other routine of ours in field-main.asm
  writes a variable that the code around it still needs.

## The dialogue's portraits (build 46, 2026-12-27)

Found by the scripted playthrough (Snes9x), from the moogles to Sage Ghido.
New code is in ex/face2_u.asm, a segment behind the others: nothing else moved.

- **First letters lost** ("ogle: Kupo!!!", event 1141). The nmi after a page
  clear sets the text's plane 0 again (3328 bytes, 20 lines); after a page with
  a portrait the map's sprite tiles went back in the same nmi (768 bytes, 5
  lines), and the first block of letters, sent last, missed the vertical blank.
  The tiles go back one nmi later (RestoreLater), and plane 0 is set in two
  halves, lines 1-2 first (FillHalf). Letters sent by line 248; it was 258 of
  261 even without the tiles.
- **Portrait gone at a yes / no question** (event 137). The game writes the
  sprites' window setting of all five rows again whenever it sends tiles of the
  window ($a6). FaceRowsNmi, before the frame's hdma, opens the portrait's rows
  again (only while a window is open: called in every nmi it moved the fights of
  the suite by some frames).
- **A frame of wrong colours at a change of speaker.** Hide put the palette back
  while the nmi could still send FACE_OAM with the old portrait. HideFirst drops
  that copy and hides the sprites before. In the scene at Bal (event 240) build
  45 shows 9 such frames in Snes9x, build 46 none.
- **Bartz's portrait beside Ghido's words** (text 1444). Advance's script lacks
  the end of a box before the hero's "!?", the only such place of 2305 texts;
  the import now starts a page with every new speaker.
- Mesen times the nmi a little differently and shows neither the lost letters nor
  the wrong colours, so the suite looks at their causes: face_letters (the line
  the letters are sent at), face_change (no sprite copy left when a portrait is
  taken off), face_yesno (picture). All three fail on build 45.
  test/dialogue_sweep.py lists whose portrait each name has: one each, but for
  "Old Man" (Galuf and Cid, not named yet).
- Not compared with Advance: whether its portrait stays at the question.

## The story played to the end; two texts, the parade (build 47, 2026-12-28)

The scripted playthrough (Snes9x, one chain from New Game, party at level 99 from
the Wind Shrine on, healed by the script in battle) has reached THE END and the
cleared game's save: World 1, World 2, World 3 with the four tablets and the
twelve weapons, the Rift, Exdeath, the epilogue, the credits. Every scene and
line of the way was looked at. It says nothing on difficulty, and optional places
(Bahamut, Phoenix Tower, the Sealed Temple ...) are not part of it.

- **Two hints named the wrong key.** Advance's text codes $CB and $CC draw the
  control pad's down and left arrows; the import wrote "B" and "X". Cid on diving
  (text 1906: on the sea A, Down, A) and the tip on the rows (text 226: Left in
  the main menu). The Japanese texts say the same keys. test/text_signs.py fails
  on build 46.
- **The ending's parade.** After "LV99-" the English job name ran some 15 pixels
  behind the figure, and "Learned:" began behind its arm. The job has the empty
  line under the level (CreditsHead, credits_vwf.asm), the label starts at column
  19. Case ending_parade.
- Right though it looked wrong: Lenna joins knocked out after Melusine (the
  event's last command, the same bytes in the original); the dark passages of the
  pyramid. The walkable cells of maps 5-511 are all the original's.

## The Sealed Temple to its end, the sea floor (build 48, 2026-12-28)

The scripted playthrough went on with the optional places of World 3: Mirage
Village, the black chocobo, Bahamut, Phoenix Tower, Syldra, the magic lamp, Bal,
Quelb, Gogo in the sunken tower, and all of the Sealed Temple (the shards, the
old man's errand, Grand Aevis, the waterfalls, Omega Mk.II, the dragon, the
prisoner, Enuo, the Necromancer, the six rounds of the Cloister, the way home).
In the temple flag $214 (Exdeath beaten) was set by the script instead of walking
out of the cleared save, and the superbosses were worn down by it: this says
their scenes, doors and rewards work, nothing on how hard they are.

- **The old man never took the Behemoth** (npc 938, event 1956), so the gate of
  the temple stayed shut. Two causes. Catch keeps one byte; Advance keeps two and
  he wants 277, which is 491 here, byte $EB. Advance's number goes to the
  character's unused bytes $46/$47 (CM_WORD, battle-main.asm) and his condition
  reads it there (gba_events.py, adv_ram). And the SNES's npc command $F9 (compare
  two bytes) skipped 4 bytes of 5 when equal, with a 16 bits wide: no script of
  the SNES uses it. Release, its picture and the Status screen use the number
  too, for the 22 of Advance's new monsters that can be caught.
- **Black screen for ever after the Cloister** (event 2054, the switch). Cutscene
  $FD and effect $BF $1B exist only in Advance. The cutscene, the dive from high
  above the world into the sea, is made with the SNES's routines (TempleDive,
  cutscene-main.asm; place and height measured on Advance's pictures). After a
  cutscene the interrupts are off until a map loads, so the event's waits come
  after the map (EVENT_ORDER). The effect itself, the temple sinking onto the
  sand, came with build 50; the empty sea floor was shown in its place.
- **No portraits under water**: on 12 maps (layer setting 6) the sprites are on
  the sub-screen only. In the portrait's three rows the main screen shows them
  too (ShowLoad, hdma channel 7).
- **Mr. Clio's page** (undersea cave) was Japanese in English letters: Advance's
  labels (psychic_stats.inc; "Average EXP", its "Experience" does not fit).
- **Red border round the main menu** on the maps with the trench's tiles: the
  menu's first nmi came at line 17 and the gradient's hdma went on with the map's
  settings into colour 0. On such a frame it stays off (GradStart).
- **Catch as the fourth command** (a Mime): the original's loop that turns the
  command into Release did not stop and changed every $1D of the work ram into
  $1E. The same loop in Release. Fixed in place.
- Right though it looked wrong, set beside Advance: the waterfall in map 529
  stops for one second; only Sprint and the dash together get across.
- Cases temple_home, water_face, clio, cave_menu, old_man, caught_name, catch:
  all fail on build 47.
- Two writes at the start of every battle were enough to make 11 cases of the
  suite run differently (the dice follow the frames). Without them (CM_REL and
  CM_OATH count only when they hold CM_ON) all 11 match their old pictures.

## The other optional places, the ammunition merchant (build 49, 2026-12-28)

Played by script: World 3's inns, all eight pianos and the songs of the bard in
Crescent, Requiem, Swift Song, Mana's Paean and Romeo's Ballad (the sheep that
kicks one over the fence), Surgate's bookcase, the Jachol cave's skulls and Odin,
the Phantom Village's shops, the temple's stone boxes, Omega and Shinryu; of
Worlds 1 and 2 Shiva, Lone Wolf, Lix, three nights in Castle Tycoon, Jenica, the
toad and the gifts in Istory, the hideout and the Wind Shrine, the evening in
Regole, Kelger; the Guardian Tree. Omega, Shinryu and Odin were worn down by the
script; one flag was poked for the last night in Tycoon ($051, the first night).

- **The ammunition merchant's shop was empty.** Shop $35 of the SNES has no goods;
  Advance's has its items $100-$102 (here $79-$7B). It was on the list of P2's
  open entries and left there. All other shops are Advance's.
- **Prices of Advance's items**: the 20 weapons and armor and the ammunition had
  the unused entries' 100 gil. Advance (0x1561D8, 12 bytes: price; the marks of
  an item stand at +8 of the entry before it, checked with all the old ones):
  100000 and "sells for 5" for the 20, 200/500/800 for the ammunition, the medal
  not to be sold. All 256 prices and marks compared.
- **Icons of the same 24 items**: the Japanese names of the unused entries all
  begin with the sword. By kind now (ITEM_ICON, gba_names.py), with an empty icon
  for ammunition and medal, so they stand in line with the potions.
- Not a fault: the room of map 278 with npc 30 has no way in in the original
  either.
- Cases ammo_shop and sell_new: both fail on build 48.

## The temple settles on the sea floor (build 50, 2026-12-28)

- **Event effect $BF $1B** (event 2054, the switch after the Cloister of the
  Dead; Advance's rom, 0x080A847C). ex/temple_u.asm (segment temple_code, bank
  F3), its pictures, colours and step lists read from Advance's rom at build time
  (tools/gba_temple.py). Bank C0 was full: the command and the way back for calls
  into it take 8 of its last 19 bytes (segment c0_tail).
- Every frame of Advance's scene was captured (sprites, tiles, colours) and set
  beside ours. The same: 120 frames of sand, the shadow, sound $AE, the fall in
  128 frames with a bubble every fourth, sound $CA, the dust and the shake, the
  eyes on every other frame, the fade. The dust's steps last a frame longer than
  their list says. Different on purpose: the temple lands at line 88, not 48 (the
  screen is taller), so it falls 13 lines in 16 frames instead of 8, and the
  bubbles start from other places (their own dice).
- The blue distance over the sea floor is made of sprites 96-126 (tile $42,
  palette 4): the scene leaves them alone, and uses the vehicles' tiles ($60 on)
  and palettes 5-7. The world map's nmi is longer than the vertical blank leaves
  for more tiles, so $52 (short nmi) is set while they are sent.
- Afterwards, outside again, sprite tiles and colours are the same bytes as in
  build 49.
- **Leaving the Rift from the cleared game**: played. The last floors do not
  allow Teleport and the library's door leads back into the castle once its boss
  is beaten (both the original's). The warps lead back down to the castle's roof
  (map 497); Teleport works there and brings the party to the airship.
- Not a fault either: the king in Walse Castle (npc 208, map 99). He is gone only
  after he left for the tower.
- Case temple_home shows the scene now (1300-1560); it fails on build 49.

## Battle rules compared with Advance (build 51, 2026-12-28)

- **How**: test/rules_parity.py sets every rule table beside Advance's (items,
  spells, monsters, shops, scripts...). The code was compared by running the two
  games' own routines, SNES and GBA, on the same random characters with the same
  random numbers (interpreters outside the repository): attack types, commands,
  timed effects, Condemn, Predict, enemy targets and conditions, equipment into
  stats, level up, rewards.
- **Faults found, now as Advance**: elements and statuses of armor $D3, $D5, $D7
  and $D9 (their records were not imported; $D7 regenerates the undead and drains
  the others); statuses that stop the new commands (table CmdDisableU); Open Fire
  against magic defense; Condemn's powers 45 and 50 (180 and 200 are shifted down
  in Advance); Cleansing's Stop; Two-Handed only with one weapon that can be held
  in two hands; Vampire not halved; zombie breath misses Undead, Necromancers and
  who is erased.
- **An SNES fault Advance does not have**: with Toad or Mini the SNES then looks
  for Berserk and Protect on the wrong character.
- **Different on purpose**: Calm works on magic beasts, as on the SNES (Advance's
  test is the wrong way round); a Predict element that is absorbed heals once; a
  released monster does not use its owner's element boosts.
- **Silence's seal**: every effect picture of Advance's scripts 0-$105 was looked
  for in the SNES's tiles. One is new: $49C, a round seal where the SNES has a ring
  with a kanji. EffLoad_ext gives script $0C a sheet (tools/gba_effects.json,
  "00c"); the colours stay the SNES's, which Advance kept (palette $19). Segment
  intro_7 starts 256 bytes later to make room. Nothing is shown for a target that
  evades, as before.
- **The same as Advance**: people on the maps, vehicles, world map sprites, animals,
  job sprites (six tiles of Lenna's Dancer differ by 1-4 pixels). 240 effect tiles
  have byte $0A as $0D in Advance, a fault of its conversion, not taken over. Its
  effect palettes are the SNES's, many made brighter for its screen: not taken over.
- Cases adv_gear and silence; both fail on build 50.
- **Suite**: 65 of the 75 cases as before, also on a second machine; in ten battle
  cases pictures had changed and were judged one by one. The battle starts one
  frame earlier than in build 50, so glints and effects are caught in another
  phase: with the frame made up for, the menu and gauge pictures are the same, and
  the work RAM of a battle's first five seconds differs in counters, animation and
  scratch space only. adv_open_fire's damage is the new rule's. Reference pictures
  renewed. Why the battle loads a frame faster was not looked for.

## The achievements checked; the bestiary counts as Advance (build 52, 2026-12-29)

- **Three achievements could not be earned**: Warriors of Light, the whole
  Bestiary, and so the Master. Our count went up as each monster died
  (KillCharacter), by its own id. Four entries never filled: Neo Exdeath (314:
  the entry is his first slot, which never dies, only his four parts do), Enuo
  (323: the entry is another of his slots), and 318 and 319 (their two monsters
  are also in entries 260 and 261, and only the first was kept).
- **Advance counts when the battle ends** (0x080E308C, called where the items
  are tidied): the monster in each slot that was killed, or hidden with no HP
  left; not the ones that fled, were caught or erased; nothing if the party
  fell. Ten battles have rules of their own (495, the last one: any of his
  parts counts slot 0; 599, Enuo; bosses that end a battle by leaving). A
  monster counts in every entry that has it. Ours does the same now
  (ex-main.asm BestEnd_ext, table BestRules).
- **Mechanical Warrior II** looked for one of Omega Mk.II's three forms; he dies
  in the one he has taken. The three superbosses are read from the bestiary now.
- test/bestiary_count.py: Advance's routine and ours, run without an emulator
  (test/thumb.py, test/w65.py) on 1508 battles (639 formations):
  the same entries. test/achievements.py: each of the 94 rules just short of its
  condition (locked), at it (unlocked, and no other with it), the Master with
  all and with all but one, and a monster for each of the 323 entries.
- Real battles in the emulator, the enemies' defences lowered by the script:
  Omega, Shinryu and Neo Shinryu started directly, Omega Mk.II, Enuo and the
  last battle by their events: each entry goes up by one, and Omega Mk.II's and
  Enuo's achievements come on the map afterwards.
- **Suite**: 61 of the 75 cases as before, on a second machine; in 14 battle cases
  pictures had changed. The luck and the frame the battle loads on are build 51's,
  but its first steps come one or two frames apart (moved code; most pictures are
  build 50's again), so effects are caught in another phase and some fights go
  another way. A copy without the new call at the battle's start differs in the
  same cases. Looked at one by one, pictures renewed; adv_predict's enemies last
  now, so that the wheel is always seen.
- **The whole ending** played in one go on that machine: the last battle, "The
  End", the cleared game's save, a fresh boot, the file loaded: both of Neo
  Exdeath's achievements are there (given on the map after loading).
- Of the 95, 85 were unlocked in the playthrough's saves (levels, gil and jobs
  by its party, which starts at its maximum). Couldn't Tell needs a scene in
  Tycoon Castle in World 1 that the story does not ask for.

## Advance's new weapons in battle (build 53, 2026-12-29)

- **They were neither seen nor heard**: WeaponAnimProp's records of weapons $6F-$78
  (Advance's, in the SNES's unused slots) were the SNES's empty ones, with no
  picture, no hit and sound $FF. Found by setting the table beside Advance's (ROM
  0x119848, 12 bytes a weapon, the SNES's 9 first): the other 157 are the same. The
  playthroughs fight with Gil Toss, X-Fight and older weapons.
- tools/gba_weapon_anim.py reads the ten records and their nine colour sets
  ($80-$88; _c1aa1d takes them through AttackPal_ext, ex/effect_u.asm).
- **The picture numbers in those records are leftovers**: Advance has a picture of
  its own for every weapon (pointers at 0x117F78, the hits' at 0x118214) and does
  not read them. Taken as they were, $71, $72 and $74 swung in pieces. Each new
  weapon's picture is the same as an old one's, with the same script and start
  function; that one's number is used ($71 as $58, $72 as $16, $74 as $27, $78 as
  $45).
- The hits of the older weapons: looked at for build 54, below.
- Seen on Mesen and on the Snes9x core. Cases adv_weapons_1, 2 and 3; all fail on
  build 52.
- **Suite**: 78 of 78 cases on a second machine. On the Snes9x core: power-on, an
  old save, the achievements on the map, the last battle and its two kills.

## The sprite, map and sound list closed (build 54, 2026-12-29)

Each compared with Advance itself, by the shape of the tiles where the format or
the colours differ.

- **Weapon hits**: every piece of Advance's is in ours (the arrows of $3F-$46 come
  from the bows' weapon picture). In hit picture $0A (weapons $15, $16) Advance has
  colours 4 and 6 the other way round, and the colours of its own $71 and $72 are
  made for that: their slashes were shaded inversely in build 53. The two sets are
  exchanged for our tiles (tools/gba_weapon_anim.py).
- **Animated map tiles**, the 2-bit ones too, **world map tiles**, THE END: the same.
  Advance's sea floor has tiles 128-191 more, which its tile set does not use.
  Its worlds: 8-bit LZ77 blocks 0x272CF0, 0x27082C, 0x2750F0; tile sets raw at
  0x2793A0, 0x278F94, 0x2797AC (16 a row, 32 tiles wide).
- **Sounds**: the 510 effects, the 167 weapon records, the songs of all maps and
  battles: the same. 54 effect scripts differ in places, distances and tints only.
  Advance's songs 71-78 are variants, an ambient sound, and 77, played by nothing
  that was found.
- **Sound commands of the events**: tools/event_diff.py never listed them. Advance
  stops the running sound effect ($D0 $F2) in eight more events (39, 95, 115, 291,
  1700, 1702, 1735, 1842) before the next song or sound (on the SNES a running
  effect takes voices from the song), and lowers event 350's song. Taken over
  (EVENT_PATCHES). Kept as the SNES: two sounds in 115, the thunder's volume in 921.
  New: test/event_sounds.py, all 1930 comparable events; fails on build 53.
- Seen: the events played on builds 53 and 54 (1700 up to its battle), the stop
  just before the song; the last battle, an old save and power-on on Snes9x.
- **Suite**: 78 of 78 cases on a second machine.

## The final audit of build 54, closed (build 55, 2026-12-29)

No fault that stops the game, loses a save or breaks Advance's content. Its points:

- **Rebuilding (M1)**: a fresh clone gave another ROM. The achievements' texts are
  a third input that no document named, and the build went on without them: it
  stops now and says what is missing (README.md; ACH_NAMES=placeholder builds
  without). `make rip` took the newest romtools; now the commit recorded here
  (c6def63, the one build 54 was made with).
- **test/rules_parity.py (M2)** left out the tables patched at build time. It reads
  all of them now: monsters, weapons, armor, items, spells, equipment types,
  Release, encounters. No difference but Advance's unused placeholders (monsters
  495-501, equipment types 31-63). Eight planted faults of the auditor's, three of
  which had passed: all caught.
- **Silence on four or more targets (L1)**: the fourth seal at once had 4 of its 16
  sprites (the pool has 52). A seal without room is left out now (EffDraw_ext);
  the first one goes when the fourth comes. Case silence_group, six targets; fails
  on build 54. A first version (1E70C438, not handed out) failed adv_future_9 in the
  suite: its test, 6 cycles for every thread of every effect, made Pestilence lose 6
  frames. Found by the frames on which the bubbles draw their random numbers ($e6);
  the same code only moved by 18 bytes changed nothing. Paid for with two needless
  steps taken out of the routine: every draw is on build 54's frame or before it.
- **Documents (L2, L3)**: what is not as in the SNES game or Advance is named in
  docs/release.md, release/README.txt and release/TESTING.md.
- Left: monsters and equipment types above, which nothing uses (L6, L7).
- Seen on build 55: the seals every six frames; on Snes9x power-on, an old save, the
  last battle.
- **Suite**: 79 of 79 cases on a second machine.

## Every menu looked at (build 56, 2026-12-30)

From the user's screenshots: two numbers lit at Battle Speed, the hand beside
nothing on Bestiary, a time window narrower than gil's. The suite had not seen the
first one: its reference picture had it. So every menu screen was opened on Snes9x
and looked at, beside the original's and, where in doubt, Advance's.

- **Descriptions cut (ours)**: tools/gba_desc.py broke lines after 27 letters, and
  the windows have two lines (abilities three): 21 of 26 job texts, 17 item texts and
  6 ability texts lost their end. Now broken by the font's pixels: all fit as on
  Advance. Each line ends with $00 (_c2da16), a long one starts with $1d n; the shop's
  window is narrower and has its own list (ItemDescShopEnPtrs). A text that does not
  fit stops the build.
- **Names cut (ours)**: blue magic in the field's list was cut at 8 letters of the
  short form's 9, and digits split it, so its full name was not found ("AquaBret",
  "Levl 5 Det"); job names at 7 ("Red Mag", "Summone", "Berserk"). In battle
  "Lilliputian Lyric" was "LllpLyric": it has 17 letters, a full name could have 15.
- **Config (ours)**: Battle Speed's highlight was 4 cells wide (_c0f18e); right did
  nothing on "Wait", whose other option is at its right. The hand is left of the
  rows' names and Auto-Dash reads "On Off", as on Advance.
- **Other windows (ours)**: a dark patch beside Shortcut Command Settings' title; the
  hand over the L button in Songs.
- **As in the original, changed**: the time window of the save and load questions was
  a cell narrower than gil's (its mask, _c3ad1f, too); the list of magics hid half of
  the name; the hand lay over Equip's commands; the description's rest showed around
  Ability's End.
- **Left as in the original**: the list's arrow beside "on whom" in Item.
- Bartz's green shoes are the original's: field graphics and palettes and his battle
  palette are byte for byte the same.
- Cursor speed, a direction held for 4 seconds: items 23 steps (23 before), Config 9
  (9), abilities 25 (24), blue magic 32 (34), jobs 17 (21: whole texts are drawn).
- Segment intro_6 starts 256 bytes later (the names' bank was full).
- New cases: config_values, job_text, ability_text, magic_blue, battle_blue,
  save_prompt, shortcut, shop_text.
- A first version (43471586, not handed out) had one more entry in the names' table
  that menus and battle search for every text: three battle cases were a few frames
  off. Taken out again; they match.
- **Suite**: 87 of 87 cases, the references of 12 menu cases renewed after looking at
  each picture.

## The ribbon off the title (build 57, 2026-12-30)

- The user: "just the ribbon should be removed"; the ROM and the documents keep their
  name. Gone from ex/title_u.asm and tools/gba_title.py: sprites 16-51, 16 tiles, two
  sprite palettes, what was kept to put them back; and assets/title_ribbon.txt.
- Seen on Snes9x: rows 0-135 of the title are the original's to the pixel at six
  moments; below them only PRESS ANY BUTTON is ours. The staff roll starts two frames
  earlier (two palettes fewer to put back) and is otherwise build 56's.
- No other text of ours says Ultimate; Advance's dialogues use the word twice.
- **Suite**: 87 cases; 86 as before, and the last picture of `intro` (the title after the film)
  differs by the ribbon and the ripple beside it: looked at and renewed, as those of
  `title` and `title_menu` before the run.

## Config showing before Achievements (build 58, 2026-12-31)

- The user: "When opening achievements config menu shows ip for a frame". The screen
  borrows Config's window: AchOpen (ex/achieve.asm) sent Config's text and started the
  fade in, and the list came after the achievements had been counted: 11 frames with
  Config at a third of the brightness (Snes9x, every frame looked at). The fade now
  starts after the list has been sent (AchFadeIn); it is lit 2 frames later than before.
- Extra opens by the same routine: it was drawn before the fade's first step, so
  nothing showed; it waits too now (1 frame later).
- Looked at frame by frame as well, nothing found: Config, Save, Item, Window Color,
  the Bestiary from Extra, and the way back from those that borrow the window.
- New case: open_achievements (fails on build 57).
- **Suite**: 88 of 88 cases; Snes9x power-on, old save and last battle pass; the original
  still builds as C1BC267D.

## A full bag garbled the Item list (build 59, 2026-12-31)

- Found with the save made for the user (every item in the bag): some 35 rows down the
  names, the title bar and the description were pieces of other texts until the screen
  was left. The menu's text has 278 tiles; 22 names, the title and the old and the new
  description together need more, and PlaceRun then started over (VwfInit_ext) with
  the old text still on screen, so its tiles went to other words.
- Now (ex/vwf_menu.asm): the text about to be covered is blanked and its tiles freed
  first; lines longer than any name (12 tiles) come from the pool's far end, so the
  names no longer leave gaps too short for them; if there is still no room the run stays
  blank, nothing else is touched.
- After tiles were recycled the new ones wait for the tilemap that shows them (V_HOLD,
  6 frames at most; the nmi in menu-main.asm clears it): for one frame the old
  cells showed new letters.
- Checked on Snes9x: six shuffled bags of every item, each row down and up, 38 pages a
  bag against the same page freshly opened: all the same but for one shadow pixel
  beside some names (it was there before). The widest names, 75 rows frame by frame: no
  foreign letters. Equip's lists and a shop's Sell list with the same bag were never
  wrong. All 83 pictures of the menu tour as on build 58.
- New case: bag_full (fails on build 58).
- **Suite**: 89 of 89 cases; Snes9x power-on, old save and last battle pass; the original
  still builds as C1BC267D.
