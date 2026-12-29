# Final Fantasy V Ultimate: testing

ROM `Final Fantasy V - Ultimate.sfc`, CRC32 **D90CCF11** (2026-12-29).
Built from the repository, branch `ccr-33b53179-uxuwfv`; `make check` rebuilds the original
Japanese ROM (C1BC267D) from the same sources.

## Checked by script (Mesen core, headless)

- **Advance's opening** (build 42): beside Advance's own, a picture each second:
  the maps, characters, clouds and captions are the same; the stars are strewn
  anew, the crystals grow in small steps, the haze at the horizon is a near one.
  The title plays The Prelude, as Advance's; the staff roll keeps time with
  its own song.
- **Regression suite** (79 cases): the opening from the meteor (Boko, the
  goblin battle, name entry, Lenna joins, dialogue portraits); random
  battles in a dungeon and on the world map with the field checked after
  each; battle timing (no lost key presses); every field menu (Job,
  Ability, Item, Magic, Equip, Status, Config, Achievements, Save); saving
  to a file and loading it after a fresh boot; battle and airship speed;
  every frame of leaving the Bestiary, Extra, Achievements and Window Color;
  L and R in Equip, Magic and Status.
- **Advance's 180 events**: each run from its own spot with a maxed party;
  none crashed or overflowed the event stack.
- **The Sealed Temple's 86 exits**: each stepped on from its four sides;
  all lead where they should, or are shut by the story as in Advance
  (the orb, the barred gate, the statue warp, the doorway figure, the
  Crystal Room's doors).
- **The endgame**: the final scene, Exdeath and Neo Exdeath, the crystal
  prophecy, the epilogue, the staff roll, the four character scenes (full
  names, their own backgrounds, Advance's jobs), "The End", the cleared
  game's save and its load (a star on the file, loads on the last floor).
- **New content one by one**: Enuo, Omega Mk.II, Neo Shinryu, the hordes,
  the four job shards, the Cloister of the Dead (stages 1, 4, 5 and 6, the Medal of
  Smiting), the old man's Dark Arts visions, the fortune tellers.
- **Achievements** (build 52): each rule just short of its condition and at it;
  the bosses' in real battles (Omega, Shinryu, Omega Mk.II, Neo Shinryu, Enuo,
  Exdeath, Neo Exdeath); "Forget Something?" (leaving the Rift after the tree
  scene). The bestiary's count is compared with Advance's for every battle.
- **Extra on the load screen**: Bestiary for a chosen file (empty files
  refused, each file its own counts), the Music Player (grey until a file has
  cleared the game), back to the load screen, New Game and loading a file
  afterwards (no counts carried over).
- **Shops** (please try): choosing Buy in a weapon or armor shop froze the
  game (seen in build 857F9445, likely in all before it); fixed since
  1C23885F.
- **Vehicles**: chocobo, black chocobo, hiryuu, submarine, ship, airship
  (flying, sailing, diving): the same buttons in the original and here give
  the same moves, step by step.
- **Speed**: the airship's flight and the battle's clock against the original.
- **Battle rules** (build 51; since 55 the test reads the monsters, weapons,
  armor, items, spells and encounters too): every table beside Advance's, and the battle code
  of both games run on the same characters and numbers: attack types, commands,
  statuses over time, equipment, level up, rewards, enemy conditions.
- **Every summon** and the white, black and time spells, cast once each.
- **The shops' marks**: 288 of them, with random equipment, against
  Advance's rule and tables.
- **RAM audit**: nothing but Ultimate's own code writes its saved data.

## New since 79252195

- The title has a menu: PRESS ANY BUTTON, then New Game, Load Game and Extra
  (the last two grey without a save); B in the load screen or in Extra comes
  back to it. Left alone, the staff roll plays as before.
- Battle backgrounds with 45 colours instead of 30, nearer to Advance's.
- Menu and battle text with a black shadow, as Advance; icons redrawn for it.

## Fixed since 79252195

- Battles ran slower (gauges and enemies up to a fifth) since the windows'
  gradient.
- The airship stuttered (a dropped frame more than once a second).
- "MISS" in battle was still in Japanese.
- Weapon and armor shops as Advance: who can use the item dances, with a
  mark: better, worse or the same as what they wear.
- Blizzard and Thunder were shown as Blizzara and Thundara, and Poisona as
  Poison, in the shops and spell lists.
- "Spllb" in battle reads "Spellbld." (the full name is a pixel too wide).

## Fixed from play-tests

- Pirates' hideout: the map showed through the top of the dialogue window
  (the portrait's lines took the colour window off).
- Faris's cabin at night: the top of the window was darker (same cause).
- Pirate ship deck: the tied-up party drew as peach blocks (a converted NPC
  record loaded too many tiles).
- Tule, entering and leaving: Faris's portrait flickered, with the old man's
  sprite in it, on frames the field ran late; the old man also showed inside
  the window for two frames before the portrait.

## Please play-test

1. A New Game through the opening: portraits, names, the first battles.
2. Every menu, shops and inns.
3. Vehicles: a script compares them with the original (below); long trips
   and battles on the way are for you.
4. World 3: the sea floor, Lethe Court, the Sealed Temple in story order
   (soften potion and statue, the prisoner, the orb, the hordes, Enuo), the
   Cloister of the Dead, the superbosses.
5. The ending and the cleared save.
6. The movies with MSU-1, if you have the files.

For each problem: the place (map or screen), what you did and what you saw.
A screenshot or a save helps most.

## Known gaps

- **Two summons' sounds are made with the SNES's own.** Hellfire (Ifrit) and
  Earthen Wall (Golem) have a new sound each in Advance; here they are written
  for the SNES's sound program (length, loudness and tone measured against
  Advance's), not Advance's recordings. After an update they need the console
  reset once: a saved state keeps the old sound memory.
- Menus: the main menu does not show the place's name (Advance does); the
  save screen shows the four files at once (Advance: one a page).
- In the ending's character scenes Advance's four jobs open with the
  Freelancer's animation (what Advance shows there is not known).
- Silence on four or more targets shows three seals at once, not one on each.
- Config has Advance's rows: the SNES game's Controller, Single / Multiple and
  Sound (Stereo / Mono) are gone. An emulator can set the buttons.
- Not taken from Advance: Quicksave, and the pictures of two battle backgrounds
  (the airship's deck, the Void).
- Ten of the 95 achievements were not unlocked in the playthrough; their rules
  are tested one by one.
- Tested in Mesen and on the Snes9x core, on a PC.
