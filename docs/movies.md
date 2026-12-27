# PSX movies (MSU-1), P7

Source: the user's *Final Fantasy Anthology - Final Fantasy V (USA) (Rev 1)*
disc (MODE2/2352, 252,604,800 bytes). Nothing from it is committed; the
extracted files live outside the repo.

| Movie | LBA | Size | Format |
|---|---|---|---|
| `/MOVIE/OPENING.STR` | 65794 | 34,816,000 B | MDEC video 320x240 + XA audio |
| `/MOVIE/ENDING.STR` | 82794 | 50,085,888 B | MDEC video 320x240 + XA audio |

The `/STR/*.STR` files (IVSE, BTSE, FVBGM) have no video header: they are
streamed music and sound effects, not movies.

Extraction (FF3 Ultimate's tools, to be ported in P7):

    python3 -I tools/psx_ls.py disc.bin
    python3 -I tools/psx_extract.py disc.bin str/ 65794:34816000:OPENING.STR \
        82794:50085888:ENDING.STR

Plan: the same MSU-1 player as FF3 Ultimate (opening before the title, ending
before "The End"; Start skips; no MSU-1 means the game plays normally).

## P7 as built (2026-12-09)

- The disc actually used is the USA *v1.0* one (a different dump from the Rev 1
  listed above): `/MOVIE/OPENING.STR` is at LBA 65799 and `/MOVIE/ENDING.STR`
  at 82799 (Rev 1: 65794 / 82794). Take the LBAs from `tools/psx_ls.py`.
- Tools (ported from FF3 Ultimate): `tools/psx_ls.py`, `tools/psx_extract.py`,
  `tools/movie_convert.py` (magic `FF5MOVIE`). From the repository folder:

      python3 -I tools/psx_extract.py disc.bin str/ 65799:34816000:OPENING.STR \
          82799:50085888:ENDING.STR
      python3 -I tools/movie_convert.py str/ out/ ff5-ult

  Writes `ff5-ult.msu` (113.5 MB) and `ff5-ult-101.pcm`, `ff5-ult-102.pcm`
  (needs ffmpeg, numpy, Pillow). Put them next to `rom/ff5-ult.sfc`.
  The files must have the ROM's name: for a ROM handed out as
  `Final Fantasy V - Ultimate.sfc`, give `"Final Fantasy V - Ultimate"` instead of `ff5-ult`.
  Opening 1700 frames (113 s), ending 2445 frames (163 s), 15 fps.
- Player: `src/ex/movie.asm` (the FF3 Ultimate player, FF5 hooks):
  movie 0 at power-on, in `Start` before the title cutscene; movie 1 when
  event 1749 (the ending: the credits scenes, then "The End") starts,
  followed by the reload an event battle does (`ReloadSubMap`, `FadeInMap`).
  Both only in the Ultimate build (`::ULTIMATE`); no MSU-1, or no .msu file:
  nothing happens.
