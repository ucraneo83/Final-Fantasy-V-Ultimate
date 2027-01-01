; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/vwf_menu.asm                                                   |
; |                                                                         |
; | description: proportional menu text in the GBA menu font                |
; +-------------------------------------------------------------------------+

; The menu's text routine (_c2e59d: a string of up to n characters into a
; tilemap buffer in bank $7e, one 8x8 tile per character) comes here in the
; english build. A string is cut into runs of letters (two spaces end a run,
; so columns stay lined up; icons, gauges and frame pieces stay 8x8 tiles);
; each run is drawn in the GBA menu font (tools/gba_menu_vwf_font.py) into
; its own tiles from a pool of 278 (bg tiles $100-$17f, unused by every
; menu screen, then 150 tiles of the 8x8 font's letter codes (not the status
; icons $3a-$41, which the main menu shows in place of a job), which the
; proportional menus never show; on the name-entry screen, whose letter grid
; needs them, only the first 128) and its cells point at them; cells it no
; longer needs are blank. The cell count is the string's, so the layout of
; every window is the japanese one.
; A run is kept in a table of 96 (cell, text hash, tiles); drawing the same
; text at the same cell reuses its tiles. When the pool is short, the four
; tilemaps the menu builds in ram are scanned and every run none of them
; shows gives its tiles back (a list row drawn in one place and copied to
; another stays). Tiles are kept in a copy at $7ee900 and sent by the menu
; nmi (VwfNmi_ext, up to 32 tiles a frame, dma channel 7, saved and
; restored).
; Ram: $7ee000-$7eefff (never touched by the field or the menus, measured
; with test/ramuse.lua).

.a8
.i16

VWF_BODY        = $e000                 ; 8 rows x VWF_ROW bytes: letter pixels
VWF_SHAD        = $e110                 ; 8 rows x VWF_ROW bytes: shadow pixels
VWF_ROW         = 34                    ; bytes per row (256 px + spill)
VWF_STR         = $e220                 ; the string (up to 64 codes)
VWF_ENT         = $e260                 ; 96 runs x 8 bytes
VWF_MAP         = $e560                 ; 286: tile in use
VWF_DIRTY       = $e680                 ; 286: tile to send
VWF_MARK        = $e7a0                 ; 286: tile shown by a map (sweep)
VWF_VAR         = $e8c0
VWF_TILES       = $e900                 ; 286 tiles x 16 bytes ($e900-$fadf)
VWF_Q           = $fb00                 ; 256 segments x 4: pool index, tiles
VWF_Q_SIZE      = $0400
VWF_LONG        = $ff00                 ; full name being drawn (64 codes)

VWF_RUNS        = 96
VWF_HOLD_MAX    = 6
VWF_LONG_RUN    = 12                    ; tiles: longer than any name in a list
ICON_FIRST      = $e3                   ; the item and magic icons
ICON_LAST       = $f4
ICON_GAP        = 2
VWF_POOL        = 278
VWF_POOL_SMALL  = 128                   ; name entry: no letter tiles
VWF_CHR         = $7000                 ; menu bg chr base (vram words)
VWF_NMI_MAX     = 128                   ; tiles per frame (2 KB)
MENU_NAME       = $0d                   ; menu state ($43) of name change (command $05 shows $0d; 5 is status)
MENU_EQUIP      = $04                   ; menu state of the Equip screen
VWF_COLUMN      = $1e                   ; english strings: $1e n = column n
VWF_FIELDLEN    = $1d                   ; english labels: $1d n = the next run's
                                        ; field is n cells (its japanese text)
