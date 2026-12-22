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

Model and effort are suggestions, as in FF3 Ultimate: Opus · high for new
engine code (65816 routines, renderers, battle commands, event conversion),
Sonnet · medium for mechanical work (table diffs, porting finished tools,
regression runs).

| Phase | Content | Done when | Model · effort |
|---|---|---|---|
| P0 Foundation ✓ | Disassembly (everything8215/ff5) building the Japanese ROM byte for byte; GBA script decoder; plan | `make check` matches `C1BC267D` | Opus · high |
| P1a Test harness ✓ | Headless Mesen2 harness for the SNES ROM and the GBA ROM (screenshots, RAM pokes, button input, traces), as FF3 Ultimate's `test/` | Both ROMs boot to the title headless; screenshots match | Sonnet · medium |
| P1b ROM expansion ✓ | 4 MB HiROM (banks C0-FF), header, checksum; free banks for new code and text | Expanded ROM plays the same as vanilla (boot, field, battle, menu) | Sonnet · medium |
| P1c Fonts and VWF ✓ | GBA dialogue, menu and 8x8 fonts read at build; new proportional dialogue renderer; VWF for field menus and battle names/lists | English test strings draw in all three places, widths as the GBA | Opus · high |
| P1d Script import ✓ | Control-code map GBA→SNES; names, menu labels, dialogue, battle messages and dialogue, descriptions, map titles imported at build; text relocated to the free banks | Whole game in Advance's English; every entry's choices and variables match the Japanese entry | Opus · high |
| P2 GBA data ✓ | Advance's changes to jobs, abilities, items, spells, monsters, shops and formations (table diffs against the GBA ROM) | Changed tables equal the GBA's; vanilla tables unchanged otherwise | Sonnet · medium |
| P2b Advance's bug fixes ✓ | The SNES bugs Advance fixed, each checked in Advance's ARM code (docs/bugfixes.md) | Only Advance's fixes ported; battle bank layout unchanged | Opus · high |
| P3a Job data ✓ | New jobs as SNES jobs 22-25 (Mime 20 and Freelancer 21 keep their ids, the engine tests them); every per-job table extended (stats, equipment, default commands, innate passives, ability lists and AP, names, descriptions); job levels and ABP saved in the unused $09F4-$0A13; commands to $62 and passives to $A6 (props, names, learned-ability bits: new commands in free bit slots 117+); job screen of 26 jobs in Advance's order | All four jobs selectable (debug unlock), levels and abilities learned and kept across save/load | Opus · high |
| P3b Commands and abilities ✓ | Each new command and passive (Necromancer, Oracle, Cannoneer, Gladiator) ported from Advance's code; the list-menu commands (Dark Arts, Condemn, Predict) and Combine moved to P4, which extends the battle spell lists and items | Each ability used in battle; results checked against the GBA | Opus · high |
| P3c Job graphics ✓ | Battle sprites and palettes, field sprites and menu portraits of the four jobs for all five characters, from the GBA ROM at build | Every character in every new job in field, menu and battle | Opus · high |
| P3d Getting the jobs ✓ | Event command $C6 for jobs 24-25 (Ultimate save block); Advance's job-granting events themselves are in its new content (Cloister of the Dead, Sealed Temple) and come with P5, with its event-script format | $C6 grants every job 0-25 | Opus · high |
| P4 New items, spells, monsters ✓ | Advance's new equipment and items, the Necromancer's Dark Arts, the new monsters (stats, AI, graphics); battle spell lists past 130 entries for Advance's list menus $1F-$21 (Dark Arts, Condemn, Predict), Condemn and Predict with the Oracle's countdown (attack types $82, $83), Combine (menu $22, attack type $85, items above $FF) | All in menus, shops, battle; monster AI checked against the GBA | Opus · high |
| P5 New content (data ✓, play: R2) | Sealed Temple, Cloister of the Dead and its boss rematches, Omega Mk.II, Neo Shinryu, Enuo; maps, events (Advance's script format, docs/gba_map.md), dialogue, formations, chests; the events that give Cannoneer, Gladiator, Oracle and Necromancer | Debug walkthrough of every new map and boss | Opus · high |
| P5.1 Formations ✓ | Advance's formations $200-$245 and monster positions | Each new formation loads in battle | Opus · high |
| P5.2 Maps ✓ | Advance's 35 new maps (512-546): layers (Advance's compression ported, `tools/gba_lz.py`), map properties, exits, event triggers, NPCs, chests (337, 16-bit flags), random battles, titles, for 547 maps (`tools/gba_maps.py`) | Maps load and are walkable, exits both ways, chests 254 and 256, a Sealed Temple random battle | Opus · high |
| P5.3 Event scripts ✓ | Advance's event language translated at build (`tools/gba_events.py`, checked against the SNES events: 1696 of 1940 identical); events 1940-2200, conditions 704-815, NPC scripts 928-1151, 140 new dialogue lines, a third flag bank $02xx, the yes/no-question, Dark Arts and job-grant commands | New events run: a warp tile (map 521), a job grant (Cannoneer, its two lines), flag-guarded triggers | Opus · high |
| P5.4 Access and rewards (data ✓) | Advance's edits to SNES maps (world map 4, Gohn, Sealed Castle, three inns), its changed conditions, its NPC switches; the ammo merchant; English yes/no window. Left: a playthrough into the Sealed Temple and the Cloister of the Dead from a save (flags set by its story events), the one $F2 condition, the Dark Arts fortune teller | The merchant sells; flag-guarded triggers fire; a save reaches each new area | Opus · high |
| P5b Battle backgrounds (32 of 34 ✓) | Advance's repainted backgrounds reduced to the SNES battle screen (`tools/gba_battle_bg.py`): 2 palettes, 208 tiles in VRAM $0800-$0FFF and rows 0-19 of BG2's lower tilemap screens; Advance's are still pictures, so the SNES's animation is off with them; the airship deck (18) and Neo Exdeath (31) stay SNES art | Every background in battle; menu window edges intact | Opus · high |
| P5c Battle menus, full names ✓ | Proportional battle windows with full names (docs/battle_vwf_plan.md: a shadow of the BG3 tilemap converted at each transfer, the 8x8 letter tiles as the pool); BG2 labels in the FF5U encoding. Left for P8: Condemn, Predict, Dark Arts, Catch/Release and Mimic windows with real saves, the ending's credits | Each battle window | Opus · high |
| P6 Extras and menus ✓ (the title's menu 2026-12-22) | Bestiary ✓, Music Player ✓ (the load screen's Extra ✓ 2026-12-21, unlocked by a cleared save; Bestiary there per file and in Config), dash ✓, Advance's Config options ✓, cleared-game save ✓, Achievements ✓ (user request); the GBA menu look: Config and main menu done, the rest moved to R4 below. Quicksave not ported (as FF3) | Each screen compared with GBA captures | Opus · high |
| P7 Movies ✓ (video; audio and real MSU-1 unchecked) | PSX opening and ending through MSU-1 (port of FF3 Ultimate's player and tools; needs the PSX disc) | Both movies play; Start skips; no MSU-1 = normal game | Sonnet · medium |
| P8 Regression and play-tests (replaced by R1b/R6) | Vanilla build kept byte-exact (`make check`); data tables against both ROMs; event sweeps; full play-through | Sweeps pass; your play-through | Sonnet · medium |

Each phase keeps the vanilla Japanese build available (`make check`), so every
engine change can be compared against the original game, as in FF3 Ultimate.


## Reworked plan (audit 2026-12-15)

The audit (Laniker, Claude Projects / FF5 Ultimate, FF5U_audit_2026-12-15)
found the data side complete and well checked, and three gaps against the
goal: Advance's new content never played by the real path ($F2 undecoded:
the Sealed Temple door skips the hordes), the GBA look of menus and dialogue
(portraits), and the endgame. The user's first play-test found a
game-breaking bug that had passed P8 (the field garbled after every battle:
the forced-battle harness path never returned to the field, and a RAM area
was measured in the battle only). So test infrastructure comes first.

