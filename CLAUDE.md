# Final Fantasy V Ultimate: rules for Claude

## Model/effort suggestion (rule for all of the user's projects)

Every reply is laid out as: the text of the reply first, then a short
analysis at the bottom (what was done, what it shows, what is left), then the
suggestion for the next step as the very last line, a quote of its own, in
exactly this format:

> Suggested: Opus 5.5 · high · ETA ~10 min — same setup.

- `Suggested: <model and version> · <effort> · ETA ~<time> — <short note>`.
- Always after the text and the analysis: never at the top or in the middle.
- Take model and effort from the plan's "Model · effort" column (engine code,
  reverse engineering, events: Opus · high; mechanical work such as table
  imports, porting finished tools, regression runs: Sonnet). Every plan or
  phase table keeps that column.
- The same rule is in FF3 Ultimate, FF4 Ultimate and FF5 Ultimate.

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
