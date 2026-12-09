# Battle menus with full names, drawn proportionally: plan (2026-12-09)

Goal (user): the battle windows show the short 8x8 names ("WingR",
"RedDragn", "YllwDrgn", "Attck"); they must show the full names. Model as
FF3 Ultimate's `docs/battle_vwf_plan.md` (B1-B4, done there) and this
project's field menus (`src/ex/vwf_menu.asm`).

## How battle small text works (btlgfx)
- `_c12dac` draws a string ($bca0 source, $bca2 destination buffer, $bca4
  line width, $bca5 tile flags): each character is one cell, two buffer
  rows (a dakuten row, blank in English, and the letter row); codes < $20
  are escapes (`_c12e15`): $0b monster name (8 cells), $0e item name (9:
  icon + 8), $0f attack / spell name (9 / 6), commands from
  `BattleCmdName` (5), character names (6). `_c12dea` draws one character.
- The buffers go to the BG3 tilemap ($4800, 64 x 64) by the battle NMI.

## Room for proportional text (measured, VDUMP)
- BG3: tiles 0-255 only (2bpp at $4000-$47FF; $4800 is its map). All 256
  hold graphics: frames $00-$0F, the big-text work area $10-$4F (attack
  names), letters $60-$CB, digits $53-$5C, the label capitals $D3-$DF,
  icons and gauges $E0-$FE.
- All four BG3 map screens are used (the item list scrolls into screen 1,
  $4C00), so the map cannot give tiles up either.
- Pool: the letter tiles. Once every menu letter is drawn proportionally,
  codes $60-$CB (the FF5U letters, `tools/ff5u_charmap.py`) are no longer
  shown as 8x8 letters: about 108 tiles, as the field menus use their
  letter codes. Kept as 8x8: digits, the label capitals, punctuation that
  menus draw alone (`:` of the item counts), icons and gauges.
- Risk: any 8x8 letter left outside the proportional path shows another
  string's pixels. Every small-text path has to go through it (B3 checks).

## Phases (Model · effort)
| Phase | Work | Test | Model · effort |
|---|---|---|---|
| B1 static strings | Hook the end of `_c12dac`: the string's letter runs drawn in the GBA menu font (the field menus' renderer and width table) into pool tiles, cached by destination cell and text; full names where they fit the cells and the blanks after them (`BtlGetName_ext`). Monster names, commands, character names | Wing Raptor, Red/Yellow Dragon, the command window; names unchanged on redraw | Opus · high |
| B2 lists | Item, magic, ability lists (rows drawn into a buffer and scrolled): tiles owned by the list row, freed when it is redrawn | Item and magic lists, scrolling | Opus · high |
| B3 checks | Every battle window: Mix, Combine, Dark Arts, Predict, Condemn lists, row/defend, equip in battle, Catch/Release, Mimic | Captures of each | Opus · high |
| B4 polish | Monster counts beside names (Advance shows them), text colours (greyed spells) | Captures | Opus · medium |
