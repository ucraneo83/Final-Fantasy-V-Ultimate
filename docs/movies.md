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