V_FIELD         = $e67e                 ; (a free word after VWF_MAP)
V_HOLD          = $e676                 ; (after VWF_MAP's 278) frames the tiles wait
                                        ; for the tilemap that shows them; menu-main.asm's
                                        ; nmi clears it when it sends one
V_PADS          = $e79e                 ; (and one after VWF_DIRTY) blanks of
                                        ; the string after a run that its
                                        ; full name took

; run record
ENT_CELL        = 0                     ; buffer address of the first cell
ENT_TILE        = 2                     ; first tile (pool index, word)
ENT_NT          = 4                     ; tiles
ENT_USED        = 5
ENT_HASH        = 6

; variables (words)
V_SRC           = VWF_VAR + 0
V_SRCB          = VWF_VAR + 2
V_DST           = VWF_VAR + 4
V_FLAG          = VWF_VAR + 6
V_MAXLEN        = VWF_VAR + 8
V_LEN           = VWF_VAR + 10
V_I             = VWF_VAR + 12
V_RUN0          = VWF_VAR + 14
V_RUNN          = VWF_VAR + 16
V_PEN           = VWF_VAR + 18
V_NT            = VWF_VAR + 20
V_HASH          = VWF_VAR + 22
V_TILE          = VWF_VAR + 24
V_ENT           = VWF_VAR + 26
V_TMP           = VWF_VAR + 28
V_TMP2          = VWF_VAR + 30
V_CELL          = VWF_VAR + 32
V_ROW           = VWF_VAR + 34
V_NMIPOS        = VWF_VAR + 36
V_A             = VWF_VAR + 38
V_SAVE7         = VWF_VAR + 40          ; 8 bytes: dma channel 7 registers
V_POOLN         = VWF_VAR + 48          ; pool size in use
V_COL           = VWF_VAR + 58
V_CELLS         = VWF_VAR + 60          ; cells of the run (its characters)
V_QHEAD         = VWF_VAR + 50
V_QTAIL         = VWF_VAR + 52
V_QSEG          = VWF_VAR + 54
V_WAIT          = VWF_VAR + 56
V_ICON          = $e8be                 ; (after VWF_MARK) the run's first pixels
                                        ; left free: its text follows an icon
V_PROSE         = VWF_VAR + 62          ; not 0: digits and marks are letters too
                                        ; (the achievements: names, descriptions)

; ---------------------------------------------------------------------------

; [ reset (menu opened) ]

.proc VwfInit_ext
        php
        phb
        longai
        pea     $7e7e
        plb
        plb
        ldx     #VWF_RUNS * 8 - 2
:       stz     VWF_ENT,x
        dex2
        bpl     :-
        ldx     #VWF_POOL - 2
:       stz     VWF_MAP,x
        stz     VWF_DIRTY,x
        dex2
        bpl     :-
        stz     V_NMIPOS
        stz     V_QHEAD
        stz     V_QTAIL
        stz     V_PROSE
        stz     V_HOLD
        lda     #VWF_POOL
        sta     V_POOLN
        lda     $0143                   ; menu state ($43, menu dp $0100)
        and     #$00ff
        cmp     #MENU_NAME
        bne     :+
        lda     #VWF_POOL_SMALL         ; name entry shows the letter tiles
        sta     V_POOLN
:
        plb
        plp
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ draw text (replaces _c2e59d) ]

;  a: text length (msb set: no row above), b: source bank
; +y: source address
; +x: destination address (bank $7e)
; out: x and y past the text, as the japanese routine

.proc VwfDrawText_ext
        php
        phb
        longai
        sta     f:$7e0000 + V_A
        tya
        sta     f:$7e0000 + V_SRC
        txa
        sta     f:$7e0000 + V_DST
        pea     $7e7e
        plb
        plb
        lda     V_A
        and     #$007f
        bne     :+
        lda     #64                     ; 0: up to the $00 (japanese: 256)
:       cmp     #64
        bcc     :+
        lda     #64                     ; VWF_STR holds 64
:       sta     V_MAXLEN
        lda     V_A
        and     #$0080
        sta     V_FLAG
        lda     V_A
        xba
        and     #$00ff
        sta     V_SRCB

; copy the string (stops at $00 or at the length)
        lda     V_MAXLEN
        pha                             ; length limit on the stack (bank 0)
        ldy     V_SRC
        ldx     #0
        shorta
        lda     V_SRCB
        pha
        plb                             ; db = source bank
@copy:  longa
        txa
        cmp     1,s
        shorta
        beq     @copied
        lda     a:$0000,y
        beq     @copied
        sta     f:$7e0000 + VWF_STR,x
        iny
        inx
        bra     @copy
@copied:
        longa
        pla                             ; drop the limit
        pea     $7e7e
        plb
        plb
        stx     V_LEN
        sty     V_SRC                   ; y out

; runs; V_COL is the cell column, V_I the character: a character takes one
; cell, a run as many cells as characters (so the japanese columns hold),
; and $1e n (english strings only) moves to column n
        stz     V_I
        stz     V_COL
        stz     V_FIELD
@next:  lda     V_I
        cmp     V_LEN
        jcs     @done
        tax
        lda     VWF_STR,x
        and     #$00ff
        cmp     #VWF_COLUMN
        bne     :+
        lda     VWF_STR + 1,x           ; $1e n: column n
        and     #$00ff
        sta     V_COL
        inc     V_I
        inc     V_I
        bra     @next
:       cmp     #VWF_FIELDLEN
        bne     :+
        lda     VWF_STR + 1,x           ; $1d n: the next run's field
        and     #$00ff
        sta     V_FIELD
        inc     V_I
        inc     V_I
        jmp     @next
:       cmp     #$00ff                  ; a run starts at a letter, not a space
        beq     @direct
        jsr     IsLetter
        bcs     @run
; not a letter: its 8x8 tile, as the japanese routine
@direct:
        lda     V_COL
        asl
        clc
        adc     V_DST
        tay
        lda     VWF_STR,x
        and     #$00ff
        sta     a:$0000,y
        jsr     RowAbove
        inc     V_I
        inc     V_COL
        bra     @next

