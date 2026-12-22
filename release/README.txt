FINAL FANTASY V ULTIMATE FOR SNES  RC1
======================================

Final Fantasy V (Japan 1.0) on the SNES with the content and look of Final
Fantasy V Advance (GBA), plus the PSX movies through MSU-1.

FILE
  ff5-ult.sfc    the ROM (4 MB, HiROM). The CRC32 is in TESTING.md.

WHAT IS IN IT
  * Advance's English script, names, menus and fonts; proportional text in
    the field menus, the battle windows and the ending.
  * Advance's content: the Necromancer, Oracle, Cannoneer and Gladiator
    jobs, the Sealed Temple, the Cloister of the Dead and its rematches,
    Omega Mk.II, Neo Shinryu, Enuo, Advance's own story edits, NPCs, chests
    and fortune tellers.
  * Advance's battle backgrounds, monster graphics, dialogue portraits and
    letter shadow; a title menu (New Game, Load Game, Extra), Extra with
    the Bestiary of a file and the Music Player; 95 achievements (the old
    Steam list), each with its icon; dash; the cleared game's save (a star on the file).
  * L and R show the previous and next character in Equip, Status and Magic.
  * The PSX movies through MSU-1. Without the .msu/.pcm files the game runs
    and the movies are skipped.

PLAYING
  Tested in Mesen only. Other accurate SNES emulators and MSU-1 carts should
  work but have not been tried (please report which one you use). Saves of
  the original SNES game load (tested with saves from the 2005 English
  patch); names are converted.

NOTES
  * Tested by script in the Mesen core: see TESTING.md for what was run and
    what is left for a play-test.
  * "make check" rebuilds the original Japanese ROM byte for byte from the
    same sources.

SOURCE
  Private repository Final-Fantasy-V-Ultimate. Built with make from your own
  ROMs (the Japanese 1.0 SNES ROM and the US GBA ROM); nothing from them is
  in the repository.
