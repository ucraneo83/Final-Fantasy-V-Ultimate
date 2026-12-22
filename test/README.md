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

## Who writes a RAM range (R1c)

`GUARD="lo-hi,..."` (hex, SNES bus) makes test/probe.lua log every writer of
each range: `guard lo-hi pc=... addr=... f=...`, once per pc (`GBUCKET=n`:
again every n frames). It passes through test/regress.py to every case.
`python3 test/guard_report.py <logs or directories>` names each pc by its
routine and segment. Large ranges slow the emulator a lot (a whole ending
with $7F:0000-$54FF guarded ran at a third of the usual speed).

## Exit sweep (R2)

`test/exit_sweep.lua` steps onto map exits for real: for each line of the
list the state is loaded, the party put next to an exit, a direction held
for one step, and the map read 200 frames later.

    python3 test/exit_list.py 512-546 > exits.txt     # after make rip
    OUT=out LOAD=state.mss EXITS=exits.txt HOLD=48 \
        FIELDLOOP=<FieldLoop hex> LOADMAP=<LoadMapNoFade hex> \
        mesenh <home> rom/ff5-ult.sfc test/exit_sweep.lua 3000

`out/exits.txt`: "tag map x y button dest got [ok]", one screenshot each.
An exit counts as working when one of its four sides reaches it. Not every
miss is a fault: a warp lands on the layer the map loads with (ladders and
bridges need the real arrival, through the exit that leads there), a tile
with property byte 2 = 0 sends the party to the parent map (map 4 under
the sea, from the void around a map), and doors, orbs and gates opened by
the story stay shut.

### FORCECALL (2026-12-09)

`FORCECALL="frame:a:loop:routine;..."` (hex): at that frame, when the field
loop (24-bit address) runs, the routine (24-bit) is called as with `jsl`
(rtl back to the loop) with A = a. Several entries can call the same routine
on successive frames (the cleared game's "The End" check was driven so).

### WATCHW (2026-12-09)

`WATCHW="addr,..."`: as WATCH, but always work RAM, for runs whose MEM is
save RAM (a POKE there): the music player test watched the song byte $1D05.

## Story checkpoints (R1a, 2026-12-15)

`test/story.sh <rom> [timeout]` runs probe.lua with this build's addresses
read from the ROM's `.dbg` (FieldLoop, LoadMapNoFade, ExecEvent, NoEvent,
ShowDlg, the battle nmi, _c0bde6), so no hex address has to be looked up.
`SRM=<file>` puts a battery save in place first, `SRM=none` removes it (a New
Game: with a save present the title goes to Load).

New probe.lua settings:

- `FIELD="frame:action;action;..."`: story warps, done at the field loop top
  from that frame on: `f+0xx`/`f-1xx`/`f+2xx` set/clear an event flag (bank
  digit, two hex digits), `p:addr=val` poke, `w:map:x:y` load a map,
  `e:n` run event n as a trigger would, `d:n` show dialogue n on the current
  map (portraits, wrapping), `@n` wait until frame n, `k:btn` a press right
  after the previous action (a step onto a trigger after a warp). Warps and events wait
  for the loop: an action queued while an event runs starts after it.
  The field runs with the direct page at $0B00: event and dialogue indexes
  are written there.
- `WIN=frame`: from that frame on every battle nmi drops each monster's HP
  to 1; with A pressed, any battle ends at the first hit.
- `ONCE="addr=val:delay:btn:..."`: presses that wait for a screen (the
  first time a work RAM byte equals a value).
- Investigation: `VSNAP` (vram, cgram, wram, ppu and a screenshot at a
  frame), `WMAP` (work RAM written between two code addresses),
  `RESTORE`/`RESTOREFILE`, `TRACEFROM`, `WFROM`/`WTO`, `VWFROM`.

`test/story_states.sh <rom> <dir> [names]` makes the checkpoint states and
logs each one's map, position and party (`<dir>/<name>.txt`, `.png`):