@run:   stx     V_RUN0
:       inx
        cpx     V_LEN
        beq     :+
        lda     VWF_STR,x
        and     #$00ff
        cmp     #VWF_COLUMN
        beq     :+
        cmp     #VWF_FIELDLEN
        beq     :+
        cmp     #$00c9                  ; "!" ending a word is part of it (at a
        beq     :-                      ; start it is a command mark: a tile)
        jsr     IsLetter
        bcc     :+
        lda     VWF_STR,x               ; two spaces end the run
        cmp     #$ffff
        bne     :-
:       txa
        sec
        sbc     V_RUN0
        sta     V_RUNN
        stx     V_I
        jsr     DrawRun
        lda     V_I                     ; (blanks a full name took: drawn)
        clc
        adc     V_PADS
        sta     V_I
        lda     V_COL
        clc
        adc     V_RUNN
        sta     V_COL
        jmp     @next

@done:  lda     V_COL
        asl
        clc
        adc     V_DST
        tax                             ; x out
        ldy     V_SRC                   ; y out
        plb
        plp
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ blank the cell above cell y (the japanese dakuten row) ]

.a16
.proc RowAbove
        lda     V_FLAG
        bne     :+
        lda     #$00ff
        sta     a:$0000 - $40,y
:       rts
.endproc

; ---------------------------------------------------------------------------

; [ is it a letter? ]

; a16: code; carry set: a letter of the proportional font

.a16
.proc IsLetter
        pha
        lda     a:$0143                 ; menu state (menu dp $0100)
        and     #$00ff
        cmp     #MENU_NAME
        bne     :+
        lda     V_DST                   ; name entry: the name and the grid
        cmp     #$5100                  ; (below row 4) in 8x8 cells, under
        bcc     :+                      ; the cursor; the labels proportional
        pla
        bra     @no
:       lda     V_PROSE
        beq     :+
        pla
        bra     @font
:       pla
        cmp     #$0053                  ; digits: fixed 8x8 cells, so number
        bcc     :+                      ; columns line up as in the japanese
        cmp     #$005d                  ; menus
        bcc     @no
:       cmp     #$00c9                  ; ! (a mark before command names)
        beq     @no
        cmp     #$00ce                  ; / : (the 8x8 font has no %: a letter)
        bcc     :+
        cmp     #$00d0
        bcc     @no
:
@font:  phx
        sta     V_TMP
        asl4
        clc
        adc     V_TMP                   ; code * 17
        tax
        lda     f:VwfFont,x
        and     #$00ff
        beq     :+
        plx
        sec
        rts
:       plx
@no:    clc
        rts
.endproc

; ---------------------------------------------------------------------------

; [ draw one run of letters ]

; V_RUN0: first character, V_RUNN: characters (= cells)

.a16
.proc DrawRun
        lda     V_COL
        asl
        clc
        adc     V_DST
        sta     V_CELL
        stz     V_ICON                  ; a name after its icon: 2 pixels off
        ldx     V_RUN0
        beq     :+
        lda     VWF_STR - 1,x
        and     #$00ff
        cmp     #ICON_FIRST
        bcc     :+
        cmp     #ICON_LAST + 1
        bcs     :+
        lda     #ICON_GAP
        sta     V_ICON
:       lda     V_RUNN
        sta     V_CELLS
        stz     V_PADS
        lda     V_FIELD
        bne     @meas
; a name in a fixed field ("Ssk'Katn" and a blank in 9): the blanks that
; follow the run in the string are its field too, so the full name may use
; them ("Sasuke's Katana" is 9 cells)
        lda     V_RUN0
        clc
        adc     V_RUNN
        tax
:       cpx     V_LEN
        bcs     :+
        lda     VWF_STR,x
        and     #$00ff
        cmp     #$00ff
        bne     :+
        inc     V_PADS
        inx
        bra     :-
:       lda     V_RUNN
        clc
        adc     V_PADS
        sta     V_CELLS
; the Equip screen's five slots hold 8 letters and the cell after them is
; free on every row (the "Equip:" label starts one further): one more cell,
; if it is blank or still shows proportional text (the same name before).
; 9 cells hold the longest names ("Assassin's Dagger")
        cpx     V_LEN
        bne     @meas
        lda     a:$0143
        and     #$00ff
        cmp     #MENU_EQUIP
        beq     :+
        cmp     #MENU_EQUIP + 1         ; Status's second page, the same names
        bne     @meas
:
        lda     V_DST                   ; (not the list under them, on the
        cmp     #$6000                  ; layer at $6000: its ":" comes into
        bcs     @meas                   ; that cell afterwards and cut the name)
        lda     V_CELLS
        asl
        clc
        adc     V_CELL
        tay
        jsr     FreeCell
        bcc     @meas
        inc     V_CELLS
