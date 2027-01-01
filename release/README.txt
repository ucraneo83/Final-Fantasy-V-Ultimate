FINAL FANTASY V ULTIMATE FOR SNES
=================================

Final Fantasy V (Japan 1.0) on the SNES with the content and look of Final
Fantasy V Advance (GBA), plus the PSX movies through MSU-1.

FILE
  Final Fantasy V - Ultimate.sfc
      the ROM (4 MB, HiROM). Every build has this name, so the emulator
      keeps finding your save: put the new file over the old one. The
      builds are listed at the end (builds 30 to 41 show their number in
      the title screen's corner).

  Until 2026-12-26 the file was called ff5-ult.sfc. To keep a save from
  then, give it the new name too:
      ff5-ult.srm      ->  Final Fantasy V - Ultimate.srm
  and the same for the movies, if you use them:
      ff5-ult.msu      ->  Final Fantasy V - Ultimate.msu
      ff5-ult-101.pcm  ->  Final Fantasy V - Ultimate-101.pcm
      ff5-ult-102.pcm  ->  Final Fantasy V - Ultimate-102.pcm

WHAT IS IN IT
  * Advance's English script, names, menus and fonts; proportional text in
    the field menus, the battle windows and the ending.
  * Advance's content: the Necromancer, Oracle, Cannoneer and Gladiator
    jobs, the Sealed Temple, the Cloister of the Dead and its rematches,
    Omega Mk.II, Neo Shinryu, Enuo, Advance's own story edits, NPCs, chests
    and fortune tellers.
  * Advance's battle backgrounds, monster graphics, dialogue portraits and
    letter shadow; Advance's own opening at power-on (any button ends it); a
    title menu (New Game, Load Game, Extra) under the logo, Extra with
    the Bestiary of a file and the Music Player; 95 achievements (the old
    Steam list), each with its icon; dash; the cleared game's save (a star
    on the file).
  * L and R show the previous and next character in Equip, Status and Magic.
  * The PSX movies through MSU-1. Without the .msu/.pcm files the game runs
    and the movies are skipped; with them the PSX opening plays at power-on
    instead of Advance's.

PLAYING
  Tested in Mesen, and the whole story played by script in Snes9x. Other
  accurate SNES emulators and MSU-1 carts should work but have not been tried
  (please report which one you use). Saves of
  the original SNES game load (tested with saves from the 2005 English
  patch); names are converted.

NOT AS IN THE ORIGINAL SNES GAME
  * Config has Advance's rows. Three settings are gone: Controller (Normal,
    Custom: the buttons), Single or Multiple (a second pad in battle) and
    Sound (Stereo, Mono). Set the buttons in the emulator.

NOTES
  * Tested by script in the Mesen core: see TESTING.md for what was run and
    what is left for a play-test.
  * "make check" rebuilds the original Japanese ROM byte for byte from the
    same sources.

SOURCE
  Public repository Final-Fantasy-V-Ultimate on GitHub. Built with make from your own
  ROMs (the Japanese 1.0 SNES ROM and the US GBA ROM) and a text file with the
  achievements' names (README.md there); nothing from them is in the
  repository.
  The disassembly this project is built on is the work of everything8215,
  mechPenSketch, tylerpersonal and its other contributors, under the GNU GPL
  v3 (LICENSE in the repository), as are the additions.

AI DISCLOSURE
  What this project adds was written with Claude, an AI model from Anthropic,
  under the maintainer's supervision.