| State | How |
|---|---|
| ng_worldmap | New Game (no save), the prologue with A every 1.5 s |
| ng_meteor | ridden into the meteor site (map 122) |
| ng_lenna | Boko left at (16,21), the goblins' trigger (27,21): battle, name entry (End), Lenna joins |
| w3_world | the user's SNES save, slot 4 (World 3, level 39) |
| w3_lethe | w3_world + Advance's access flags, Lethe Court docks (542) |
| w3_rift_end | w3_world on the Rift's last floor (509) below the final scene |

Story events are found with `tools/story_events.py <gba rom> build/story/events.txt`:
every event with where it starts (map trigger and position, NPC, caller,
the flag tests) and what it does (dialogue with its English first words,
flags, battles, map loads, calls, jobs, songs). `grep` it for a line of
the scene, then warp next to the trigger and step on it, so the game's own
conditions and NPCs are in place (running a scene's event from another
point of the story skips its NPC setup and can hang).

## Regression suite (R1b, 2026-12-15)

    test/regress.py rom/ff5-ult.sfc OUT [--states DIR] [--bless] [--cases a,b] [-j N]

Makes the checkpoint states for the ROM (test/story_states.sh, ~10 min;
`--states` reuses ones made for the same build), then runs every case on
the real game path and writes OUT/report.txt (exit 1 on any failure):

| Case | What runs | Self check |
|---|---|---|
| opening | ng_meteor: Boko left, the goblins' trigger, the battle, name entry (End), Lenna joins | "Bartz" at $0990, Lenna in slot 2 |
| battle_forest | the side-quests save in the forest (map 59): $16A9 = $FF, one step: a random battle, won | the field's VRAM after the battle equals a run with the same step and no battle ($0000-$8FFF map and window tiles, $B000-$DFFF sprites); $09C1-$09C6 unchanged |
| battle_world | the same on the World 3 map | the screen equals the no-battle run's, except pixels that also change between its own frames (the world map is mode 7: its VRAM map streams, so VRAM differs by design) |
| menu_* | the field menu and each entry (Job, Ability, Item, Magic, Equip, Status, Config, Achievements, Save) with one more key inside | - |
| save, load | gil set to 123456, saved in slot 4 from the menu; then a boot with that battery file loads slot 4 | $0500-$0AFF as saved (play time and the random seed aside), the gil marker |

Every screenshot is also compared pixel for pixel with the baseline
(`~/ff5-regress/baseline`, outside the repo: pictures of the game are never
committed); a change writes OUT/diff_<case>_<frame>.png (baseline left,
this run right). Look at the changes, then `--bless` makes this run the
baseline. save and load run last, one after the other (every run writes
the emulator's shared battery file on exit).

battle_speed and airship_speed measure time, not pictures: the ticks of the
battle's turn timers and the steps of a long flight.

    test/vehicles.py <ult rom> <ult w3_world.mss> <jp rom> <jp w3_world.mss> OUT

runs every vehicle with the same buttons in the original and in Ultimate and
compares each change of the map, position and vehicle table. The original's
state: the same save (story_states.sh, w3_world) loaded in rom/ff5-jp.sfc.

Input that waits for a screen uses `ONCE` (probe.lua): the name entry is
menu state $0143 = $0D. A presses are 44 frames apart: the battle's
"wait for a key" loop skips every fifth frame, and presses 45 frames apart
all fell on it.

Found by the first run (df6b09f): the field garbled after random battles
(a code label used as RAM $10C8 wrote the map properties) and the settings
$09C1-$09C6 zeroed by battles with empty monster slots. The battle check
was run on the ROM before that fix: it fails there (491 bytes of map tiles,
5035 of sprites). A whole run, states included, takes about 6 minutes.

## Menu checks from a battery save (2026-12-15)

    OUT=<dir> test/save_run.sh <rom> <save.srm> "<frame:button,...>" "<shot frames>"

boots the ROM with a battery save, loads it from the title and presses the
buttons on the field (frames from the moment the game is on screen). A
savestate holds one build's code and has to be remade for every build
(test/story_states.sh, minutes); a battery save loads in any build, so a
menu path costs ten seconds. Saves used: the side-quests save (World 3,
every job and many items) and a New Game save after Lenna joins, made once
from the ng_lenna state (warp to the world map, Save, slot 1). Advance's
own screens for comparison: its ROM in the same harness (probe.lua runs
GBA ROMs; Start opens its menu).