@meas:  lda     V_RUNN
        pha                             ; the run's characters
        lda     V_PADS
        pha                             ; and the blanks after it
        jsr     Measure
        jsr     LongName                ; full GBA name if it fits
        lda     V_PEN                   ; (the last letter's spacing column
        clc                             ; holds only its shadow: no tile for
        adc     #6                      ; that alone, "Spellblade" is 5 cells)
        lsr3
        ldx     V_FIELD
        beq     @chars
; a label with its japanese field's size: all its tiles, and blanks only up
; to that field (an english label has more letters than the field has cells:
; "Right Hand" in 3; blanking a cell a letter wiped the text next to it)
        sta     V_NT
        cmp     V_FIELD
        bcs     :+
        lda     V_FIELD
:       sta     V_CELLS
        stz     V_FIELD
        jsr     PlaceRun
        pla
        pla
        stz     V_PADS
        lda     V_CELLS                 ; the label's cells: its columns
        sta     V_RUNN
        rts
@chars: cmp     V_CELLS
        bcc     :+
        lda     V_CELLS                 ; never more tiles than cells
:       sta     V_NT
        jsr     PlaceRun
        plx                             ; blanks after the run in the string
        pla                             ; the run's characters: its columns,
        sta     V_RUNN                  ; and the blanks its tiles took (the
        stx     V_PADS                  ; caller skips those)
        lda     V_NT
        sec
        sbc     V_RUNN
        bcs     :+
        lda     #0
:       cmp     V_PADS
        bcs     :+
        sta     V_PADS
:       lda     V_PADS
        clc
        adc     V_RUNN
        sta     V_RUNN
        rts
.endproc

; ---------------------------------------------------------------------------

; [ is cell y blank or proportional text? carry set ]

.a16
.proc FreeCell
        lda     a:$0000,y
        and     #$03ff
        cmp     #$00ff
        beq     @yes
        cmp     #$0200
        bcs     @no
        phx
        asl
        tax
        lda     f:VwfTileIdx,x
        plx
        and     #$01ff
        bne     @yes
@no:    clc
        rts
@yes:   sec
        rts
.endproc

; ---------------------------------------------------------------------------

; [ hash and pixel width of the run ]

.a16
.proc Measure
        lda     V_RUNN
        sta     V_HASH
        lda     V_ICON
        sta     V_PEN
        ldx     V_RUN0
        ldy     V_RUNN
@hash:  lda     V_HASH                  ; hash = hash * 33 + code
        asl5
        clc
        adc     V_HASH
        sta     V_HASH
        lda     VWF_STR,x
        and     #$00ff
        clc
        adc     V_HASH
        sta     V_HASH
        lda     VWF_STR,x
        and     #$00ff
        sta     V_TMP
        asl4
        clc
        adc     V_TMP
        phx
        tax
        lda     f:VwfFont,x
        and     #$00ff
        plx
        clc
        adc     V_PEN
        sta     V_PEN
        inx
        dey
        bne     @hash
        rts
.endproc

; ---------------------------------------------------------------------------

; [ full name for a shortened one ]

; VwfLongTbl (tools/gba_names.py): hash, short name, full name, sorted by
; hash. If the run is a shortened name and the full name fits its cells,
; the run is drawn from VWF_LONG instead (V_RUN0/V_RUNN point there).

VWF_LONG_OFS    = VWF_LONG - VWF_STR

.a16
.proc LongName
; first entry with hash >= V_HASH (binary search)
        stz     V_TMP                   ; lo
        lda     f:VwfLongCount
        sta     V_TMP2                  ; hi
@bs:    lda     V_TMP
        cmp     V_TMP2
        bcs     @found
        clc
        adc     V_TMP2
        lsr
        sta     V_A                     ; mid
        jsr     EntryOfs
        lda     f:VwfLongTbl,x
        cmp     V_HASH
        bcs     :+
        lda     V_A                     ; tbl[mid] < hash: lo = mid + 1
        inc
        sta     V_TMP
        bra     @bs
:       lda     V_A                     ; else hi = mid
        sta     V_TMP2
        bra     @bs
@found: lda     V_TMP
        sta     V_A
@cand:  lda     V_A
        cmp     f:VwfLongCount
        bcs     @none
        jsr     EntryOfs
        lda     f:VwfLongTbl,x
        cmp     V_HASH
        bne     @none
; same hash: compare the short name with the run
        lda     f:VwfLongTbl+2,x
        tax
        ldy     V_RUN0
        lda     V_RUNN
        sta     V_TMP2
@cmp:   lda     f:VwfLongTbl & $ff0000,x
        and     #$00ff
        sta     V_TMP
        lda     VWF_STR,y
        and     #$00ff
        cmp     V_TMP
        bne     @next
        inx
        iny
        dec     V_TMP2
        bne     @cmp
        lda     f:VwfLongTbl & $ff0000,x
        and     #$00ff
        beq     @match                  ; short name ends here too
@next:  inc     V_A
        bra     @cand
@none:  rts

; copy the full name, measure it, keep it if it fits
@match: lda     V_A
        jsr     EntryOfs
        lda     f:VwfLongTbl+4,x
        tax
        ldy     #0
:       lda     f:VwfLongTbl & $ff0000,x
        and     #$00ff
        beq     :+
        sta     VWF_LONG,y
        inx
        iny
        cpy     #63
        bne     :-
:       lda     V_RUN0                  ; keep the short run in case
        pha
        lda     V_RUNN
        pha
        lda     V_HASH
        pha
        lda     V_PEN
        pha
        sty     V_RUNN
        lda     #VWF_LONG_OFS
        sta     V_RUN0
        jsr     Measure
        lda     V_CELLS
        asl3
        inc                             ; (the last spacing column: no tile)
        cmp     V_PEN
        bcs     @fits
        sta     V_TMP2                  ; not with the whole gap after the
        lda     V_PEN                   ; icon: with what is left of it?
        sec
        sbc     V_ICON
        cmp     V_TMP2
        beq     :+
        bcs     @too_wide
:       eor     #$ffff
        sec
        adc     V_TMP2
        sta     V_ICON
        lda     V_TMP2
        sta     V_PEN
@fits:  pla                             ; fits: drop the saved short run
        pla
        pla
        pla
        rts
@too_wide:
        pla
        sta     V_PEN
        pla
        sta     V_HASH
        pla
        sta     V_RUNN
        pla
        sta     V_RUN0
        jmp     @next                   ; the next entry of this short name
                                        ; (a middle form: "Sasuke Katana")

; x = entry a * 6
EntryOfs:
        asl
        sta     V_ROW
        asl
        clc
        adc     V_ROW
        tax
        rts
.endproc

; ---------------------------------------------------------------------------

; [ place the run: reuse or allocate its tiles, render, write the cells ]

.a16
.proc PlaceRun
; same text at the same cell, still on screen: keep its tiles
        ldx     #0
@find:  lda     VWF_ENT + ENT_USED,x
        and     #$00ff
        beq     @find_next
        lda     VWF_ENT + ENT_CELL,x
        cmp     V_CELL
        bne     @find_next
        lda     VWF_ENT + ENT_HASH,x
        cmp     V_HASH
        bne     @free_old
        lda     VWF_ENT + ENT_NT,x
        and     #$00ff
        cmp     V_NT
        bne     @free_old
        jsr     IsAlive
        bcc     @find_next
        stx     V_ENT
        jsr     WriteCells
        rts
@free_old:
@find_next:
        txa
        clc
        adc     #8
        tax
        cpx     #VWF_RUNS * 8
        bne     @find

; new tiles
        jsr     AllocRun
        bcs     :+
        jsr     SweepMaps               ; pool short: keep what is on screen
        jsr     AllocRun
        bcs     :+
; still short (a full bag: 22 names, the title and two descriptions, the old one
; and the new): the text this run covers goes first. Never start over with text
; on screen: its tiles would be given to other words
        lda     V_NT
        pha
        stz     V_NT
        lda     #$ffff
        sta     V_ENT
        jsr     WriteCells
        pla
        sta     V_NT
        jsr     SweepMaps
        jsr     AllocRun
        bcs     :+
        rts                             ; (no room at all: blank)
:       jsr     Render
        jsr     WriteCells
        rts
.endproc

; ---------------------------------------------------------------------------

; [ is run x alive? ]

; carry set: its first cell still shows its first tile

.a16
.proc IsAlive
        phy
        lda     VWF_ENT + ENT_CELL,x
        tay
        lda     VWF_ENT + ENT_TILE,x
        phx
        asl
        tax
        lda     f:VwfPoolTile,x
        plx
        sta     V_TMP2
        lda     a:$0000,y
        and     #$03ff
        cmp     V_TMP2
        beq     :+
        ply
        clc
        rts
:       ply
        sec
        rts
.endproc

; ---------------------------------------------------------------------------

; [ free run x ]

.a16
.proc FreeRun
        phx
        phy
        lda     VWF_ENT + ENT_NT,x
        and     #$00ff
        tay
        shorta
        stz     VWF_ENT + ENT_USED,x
        longa
        lda     VWF_ENT + ENT_TILE,x
        tax
        shorta
        cpy     #0
        beq     :+
@loop:  stz     VWF_MAP,x
        inx
        dey
        bne     @loop
:       longa
        ply
        plx
        rts
.endproc

; ---------------------------------------------------------------------------

; [ keep only the runs whose tiles some tilemap still shows ]

; the menu builds its four tilemaps in ram at $7e3000-$7e6fff (bg1-bg4,
; sent to vram $0000-$1fff); a list row drawn in one place and copied to
; another stays alive as long as some copy shows it

VWF_MAPS        = $3000
VWF_MAPS_END    = $7000

.a16
.proc SweepMaps
        ldx     #VWF_POOL - 2
:       stz     VWF_MARK,x
        dex2
        bpl     :-
        ldx     #VWF_MAPS
@scan:  lda     a:$0000,x
        and     #$01ff                  ; pool tiles are below $200
        phx
        asl
        tax
        lda     f:VwfTileIdx,x          ; pool index + 1, or 0
        plx
        and     #$01ff
        beq     :+
        tay
        shorta
        lda     #1
        sta     VWF_MARK - 1,y
        longa
:       inx2
        cpx     #VWF_MAPS_END
        bne     @scan
; free the runs whose first tile no map shows
        ldx     #0
@run:   lda     VWF_ENT + ENT_USED,x
        and     #$00ff
        beq     :+
        lda     VWF_ENT + ENT_TILE,x
        tay
        lda     VWF_MARK,y
        and     #$00ff
        bne     :+
        jsr     FreeRun
:       txa
        clc
        adc     #8
        tax
        cpx     #VWF_RUNS * 8
        bne     @run
        lda     #VWF_HOLD_MAX           ; the screen may still show what was
        sta     V_HOLD                  ; freed: new tiles go with the new tilemap
        rts
.endproc

; ---------------------------------------------------------------------------

; [ free every dead run ]

.a16
.proc SweepDead
        ldx     #0
@loop:  lda     VWF_ENT + ENT_USED,x
        and     #$00ff
        beq     :+
        jsr     IsAlive
        bcs     :+
        jsr     FreeRun
:       txa
        clc
        adc     #8
        tax
        cpx     #VWF_RUNS * 8
        bne     @loop
        rts
.endproc

; ---------------------------------------------------------------------------

; [ allocate a run of V_NT tiles ]

; carry set: V_ENT = run record, V_TILE = first tile

.a16
.proc AllocRun
        lda     V_NT
        bne     :+
        stz     V_TILE                  ; no tiles needed: no record either
        lda     #$ffff
        sta     V_ENT
        sec
        rts
; free record
:       ldx     #0
@rec:   lda     VWF_ENT + ENT_USED,x
        and     #$00ff
        beq     @have_rec
        txa
        clc
        adc     #8
        tax
        cpx     #VWF_RUNS * 8
        bne     @rec
        clc
        rts
@have_rec:
        stx     V_ENT
; a long run (a description's line) from the pool's end, the names from its
; start: mixed, the free tiles lay in pieces too short for a line
        lda     V_NT
        cmp     #VWF_LONG_RUN
        bcc     @first
        ldx     V_POOLN
        ldy     #0                      ; free tiles in a row
@down:  dex
        bmi     @fail
        iny
        lda     VWF_MAP,x
        and     #$00ff
        beq     :+
        ldy     #0
:       cpy     V_NT
        bne     @down
        stx     V_TILE
        bra     @take
; first fit in the pool
@first: ldx     #0
@start: txa
        clc
        adc     V_NT
        dec
        cmp     V_POOLN
        bcs     @fail
        stx     V_TILE
        ldy     V_NT
@chk:   lda     VWF_MAP,x
        and     #$00ff
        bne     @busy
        inx
        dey
        bne     @chk
; take it
@take:  ldx     V_ENT
        lda     V_CELL
        sta     VWF_ENT + ENT_CELL,x
        lda     V_HASH
        sta     VWF_ENT + ENT_HASH,x
        lda     V_TILE
        sta     VWF_ENT + ENT_TILE,x
        shorta
        lda     V_NT
        sta     VWF_ENT + ENT_NT,x
        lda     #1
        sta     VWF_ENT + ENT_USED,x
        ldx     V_TILE
        ldy     V_NT
:       sta     VWF_MAP,x
        inx
        dey
        bne     :-
        longa
        sec
        rts
@busy:  inx
        bra     @start
@fail:  clc
        rts
.endproc

; ---------------------------------------------------------------------------

; [ render the run into its tiles ]

.a16
.proc Render
; clear the pixel rows
        ldx     #VWF_ROW * 8 - 2
:       stz     VWF_BODY,x
        stz     VWF_SHAD,x
        dex2
        bpl     :-
; letters
        lda     V_ICON
        sta     V_PEN
        ldx     V_RUN0
        ldy     V_RUNN
@char:  phx
        phy
        lda     VWF_STR,x
        and     #$00ff
        sta     V_TMP
        asl4
        clc
        adc     V_TMP
        tax                             ; font record
        stz     V_ROW
@row:   lda     V_PEN
        lsr3
        clc
        adc     V_ROW                   ; row offset (row * VWF_ROW)
        tay
        lda     f:VwfFont+1,x           ; letter row
        jsr     ShiftRow
        ora     VWF_BODY,y
        sta     VWF_BODY,y
        lda     f:VwfFont+9,x           ; shadow row
        jsr     ShiftRow
        ora     VWF_SHAD,y
        sta     VWF_SHAD,y
        inx
        lda     V_ROW
        clc
        adc     #VWF_ROW
        sta     V_ROW
        cmp     #VWF_ROW * 8
        bne     @row
        txa
        sec
        sbc     #8
        tax
        lda     f:VwfFont,x             ; advance
        and     #$00ff
        clc
        adc     V_PEN
        cmp     #VWF_ROW * 8 - 16       ; keep the spill inside the rows
        bcc     :+
        lda     #VWF_ROW * 8 - 16
:       sta     V_PEN
        ply
        plx
        inx
        dey
        bne     @char

; tiles: letter = 3, shadow = 2, background = 1
        lda     V_TILE
        asl4
        tax                             ; tile data offset
        ldy     #0                      ; column (byte)
@tile:  stz     V_ROW
@trow:  phy
        tya
        clc
        adc     V_ROW
        tay
        lda     VWF_BODY,y
        and     #$00ff
        sta     V_TMP
        lda     VWF_SHAD,y
        and     #$00ff
        sta     V_TMP2
        ora     V_TMP
        xba                             ; plane 1: letter or shadow
        sta     V_A
        lda     V_TMP
        eor     #$00ff
        and     V_TMP2                  ; shadow without letter
        eor     #$00ff                  ; plane 0: not that
        and     #$00ff
        ora     V_A
        sta     VWF_TILES,x
        inx2
        ply
        lda     V_ROW
        clc
        adc     #VWF_ROW
        sta     V_ROW
        cmp     #VWF_ROW * 8
        bne     @trow
        iny
        cpy     V_NT
        bne     @tile
; queue the tiles for the nmi, in runs contiguous in vram
        ldx     V_TILE
        stx     V_QSEG
        ldy     V_NT
@seg:   dey
        beq     @last
        txa
        asl
        phx
        tax
        lda     f:VwfPoolTile+2,x
        sec
        sbc     f:VwfPoolTile,x
        plx
        inx
        cmp     #1
        beq     @seg
        jsr     QueueSeg                ; x = end of the segment
        stx     V_QSEG
        bra     @seg
@last:  inx
        jsr     QueueSeg
        rts
.endproc

; ---------------------------------------------------------------------------

; [ queue pool tiles V_QSEG .. x-1 for the nmi ]

.a16
.proc QueueSeg
        phx
        phy
        txa
        sec
        sbc     V_QSEG
        sta     V_TMP2                  ; tiles
@full:  lda     V_QTAIL
        clc
        adc     #4
        and     #VWF_Q_SIZE - 1
        cmp     V_QHEAD
        bne     @room
        jsr     WaitQueue
        bra     @full
@room:  ldx     V_QTAIL
        lda     V_QSEG
        sta     VWF_Q,x
        lda     V_TMP2
        sta     VWF_Q + 2,x
        txa
        clc
        adc     #4
        and     #VWF_Q_SIZE - 1
        sta     V_QTAIL
        ply
        plx
        rts
.endproc

; ---------------------------------------------------------------------------

; [ queue full: let the nmi send some, or send them now ]

; the menu nmi counts frames at $094a; if it does not run for 3 frames
; (screen being set up, nmi off), the queue is sent at once

.a16
.proc WaitQueue
        lda     $094a
        sta     V_WAIT
@wait:  lda     V_QTAIL
        clc
        adc     #4
        and     #VWF_Q_SIZE - 1
        cmp     V_QHEAD
        bne     @done
        lda     $094a
        sec
        sbc     V_WAIT
        cmp     #3
        bcc     @wait
        jsl     VwfSendQueue            ; nmi not running: send now
@done:  rts
.endproc

; ---------------------------------------------------------------------------

; [ shift a pixel row to the pen ]

; a: row byte (low 8 bits), V_PEN & 7 = shift; out: a = word to or in at
; the pen's byte (little-endian: low byte = this byte, high byte = next)

.a16
.proc ShiftRow
        and     #$00ff
        xba                             ; row in the high byte
        phx
        pha
        lda     V_PEN
        and     #7
        tax
        pla
        cpx     #0
        beq     :+
@shift: lsr
        dex
        bne     @shift
:       plx
        xba                             ; this byte low, spill high
        rts
.endproc

; ---------------------------------------------------------------------------

; [ write the run's cells ]

.a16
.proc WriteCells
        ldy     V_CELL
        ldx     #0
        lda     V_ENT
        cmp     #$ffff
        beq     @blank
        tax
        lda     VWF_ENT + ENT_TILE,x
        asl
        tax                             ; pool index * 2
        lda     V_NT
        sta     V_TMP
:       lda     f:VwfPoolTile,x
        sta     a:$0000,y
        phx
        jsr     RowAbove
        plx
        inx2
        iny2
        dec     V_TMP
        bne     :-
        ldx     V_NT
; cells of the run's characters past its tiles: blank those that still show
; proportional text (old or overlapping text, as the japanese status screen
; draws "magic" under "attack"); others (window frames) are left alone
@blank: cpx     V_CELLS
        bcs     @done
        lda     a:$0000,y
        and     #$01ff
        phx
        asl
        tax
        lda     f:VwfTileIdx,x
        plx
        and     #$01ff
        beq     :+
        lda     #$00ff
        sta     a:$0000,y
:       iny2
        inx
        bra     @blank
@done:  rts
.endproc

; ---------------------------------------------------------------------------

; [ nmi: send queued tiles ]

; called from the menu nmi (screen in forced blank); keeps every register

.proc VwfNmi_ext
        php
        phb
        longai
        pha
        phx
        phy
        pea     $7e7e
        plb
        plb
        lda     V_HOLD
        beq     :+
        dec     V_HOLD
        bne     @wait
:       jsl     VwfSendQueue
@wait:  ply
        plx
        pla
        plb
        plp
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ send queued tiles to vram (up to VWF_NMI_MAX) ]

; db = $7e, a16 i16; borrows dma channel 7 (a menu hdma channel: hdma is off
; during the nmi and reads its registers again next frame) and puts it back

.proc VwfSendQueue
        .a16
        .i16
        ldx     #6
:       lda     f:hDMA7::CTRL,x
        sta     V_SAVE7,x
        dex2
        bpl     :-
; the budget (3,s) and the segment's tiles (1,s) live on the stack: this
; runs in the nmi, so it must not touch the drawing code's V_TMP/V_TMP2
; (it did: an nmi inside WriteCells' loop ran its count past the run)
        lda     #VWF_NMI_MAX
        pha                             ; budget
@next:  lda     V_QHEAD
        cmp     V_QTAIL
        beq     @done
        tax
        lda     VWF_Q + 2,x             ; tiles
        cmp     1,s
        beq     :+
        bcs     @done                   ; over this frame's budget
:       pha                             ; tiles
        lda     3,s
        sec
        sbc     1,s
        sta     3,s
        lda     VWF_Q,x                 ; pool index
        pha
        asl
        tax
        lda     f:VwfPoolTile,x
        asl3
        clc
        adc     #VWF_CHR
        sta     f:hVMADDL
        pla
        asl4
        clc
        adc     #VWF_TILES
        sta     f:hDMA7::ADDR
        lda     1,s                     ; tiles
        asl4
        sta     f:hDMA7::SIZE
        lda     #$1801                  ; 2 registers, to $2118
        sta     f:hDMA7::CTRL
        shorta
        lda     #$80
        sta     f:hVMAINC
        lda     #$7e
        sta     f:hDMA7::ADDR_B
        lda     #$80
        sta     f:hMDMAEN
        longa
        lda     V_QHEAD
        clc
        adc     #4
        and     #VWF_Q_SIZE - 1
        sta     V_QHEAD
        pla                             ; drop the tiles
        bra     @next
@done:  pla                             ; drop the budget
        ldx     #6
:       lda     V_SAVE7,x
        sta     f:hDMA7::CTRL,x
        dex2
        bpl     :-
        rtl
.endproc

; ---------------------------------------------------------------------------

; pool index -> bg tile: $100-$17f, then the letter codes of the 8x8 font
VwfPoolTile:
        .repeat 128, i
        .word   $0100 + i
        .endrep
        .repeat $1a, i                  ; $20-$39
        .word   $20 + i
        .endrep
        .repeat $11, i                  ; $42-$52 ($3a-$41: status icons)
        .word   $42 + i
        .endrep
        .repeat $65, i                  ; $60-$c4
        .word   $60 + i
        .endrep
        .word   $c6, $c8, $ca, $cc, $d0, $d1

; bg tile ($000-$1ff) -> pool index + 1 (0: not a pool tile)
VwfTileIdx:
        .repeat $20
        .word   0
        .endrep
        .repeat $1a, i                  ; $20-$39: 128 + i
        .word   129 + i
        .endrep
        .repeat 8                       ; $3a-$41: status icons
        .word   0
        .endrep
        .repeat $11, i                  ; $42-$52: 154 + i
        .word   155 + i
        .endrep
        .repeat $0d                     ; $53-$5f: digits, m h p
        .word   0
        .endrep
        .repeat $65, i                  ; $60-$c4: 171 + i
        .word   172 + i
        .endrep
        .word   0, 273, 0, 274, 0, 275, 0, 276 ; $c5-$cc
        .word   0, 0, 0                 ; $cd-$cf
        .word   277, 278                ; $d0 $d1
        .repeat $2e                     ; $d2-$ff
        .word   0
        .endrep
        .repeat 128, i                  ; $100-$17f
        .word   1 + i
        .endrep
        .repeat 128                     ; $180-$1ff
        .word   0
        .endrep

; proportional menu font (tools/gba_menu_vwf_font.py, made at build):
; 256 records of 17 bytes by code: width, 8 letter rows, 8 shadow rows
VwfFont:
        .incbin "menu_vwf_font.bin"
