# Working locally (your PC, driven from the phone app)

This project was built so far in a Claude Code cloud session. To work on it
the way FF3 Ultimate works (a session on your own computer that you drive
from the Claude app on your phone), move it like this. Everything the
project needs is in git; nothing copyrighted is committed.

## 1. Get the code
- Clone the repository and check out the working branch:
  `git clone <repo url>` then `git checkout ccr-33b53179-uxuwfv`
  (or merge that branch into `main` first and work on `main`).

## 2. Put your own ROMs in (never committed)
- `vanilla/Final Fantasy V (Japan).sfc` (1.0, CRC32 C1BC267D)
- `vanilla_gba/ff5a.gba` (FF5 Advance, USA)
- Then `make rip` once (and again after every `make distclean`).

## 3. Tools
- GNU Make, cc65 (ca65/ld65), Python 3 with numpy and Pillow (the build
  tools), git. On Windows: the same setup as FF3 Ultimate (Cygwin or WSL).
- Build: `make ff5-ult` (Ultimate) and `make check` (the Japanese ROM must
  match C1BC267D after every change).
- Test harness (optional, for screenshots and traces): `test/README.md`.
  `test/setup_harness.sh` builds the headless Mesen2 (`mesenh`); it was
  made for Linux, so on Windows run it under WSL, or use the normal Mesen2
  to play-test. Harness save states are tied to one build and are not
  carried over.

## 4. Drive it from the phone
- In the project folder on the PC, start Claude Code with Remote Control
  (the Claude desktop app's Remote Control setting, or
  `claude remote-control` in a terminal there). The session then shows up
  in the Claude app on the phone.
- `CLAUDE.md` holds the project rules (reply format, the model/effort
  suggestion, no ripped data in git, `make check`).

## 5. Where things stand
- `docs/plan.md`: phases with their model and effort; `docs/status.md`:
  what was done and tested, newest last. The cloud session's conversation
  does not move with the code: these two files are the hand-off.
- Next tasks (2026-12-09), model and effort:

| Task | Model · effort |
|---|---|
| The Job screen crashes with an old SNES save (side quests, slot 4): black screen, the CPU at $00:0002 | Opus · high |
| See "Any" (the equip-anything text) on screen; the Config screen layout ("Command Settings" runs into "Standard", "Unequip" past the window) | Opus · medium |
| Decode Advance's $F2 condition (map 543, condition 742: the hordes beaten in one go) | Opus · high |
| Status icons $3A-$41 and the field menus' VWF pool (taking them out broke the Rare list) | Opus · high |
| Battle windows with a real save: Condemn, Predict, Dark Arts, Catch/Release, Mimic | Opus · medium |
| Load screen previews of old saves: convert their names too | Sonnet · medium |
| Ending credits vs the battle VWF's RAM | Sonnet · medium |
| P6 extras, P7 movies, P8 regression | see docs/plan.md |

- Saves for testing: your SNES saves (the 2005 English patch ones) load in
  Ultimate; put the `.srm` next to the ROM as your emulator expects.
