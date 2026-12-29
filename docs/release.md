# Final Fantasy V Ultimate: release candidate 1 (2026-12-19)

Build 54, `45D0453C` (CRC32 of `rom/ff5-ult.sfc`; the number, one more for every
ROM handed out, is only in the lists: the title showed it in builds 30-41;
the file is always handed out as `Final Fantasy V - Ultimate.sfc`, `ff5-ult.sfc` until
2026-12-26, and release/README.txt lists the builds), branch `ccr-33b53179-uxuwfv`.
Built from your own ROMs (`vanilla/` Japanese 1.0, `vanilla_gba/ff5a.gba`):
`make rip`, then `make ff5-ult`. `make check` must still report the original
Japanese ROM (C1BC267D).

## What is in it

- The SNES game with Advance's English script, names, menus and fonts,
  proportional text in the field menus, battle windows and the ending.
- Advance's content: the four jobs (Necromancer, Oracle, Cannoneer,
  Gladiator) and their shards, the Sealed Temple, the Cloister of the Dead
  and its rematches, Omega Mk.II, Neo Shinryu, Enuo, the hordes, Advance's
  edits to the SNES events, its NPCs, chests and fortune tellers.
- Advance's battle backgrounds, monster graphics, dialogue portraits and
  the letter shadow; the Bestiary; 95 achievements (the 2013 mobile / old
  Steam list); the cleared game's save (a star on the file).
- Advance's own opening film before the title, computed from its data at build
  time and played by src/ex/intro_u.asm, with the SNES's "The Airship"; an
  ULTIMATE ribbon on the title (our own art), which plays The Prelude as
  Advance's does.
- The PSX movies through MSU-1 (needs the .msu/.pcm files and an MSU-1
  emulator or cart).

## Checked on this build

- Regression suite (test/regress.py): 78 cases (Advance's opening film,
  the title and what is restored after it, the prologue, battles, every
  field menu, save, load, battle timing and speed, the airship's speed,
  leaving the Bestiary, Extra, Achievements and Window Color frame by frame,
  L and R in Equip, Magic and Status, the achievements' icons,
  the prologue's scenes in time with its song).
- Event sweep of Advance's 180 events (first frames of each, no crash).
- Exit sweep of the Temple's 35 maps (test/exit_sweep.lua).
- The whole ending, from the Rift's last floor to the cleared game's save.
- Battle rules: every table beside Advance's (test/rules_parity.py), and both
  games' battle code run on the same characters and numbers (docs/status.md,
  "Battle rules compared with Advance").
- Achievements: every rule just short of its condition and at it
  (test/achievements.py); the bestiary's count beside Advance's own routine for
  every battle (test/bestiary_count.py).
- The sound and song commands of 1930 story events beside Advance's
  (test/event_sounds.py).
- RAM audit (docs/save.md): no other code writes Ultimate's saved data.

## What to play-test

1. A New Game through the opening (portraits, names, first battles).
2. Menus: Item, Magic, Equip, Status, Job, Config, Bestiary, Achievements,
   Save; shops and inns.
3. Vehicles: compared with the original by script (test/vehicles.py); random
   battles from them and long trips still need a player.
4. World 3: the sea floor and Lethe Court, the Sealed Temple in story order
   (soften potion and statue, the prisoner, the orb, the hordes, Enuo), the
   Cloister of the Dead, the superbosses.
5. The ending and the cleared save; "Forget Something?" (leave the Rift
   after Exdeath's tree scene and reach the world map).
6. Movies with MSU-1, if you have the files.

Please note the place (map or screen), what you did and what you saw; a
screenshot or a save next to it helps most.

## Known gaps

- Item and Status are laid out as Advance's; the other menus keep the SNES
  layouts, near Advance's, with its text and gradient.
- In the ending's character scenes Advance's four jobs open with the
  Freelancer's animation (what Advance shows there is not known).
- **Two summons' sounds are made with the SNES's own.** Hellfire (Ifrit) and
  Earthen Wall (Golem) have a new sound each in Advance; here they are written
  for the SNES's sound program (length, loudness and tone measured against
  Advance's), not Advance's recordings. After an update they need the console
  reset once: a saved state keeps the old sound memory.
- The story and the optional places (the Sealed Temple too) were played by
  script with a party at its maximum, the superbosses worn down by the script:
  that says the scenes, doors and rewards work, nothing on how hard they are.
- Silence on four or more targets it hits at once: the last seal may lack a
  few pieces (the SNES has 60 sprites for an effect, a seal takes 16).
- "Greyed weapon icons" from an earlier play-test: the screen is not known
  yet.
