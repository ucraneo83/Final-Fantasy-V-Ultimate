# Final Fantasy V Ultimate: rules for Claude

## Every reply starts with the next-step block

The first thing in every reply, before anything else, is this block:

> **Next step:** <phase id and name, e.g. P1a Test harness>
> **Model:** <Opus | Sonnet>
> **Effort:** <high | medium | low>

- At the top, never at the bottom or in the middle of the text.
- The suggestion is for the next step, taken from the "Model · effort" column
  of docs/plan.md (Opus · high for new engine code, Sonnet · medium for
  mechanical work). Every new plan or phase table gets that column.
- This rule applies to all of the user's projects (FF3 Ultimate has the same
  file).

## Copyrighted data

- Nothing ripped from the ROMs is ever committed: no SNES data (`make rip`),
  no GBA text, fonts or data (`vanilla_gba/`, `build/`), no movies.
- Ripped files are not ignored by git (upstream layout). Stage files by name;
  run `make distclean` before finishing so the tree is clean, and `make rip`
  before the next build. The user does not run these: Claude does.

## Checks

- `make check` must still match the original Japanese ROM (`C1BC267D`) for
  the vanilla build after any change.
- docs/status.md records what was done and tested, as in FF3 Ultimate.