| Step | Content | Done when | Model · effort |
|---|---|---|---|
| R1a Test states ✓ | Story-checkpoint state library (prologue, after Lenna, each crystal, Worlds 2 and 3, Sealed Temple door, Cloister, the Rift's last floor, final battle) made by a story-warp tool (flags + party from a real save + map warp + trigger); a converted Advance save for GBA captures | Each state loads and its scene runs | Opus · high (tool), Sonnet · medium (states) |
| R1b Regression suite ✓ | One command: prologue to the first goblin battle and name entry; random battles in a town, a dungeon and the world map with the field checked after each; every menu screen; save/load; one summon of each kind; screenshots against goldens | < 30 min, all pass | Sonnet · medium |
| R1c RAM audit ✓ (2026-12-19) | Every Ultimate RAM/SRAM area measured across field, battle, menu, events, movie and the transitions | Table in docs/save.md, no overlap with persistent data | Opus · high |
| R1d Known bugs ✓ | Fixed: the field garbled after random battles, the settings wiped by battles (df6b09f); the battle over its frame budget (lost key presses 20.8 % -> 2.1 %) and the top band 7/9 lines (now 7, as the Japanese game). Left for R2/R5: a real summon (no save has one); intro music timing and the Save prompt moved to R3/R4 | Each reproduced, fixed, in the suite | Opus · high |
| R2a Advance's edits to SNES events ✓ | Found in R1a (tools/event_diff.py): the import keeps the SNES script for events 0-1939, so Advance's changes there are lost. 79 of them differ in flags, switches, battles, maps, items, calls or jobs; some are translation artifacts (calls, y off by one), some real: 1547/1548 set $0217/$0218 (without them a New Game never reaches the sea floor, the Sealed Temple or the Cloister), 1548 turns on NPC switch $3C1, 1924 sets $0214 and changes its battle, 1896 and 1929-1935 are new. Review each, merge the real edits | A New Game's flags reach the new areas; tools/event_diff.py lists only reviewed differences | Opus · high |
| R4a Play-test menu and background fixes ✓ | From the user's New Game run (2026-12-15): garbled names, half-greyed labels, labels wiping their neighbours, the Magic and Equip labels, the save prompt, Status/Ability labels, Config's grey borders; battle backgrounds re-encoded (160 lines, palettes from Advance's rows, greedy tile elimination: RMS 37 -> 28 at 208 tiles). Enuo's and Neo Shinryu's own graphics done 2026-12-18 (the picture now comes from Advance's graphics table; the Void background's stray tiles fixed). Menu leftovers done 2026-12-18 (monster names cut by the command window, a middle form for long item names, the Equip list). Left for R4: the remaining Advance layouts (main menu windows, two-row Equip commands) | Each reported screen as Advance's or better than before; suite baseline renewed | Fable · high (done) |
| R4b Battle backgrounds with the free monster tiles ✓ | The background gets every tile the formation's monsters leave free (BG1 and BG2 share $000-$3FF; most battles 600-640 tiles): one progressive tile set per background, parents for tiles not loaded, chunks in banks FA-FF, ED-EF, E6-E7; the monster dissolve no longer eats borrowed tiles. RMS to Advance's picture, mean: 23.8 at 208 tiles -> 8.9 at 600 | Backgrounds near Advance's in most battles; monster effects leave them intact | Opus · high (done) |
| R2 New content ($F2 ✓, event battles ✓) | Done: $F2 = "Dark Art learned" (the Cloister's door asks for Drain Touch from the fight before it); Advance's event battles 85-93 and 112-143 and formations $246-$27E, which the build never had (every new boss fight would have started the wrong formation). Then (2026-12-16) the Cloister's door (its monster fought only a party with a Necromancer, but the job test read the wrong address) and Advance's battles 128-143 (the SNES battle command used their high bit as its fade flag): door both outcomes, stages 1 and 4 played; stages 5 and 6 and the Medal of Smiting with a maxed party (fixed on the way: AI target $33 froze Atomos, self-target spells froze the menu, the Medal came out as a Mythril Knife). Then (2026-12-17) Enuo and the Necromancer shard, Omega Mk.II, Neo Shinryu (a monster in a chest), the statue, the jail, the Guardian and the hordes (fixed on the way: Advance parallel blocks mixing jumps with moves ran event 2005 on into the next events, battle dialogue 234-237, names of the rematches below 256), and the four job shards. Then (2026-12-18) the Cloister's old man and his Dark Arts visions (16 random options imported, tail calls for his 16-deep chain), SNES saves given Advance's NPC switches, an event sweep of the 180 Advance events. Then (2026-12-18) every exit of maps 512-546 stepped on (test/exit_sweep.lua): all work or are shut by the story | Every new map, boss and reward reached by the real path | Fable · high ($F2), Opus · high (run) |
| R3 Dialogue look (portraits and the letter shadow ✓ 2026-12-18) | Portraits from FF3 Ultimate's code (art from the GBA ROM, every page, vehicles intact); letter shadow as Advance | Each speaker checked against Advance | Opus · high |
| R4 Menus as Advance ✓ (2026-12-21: Item, Status, the gradient in every window (menus, field, battle), the shop's labels; Job, Ability, Magic, Equip already near Advance's) | Per screen: capture, implement, compare: Item, Magic/Ability, Equip, Status, Job, Shop, Save/Load, party select, battle windows (full names, Miss), Bestiary windows | Each screen matches its capture | Sonnet · medium (captures, compare), Opus · high (code) |
| R5 Endgame ✓ (2026-12-18) | Final battle, ending, cleared save, achievements from battle (superbosses, Real Letter, escape). Done: all played; fixed the prophecy text, the cleared file's start and star, the battle achievements. The ending's character scenes in full names, their backgrounds, Advance's jobs there (Freelancer's animation). The escape achievement as the old Steam version: walking away after the tree scene | Each from an R1a state | Opus · high |
| R6 Release (RC1 2026-12-19: checks ✓, waiting for your play-test) | Suite and sweeps on the release ROM, docs, Laniker, the user's play-test. RC1 06134908: suite 16/16, event sweep 166 clean of 180 (14 = the sweep's A presses starting the next event), exit sweep as before; docs/release.md | User sign-off | Sonnet · medium |

Order: R1a, R1b, R1d, then R2a, R2 and R3, then R4 and R5, R6 last. Bank C2 is
full and bank C1 has 2 bytes: new menu code goes in the extension banks
through the CallC2 gate (ex/achieve.asm), hooks of 4 bytes. Fable only for
the $F2 decode and for bugs Opus fails to root-cause twice.

## P6: Achievements (planned 2026-12-09, user)

As FF3 Ultimate (its menu/achieve.asm, ex/achieve_ex.asm,
tools/gen_achievements.py): an Achievements entry in the main menu, in the
place of Advance's Quicksave (between Config and Save); a list screen
(pages, icon in colour when unlocked and grey when not, the selected
achievement's description below); kept per save file; no pop-up when one
unlocks; checked from the saved data every 32 field frames and when the list
opens, battle hooks only where the saved data cannot tell.

- List: the old Steam FINAL FANTASY V (app 382890, "Old ver.", 2015; not
  the Pixel Remaster), 96 achievements less Customer Appreciation = 95,
  FINAL FANTASY V Master first (as FF3 Ultimate). Untracked file
  `assets/achievements/achievements.txt` ("name|description"), read from
  Steam's global achievements page; never committed (.gitignore).
- Storage: 95 bits = 12 bytes in the extended save block (+$10, kept per
  save file; docs/save.md). Done 2026-12-09: ex/achieve.asm, docs/status.md.
- Kinds of checks (from the list): story points (event flags: pirate ship,
  crystals' jobs, Faris, wind drake, Cid, Galuf's world, moogle, dwarves,
  submarine, Krile, Ghido, tablets...), levels 10/25/50/75/99 per
  character, gil totals (10,000 to 500,000), enemies defeated (100 to 2,000:
  the save's battle counter), bestiary 10/30/60/100% (needs the Bestiary,
  P6), job mastery by all four (26 jobs incl. Advance's four) and every job,
  bosses (Gilgamesh twice, Exdeath, Gogo, the Dimensional Assassins, Neo
  Exdeath, with no one dead, Shinryu, Omega, Enuo, Omega Mk.II, Neo
  Shinryu), lupine attack learned, legendary weapons, all pianos, all
  chests, escaping the final battle, the Cloister of the Dead.
- Model · effort: Opus · high.

## P6: Bestiary (design, 2026-12-09)

Advance (captured: Config -> Bestiary): header "Bestiary", "Monsters slain
n%", a numbered list (9 rows a page, "???" until slain, L/R turn pages,
"A Select / B Cancel"); the detail (GBA texts 4511-4529+): name, picture,
Number Slain, HP, MP, Strength, Defense, Evasion, Magic, Magic Defense, Gil,
EXP, Steal, Drops, elemental attributes (immune / weak).

- Storage as FF3 Ultimate (its ex/save_ex.asm): SRAM 16 KB; the second
  8 KB page ($31:6000-$7fff) holds a 1 KB live block used by the game
  (long addressing) and a 1 KB copy per save slot (4 slots: $31:6400,
  $6800, $6C00, $7000), copied on load and save; old saves (no magic
  value) start empty. Kill counts: u16 per bestiary entry (323 entries,
  646 bytes); the rest of the block: achievement bits (12 bytes) and room.
- Battle hook: when a monster dies, +1 on its entry (monster id -> entry
  from Advance's table).
- Screens: Advance's list and detail, from the Config row (Bestiary as the
  last row, as Advance).
- Model · effort: Opus · high.
