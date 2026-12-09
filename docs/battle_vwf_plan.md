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

## Battle small text in detail (survey, src/btlgfx/btlgfx-main.asm)
- Strings are built at $dbf6 and drawn by `_c12dac` with the parameters of
  `_c14641(n)` (table `_d8314e`): width $20 (32 cells a buffer row), two
  buffer rows per line (escape $01 moves down two). Window buffers in bank
  $7e (32 cells x 2 bytes a row): main $bcb1 (10 rows), command overlay
  $bf31 (10), equip $c431 (6), list $c5b1 (12), status overlay $cab1 (10).
- Fields: monster names `_c13fa8` (escape $0b, 8 cells, count digit after
  a space), character names `_c140a0` (6 cells), commands `_c142f3`
  (5 bytes of BattleCmdName copied into the string, no escape), Control's
  attack list `_c1427f` (names copied inline), equip `_c143ce`, two-column
  ability list `_c1445a` ($0f, 9 cells), three-column magic list `_c144d1`
  (6 cells), item list `_c1455e` ($0e, icon + 8).
- To vram: `_c14622(n)` puts one transfer descriptor (`_d83216`) in $bc66,
  sent by the nmi (`_c14a68`), one per frame: 0 $bcb1 -> $4a80, 1 $bf31 ->
  $5140, 2 $c431 -> $5080, 3 $c5b1 -> $4c00, 7 $cab1 -> $5680 (BG3 map
  rows of 32 cells). $bf31 starts as a copy of $bcb1 and the per-frame
  updater `_c1381d` copies the HP ($bd1b -> $bf9b) and monster names
  ($bcf5 -> $bf75) into it.
- Scrolling lists rewrite one line into $cd77 with their own character
  writer (`_c15f67`/`_c15f6b`) and send it to a 5-line ring at $4c20-$4d20
  (`_c14a4f`).
- Colours: flags $00 normal, $04 greyed (palette 1), $08 the active
  character's name, $20 priority.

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

## B1-B2 as built (`src/btlgfx/vwf_battle.asm`)
Not at the string drawer as planned: the windows are copied between
buffers ($bf31 is $bcb1 plus the command window, the updater copies names
and HP) and lists scroll through their own writer, so the conversion is at
the transfer instead: a shadow of the BG3 tilemap (sent cells and converted
cells, bank $7F), converted row by row when a request comes, sent by the
nmi from the converted copy. Details and tests in docs/status.md (P5c).
- Runs: letters of one colour (single blanks inside), `m h p` included;
  runs of fixed capitals only stay 8x8 (the "hp" label). Up to 16 cells.
- Remaining for B3: the MP box (BG2, kana label), Mix/Combine, Dark Arts,
  Predict, Condemn, row/defend, equip in battle, Catch/Release, Mimic; the
  windows drawn outside `_c14622` (`_c117d7`, the $7FC000 copy) if any shows
  letters.