BUILDS (newest first; CRC32 of the ROM)
  59  35D7480E  2026-12-31  Item list: scrolling a very full bag (some 60 kinds of
                            items and more) no longer mixes up the names, the
                            title and the description. Only the display was
                            wrong, never the items. Nothing else has changed.
  58  DF1F1715  2026-12-31  Achievements: the Config screen no longer shows
                            for a moment before the list appears. Nothing
                            else has changed.
  57  D1927605  2026-12-30  The ribbon "ULTIMATE" is off the title, which is the
                            original's again with our menu below. Nothing
                            else has changed.
  56  36B45909  2026-12-30  All menus looked at one by one. Descriptions are
                             shown to their end (21 of 26 jobs, 17 items and
                             some abilities lost it); blue magic and jobs have
                             their full names. Config: one Battle Speed is lit,
                             not two; the hand stands beside the rows' names;
                             left and right the right way round on Battle
                             Mode; Auto-Dash is "On Off". Windows and hands put
                             right on the save question, Shortcut Command
                             Settings, Equip, Magic and Ability.
  55  D90CCF11  2026-12-29  Silence on four or more targets no longer shows a
                            piece of a seal. The final audit's other points
                            were in the documents, the build and a test.
  54  45D0453C  2026-12-29  A running sound (a rumble) stops before the next
                            song or sound in eight story scenes, and one
                            scene's song is quieter, as in Advance. The
                            slashes of two new swords are shaded as they
                            should be. With this every picture, sound and
                            song has been compared with Advance.
  53  2E53F64C  2026-12-29  Advance's ten new weapons (Gladius to the Fairy's
                            Bow) are seen and heard when they strike: their
                            pictures, colours, hits and sounds were missing.
  52  C979D245  2026-12-29  Three achievements that could not be earned can
                            be now: Warriors of Light, the full Bestiary and
                            the Master. The Bestiary counts a battle when it
                            ends, as Advance does: Neo Exdeath, Enuo and two
                            more pages can be filled; monsters that fled or
                            were caught do not count. Mechanical Warrior II
                            comes whatever form Omega Mk.II falls in.
  51  5FA99254  2026-12-28  Battle rules compared with Advance's one by one:
                            the Force Shield and three more pieces of armor
                            protect as they should; Silence, Sleep and the
                            like stop the new commands too; Condemn's
                            effects were four times too strong; Predict's
                            Cleansing can stop enemies; Open Fire goes by
                            magic defense; Two-Handed needs a weapon made
                            for two hands; Vampire takes all it should; the
                            zombie breath spares the undead. The Silence
                            spell shows Advance's seal instead of a
                            Japanese character.
  50  04FF404E  2026-12-28  The scene after the Cloister of the Dead, as in
                            Advance: the Sealed Temple sinks through the
                            sea in a trail of bubbles, settles in a cloud
                            of sand while the ground shakes, and its eyes
                            light up. Until now only the empty sea floor
                            was shown.
  49  8D9C9D23  2026-12-28  The ammunition merchant (in three inns and at
                            the end of the Sealed Temple) sells Buckshot,
                            Blastshot and Blitzshot; his shop was empty.
                            Advance's own weapons and armor have the icon
                            of their kind (all had a sword) and sell for
                            Advance's price; the Medal of Smiting can no
                            longer be sold by mistake.
  48  0C6B9435  2026-12-28  The Sealed Temple can be finished: the old man
                            in it takes the Behemoth you catch (he never
                            did, so the inner gate stayed shut), and the
                            switch that takes the temple back to the sea
                            floor after the Cloister of the Dead no longer
                            ends in a black screen. Advance's own monsters
                            keep their name and their picture when caught
                            and released. Portraits show under water too;
                            the fortune teller's page of figures reads in
                            English; no red border round the main menu in
                            some caves; a Mime with Catch as the fourth
                            command no longer upsets the game's memory.
  47  56CAC040  2026-12-28  Cid's hint on diving names the right key (Down,
                            then A; it said B), and so does the tip on the
                            rows (Left; it said X). In the ending's parade
                            of the four heroes the job and "Learned:" no
                            longer run behind the figure.
  46  41C9AD4E  2026-12-27  The portraits in the dialogue: no flash of wrong
                            colours when the speaker changes; the portrait
                            stays when a question is asked; a line after one
                            with a portrait keeps its first letters
                            ("Moogle: Kupo!!!" could read "ogle: Kupo!!!").
                            Sage Ghido's words no longer have Bartz's
                            portrait beside them.
  45  EB303E2D  2026-12-27  The monsters met on the world map are the right
                            ones for each place again. In all earlier builds
                            since 2026-12-08 they came from any part of the
                            game, at times a mix of bosses in a broken
                            picture. Dungeons were not affected.
  44  66605D5F  2026-12-27  Riding the black chocobo stopped the game (builds
                            41 to 43): fixed. The music of the Library of the
                            Ancients and two more pieces had wrong instruments
                            or notes in those builds. Words with a hyphen at a
                            line's end ("a-wasting") read right, and long
                            dialogue is split at the end of a sentence.
  43  62D04C38  2026-12-27  In the opening the clouds pass over Bartz and Boko
                            (they stayed solid), and Lenna lies under the
                            sheet of her bed, from the scene's first frame.
  42  6CC651B7  2026-12-27  Advance's own opening before the title: Square Enix
                            presents, the crystals, seven scenes, the meteor;
                            the ribbon "ULTIMATE" on the title, The Prelude
                            there as in Advance (it was silent), and no build
                            number any more.
  41  C2BD5F55  2026-12-26  Hellfire (Ifrit) and Earthen Wall (Golem) with new
                            sounds, as in Advance; the sound missing before
                            Enuo's fight.
  40  3CBC3E59  2026-12-26  Finisher: the character runs to the enemy, strikes
                            and jumps back, as Advance's. The gem of Predict's
                            wheel as Advance's.
  39  B2300D48  2026-12-26  Predictions aim at the party as Advance's: one
                            reaper in Pestilence, not four, and the healing
                            stars on each of the party; Combine's cannon fires
                            once, and its shots show on every enemy.
  38  B0691903  2026-12-26  Condemn, Predict and what it brings, Open Fire,
                            Bladeblitz, Finisher and Combine with Advance's
                            own effects and sounds.
  37  4BDF5548  2026-12-26  Dark Arts with Advance's own effects and sounds, and
                            the caster's (they showed nothing before).
  36  1400C658  2026-12-23  Status: A shows a second page (what is equipped),
                            with Advance's A "More"; its B "Back" on Equip.
  35  6990D6C0  2026-12-23  L and R change the character on Job and Ability
                            too, with their tabs; no blue line at the left
                            edge of Ability.
  34  CB1019B4  2026-12-23  Advance's L and R tabs on Equip, Status and Magic.
  33  34566DF4  2026-12-22  The ATB gauge in battle as Advance's: a thin grey
                            frame that stays grey, the window's colour in it,
                            a slim bar in line with the numbers, one yellow
                            line when ready.
  32  B1704555  2026-12-22  Audit of builds 27-31: "Achievements" was half
                            grey where saving is not allowed; battle Item
                            window: "Right Hand" and "Left Hand" over the
                            weapons (were stray marks); no small "MP" over
                            the numbers in the battle Magic window; the
                            "Defend" and "Row" pop-ups (read "D e f .");
                            "Thundara" and "Thundaga" whole in the list;
                            "Uses MP" (read "U s e s  M P").
  31  CFA2C7C0  2026-12-22  Straight lines on the battle backgrounds' floors;
                            no stray song after New Game.
  30  66C5BE2B  2026-12-22  "Other gained a level!" fixed; the main menu's
                            two windows and Order; the ATB gauge; a gap after
                            icons; the build's number on the title.
  29  79D35DA6  2026-12-22  The prologue in time with its music; the pauses
                            of the last battle's and the epilogue's dialogue.
  28  6F0F1D02  2026-12-22  An icon for each achievement.
  27  B719C5F4  2026-12-22  Screens fade out clean; item icons; the hand;
                            L and R in Equip, Status and Magic.
  26  87C8C1F2  2026-12-22  The title's menu; black letter shadows; a third
                            palette for battle backgrounds.
  25  81911CD3  2026-12-21  Shops as Advance (the party dances, with marks).
  24  6A1AB154  2026-12-21  Battle speed; the airship's stutter; "MISS".
  23  79252195  2026-12-21  Gradient in the field's and battle's windows.
  22  1C23885F  2026-12-21  Status as Advance; a shop's freeze fixed.
  21  857F9445  2026-12-21  The Item screen as Advance.
  20  28B7016C  2026-12-21  Extra: Bestiary for a file, Music Player.
  19  49BE5DCF  2026-12-19  Faris's portrait in Tule.
  18  38901BBA  2026-12-19  Window colours, portraits, the ship's crew.
  17  06134908  2026-12-19  Release candidate 1.
(Builds before 30 were numbered later; they do not show it on the title.)
