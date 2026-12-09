# Test harness

Headless Mesen2 (SNES and GBA), as in FF3 Ultimate.

## Setup (once per container)

    apt-get install -y libsdl2-dev libx11-dev
    test/setup_harness.sh            # builds /home/user/emu/harness/mesenh

For the GBA ROM, copy your own `gba_bios.bin` to
`/home/user/emu/home/Firmware/gba_bios.bin` (never commit it).

`mesenh <home> <rom> <script.lua> [timeout_s]` runs a Lua script headless.
Runs are deterministic: RAM powers on zeroed, no frame skipping (each
screenshot is the exact frame), a pad in port 1.

## probe.lua

General driver, settings from the environment (see the top of the file):
`OUT`, `END`, `SHOTS`, `STEP`, `SEQ` (`frame:button+button,...`), `HOLD`,
`POKE`, `MEM`, `DUMP`, `WATCH`, `WRITES` (SNES writes with the writer's pc),
`GTRACE` (GBA: r0-r3 and lr at code addresses), `MAPHOOK` (SNES: load another
map at the first sub-map load after a frame).

    OUT=out END=1200 SHOTS=900 /home/user/emu/harness/mesenh \
        /home/user/emu/home rom/ff5-ult.sfc test/probe.lua

## compare_roms.sh

Runs two ROMs with the same input and compares every screenshot:

    export MESENH=/home/user/emu/harness/mesenh MESEN_HOME=/home/user/emu/home
    END=12000 STEP=500 SEQ=... test/compare_roms.sh rom/ff5-jp.sfc rom/ff5-ult.sfc out

## Results

- 2026-12-07, P1b: `ff5-jp` against `ff5-ult` (4 MB), title, New Game and
  the prologue (King Tycoon, Lenna, the wind drake, the pirate ship), 12,000
  frames with A pressed every second: 25 screenshots, all identical. The same
  ROM run twice: identical (determinism check).
- 2026-12-07, GBA: FF5 Advance boots headless with the real BIOS: health
  screen, title, New Game, the opening dialogue (reference for P1c/P1d).

- 2026-12-09, P5.2: the opening (New Game, A every 90 frames to frame
  18400, then up/right/up/left/up held 390 frames from 19000) reaches the
  meteor site at frame 21200; from a state saved there, poking $0AD4-$0AD7
  (map), $1088/$1089 (x, y) and $6E = 1 while walking loads any map.
  States saved in a cutscene (the meteor scene) do not resume.

## Map sweep (P8)

`test/map_sweep.lua` loads every map from one savestate (taken in the field
loop, e.g. the New Game meteor/world state) and takes a screenshot of each:

    python3 test/map_positions.py rom/ff5-ult.sfc F31800 > pos.txt
    OUT=out LOAD=state.mss MAPS=5-546 WAIT=100 POSFILE=pos.txt \
        FIELDLOOP=<FieldLoop hex> LOADMAP=<LoadMapNoFade hex> \
        mesenh <home> rom/ff5-ult.sfc test/map_sweep.lua 3000

`out/sweep.txt` lists the pc after each load (a BRK loop in a low bank is
logged as CRASH) and the live map index (0 = came back to the world map).
The addresses are in `rom/ff5-ult.dbg` (`FieldLoop`, `LoadMapNoFade`,
`EntranceTriggerPtrs`). Run several jobs with different `MAPS` ranges.

### FORCECALL (2026-12-09)

`FORCECALL="frame:a:loop:routine;..."` (hex): at that frame, when the field
loop (24-bit address) runs, the routine (24-bit) is called as with `jsl`
(rtl back to the loop) with A = a. Several entries can call the same routine
on successive frames (the cleared game's "The End" check was driven so).

### WATCHW (2026-12-09)

`WATCHW="addr,..."`: as WATCH, but always work RAM, for runs whose MEM is
save RAM (a POKE there): the music player test watched the song byte $1D05.
