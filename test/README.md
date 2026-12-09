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
`GTRACE` (GBA: r0-r3 and lr at code addresses).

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
