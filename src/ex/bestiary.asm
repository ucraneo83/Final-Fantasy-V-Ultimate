; +---------------------------------------------------------------------------+
; |                                                                           |
; |                             FINAL FANTASY V                               |
; |                                                                           |
; +---------------------------------------------------------------------------+
; | file: ex/bestiary.asm                                                     |
; |                                                                           |
; | description: Advance's bestiary (P6), from the Config screen              |
; +---------------------------------------------------------------------------+

; Opened by A on Config's Bestiary row (menu-main.asm, _c2c046); runs its own
; loop on the menu's nmi (frame wait, text layer upload and the hand sprite
; through the menu bank's BestWaitC2 / BestTfrC2 / BestOamC2) and returns
; through BestReturnC2 (Config shown again). Drawn in the Config window,
; whose rows are 12 px apart (11 rows, bg y 6 + 2k):
;   list: row 0 "Monsters slain n%", rows 1-9 the page's entries (number,
;     name or "? ? ?", kills); up/down, left/right and L/R move, A shows an
;     entry that has kills, B returns to Config.
;   detail: 3 pages as Advance (stats, steal and drops / elements / type
;     and status immunity); A the next page, L/R (left/right, up/down) the
;     previous / next slain entry, B the list.
; Data: bestiary_u.inc (tools/gba_bestiary.py), kills in the extended save
; block (SAVE_EX_KILLS), MonsterProp / MonsterItem (battle data), the full
; names (names_en.asm).

.import BestWaitC2, BestTfrC2, BestOamC2, BestReturnC2
.import MonsterProp, MonsterItem
.export Bestiary_ext

BEST_TXT        = $5000                 ; bank $7e: bg3 text buffer
BEST_ROWS       = 9
BEST_PAGES      = (BEST_ENTRIES + BEST_ROWS - 1) / BEST_ROWS
BEST_DIGIT0     = $53                   ; FF5U '0' (an 8x8 tile)
BEST_BLANK      = $00ff

BJOY_A   = $0080
BJOY_B   = $8000
BJOY_L   = $0020
BJOY_R   = $0010
BJOY_UP  = $0800
BJOY_DN  = $0400
BJOY_LT  = $0200
BJOY_RT  = $0100

; variables: spare bytes of the extended save block's live page (not
; part of the saved data)
BEST_VAR        = SAVE_EX_LIVE + $300   ; 32 bytes (not part of the save)
B_MODE          = BEST_VAR + 0          ; 0 list, 1-3 detail page
B_PAGE          = BEST_VAR + 2          ; first entry of the page (0-based)
B_ROW           = BEST_VAR + 4          ; 0-8
B_ENTRY         = BEST_VAR + 6          ; detail: entry (0-based)
B_MON           = BEST_VAR + 8          ; detail: monster id
B_TMP           = BEST_VAR + 10
B_TMP2          = BEST_VAR + 12
B_COL           = BEST_VAR + 14
B_COUNT         = BEST_VAR + 16
B_GRID          = BEST_VAR + 18
B_DIG           = BEST_VAR + 20         ; the digit of BestDiv10

.a8
.i16

; cell address of column x (0-31), row k (0-11): $5000 + (6 + 2k) * $40 + 2x
.macro best_cell x_, k_
        .word   BEST_TXT + (6 + 2 * (k_)) * $40 + 2 * (x_)
.endmacro

; ---------------------------------------------------------------------------

; [ open (jml from the menu bank, menu state, a8 i16) ]

Bestiary_ext:
        php
        longai
        lda     #1                      ; Config's name/help: not now
        sta     f:CFG_EX                ; (config_u.asm)
        lda     #0
        sta     f:B_MODE
        sta     f:B_PAGE
        sta     f:B_ROW
        jsr     BestDrawList
@loop:  jsl     BestWaitC2
        longa
        lda     f:$00010a               ; buttons pressed (menu dp $0100)
        beq     @loop
        sta     f:B_TMP
        lda     f:B_MODE
        bne     @detail
        jsr     BestListInput
        bcc     @loop
        bra     @exit
@detail:
        jsr     BestDetailInput
        bra     @loop
@exit:  shorta
        lda     #$f0                    ; hide the hand
        sta     f:$7e0201
        jsl     BestOamC2
        longa
        lda     #0
        sta     f:CFG_EX
        plp
        jml     BestReturnC2

; ---------------------------------------------------------------------------

; [ list input: carry set = leave ]
.a16
BestListInput:
        lda     f:B_TMP
        bit     #BJOY_B
        beq     :+
        sec
        rts
:       bit     #BJOY_A
        beq     @move
        lda     f:B_PAGE
        clc
        adc     f:B_ROW
        cmp     #BEST_ENTRIES
        bcs     @no
        sta     f:B_ENTRY
        jsr     BestKills
        beq     @no                     ; not slain: nothing to show
        lda     #1
        sta     f:B_MODE
        jsr     BestDrawDetail
@no:    clc
        rts
@move:  bit     #BJOY_UP
        beq     @down
        lda     f:B_ROW
        beq     @prevpage
        dec
        sta     f:B_ROW
        jsr     BestHand
        clc
        rts
@prevpage:
        lda     #BEST_ROWS - 1
        sta     f:B_ROW
        bra     @pgup
@down:  bit     #BJOY_DN
        beq     @lr
        lda     f:B_ROW
        cmp     #BEST_ROWS - 1
        bcs     @nextpage
        inc
        sta     f:B_ROW
        jsr     BestHand
        clc
        rts
@nextpage:
        lda     #0
        sta     f:B_ROW
        bra     @pgdn
@lr:    bit     #BJOY_LT | BJOY_L
        bne     @pgup
        bit     #BJOY_RT | BJOY_R
        bne     @pgdn
        clc
        rts
@pgup:  lda     f:B_PAGE
        sec
        sbc     #BEST_ROWS
        bcs     :+
        lda     #(BEST_PAGES - 1) * BEST_ROWS
:       sta     f:B_PAGE
        jsr     BestDrawList
        clc
        rts
@pgdn:  lda     f:B_PAGE
        clc
        adc     #BEST_ROWS
        cmp     #BEST_ENTRIES
        bcc     :+
        lda     #0
:       sta     f:B_PAGE
        jsr     BestDrawList
        clc
        rts

; ---------------------------------------------------------------------------

; [ detail input ]
.a16
BestDetailInput:
        lda     f:B_TMP
        bit     #BJOY_B
        beq     :+
        lda     #0
        sta     f:B_MODE
        jsr     BestDrawList
        rts
:       bit     #BJOY_A
        beq     :+
        lda     f:B_MODE
        inc
        cmp     #4
        bcc     @pg
        lda     #1
@pg:    sta     f:B_MODE
        jsr     BestDrawDetail
        rts
:       bit     #BJOY_LT | BJOY_L | BJOY_UP
        beq     :+
        lda     #$ffff                  ; previous slain entry
        bra     @step
:       bit     #BJOY_RT | BJOY_R | BJOY_DN
        bne     :+
        rts
:       lda     #1
@step:  sta     f:B_TMP2
        lda     #BEST_ENTRIES
        sta     f:B_COUNT
@seek:  lda     f:B_ENTRY
        clc
        adc     f:B_TMP2
        bpl     :+
        lda     #BEST_ENTRIES - 1
:       cmp     #BEST_ENTRIES
        bcc     :+
        lda     #0
:       sta     f:B_ENTRY
        jsr     BestKills
        bne     @found
        lda     f:B_COUNT
        dec
        sta     f:B_COUNT
        bne     @seek
@found: jsr     BestDrawDetail
        rts

; ---------------------------------------------------------------------------

; [ kills of entry B_ENTRY (a16 out, z set if none) ]
.a16
BestKills:
        lda     f:B_ENTRY
BestKillsA:                             ; a = entry
        asl
        tax
        lda     f:SAVE_EX_KILLS,x
        rts

; ---------------------------------------------------------------------------

; [ clear the text rows (bg y 5-30, columns 3-28) ]
.a16
BestClear:
        phb
        pea     $7e7e
        plb
        plb
        ldy     #5 * $40
@row:   ldx     #3 * 2
:       tya
        phy
        clc
        adc     #BEST_TXT
        sta     f:B_TMP2
        txa
        clc
        adc     f:B_TMP2
        tay
        lda     #BEST_BLANK
        sta     a:$0000,y
        ply
        inx2
        cpx     #29 * 2
        bne     :-
        tya
        clc
        adc     #$40
        tay
        cpy     #31 * $40              ; rows 5-30: the window's last text row too
        bne     @row
        plb
        rts

; ---------------------------------------------------------------------------

; [ draw a string: x = cell address, y = source (bank in a's high byte) ]
.a16
BestStr:
        phb
        pea     $7e7e
        plb
        plb
        and     #$ff00                  ; length 0: up to the $00
        jsl     VwfDrawText_ext
        plb
        rts

; a label of this bank (y = address)
BestLabel:
        lda     #(^BestTxtTitle) << 8
        bra     BestStr

; ---------------------------------------------------------------------------

; [ draw number a (16-bit) right-aligned, its last cell at x ]
.a16
BestNum:
        phb
        pea     $7e7e
        plb
        plb
        sta     f:B_TMP2
:       lda     f:B_TMP2
        jsr     BestDiv10               ; a = quotient, B_DIG = digit
        sta     f:B_TMP2
        lda     f:B_DIG
        clc
        adc     #BEST_DIGIT0
        sta     a:$0000,x
        dex2
        lda     f:B_TMP2
        bne     :-
        plb
        rts

; a / 10: a = quotient, B_DIG = remainder (software, 16-bit)
BestDiv10:
        ldy     #0
:       cmp     #10
        bcc     :+
        sbc     #10
        iny
        bra     :-
:       sta     f:B_DIG
        tya
        rts

; ---------------------------------------------------------------------------

; [ hand sprite at the list row B_ROW (row k = B_ROW + 1) ]
.a16
BestHand:
        lda     f:B_ROW
        inc
        sta     f:B_TMP2
        asl
        clc
        adc     f:B_TMP2                ; 3k
        asl2                            ; 12k
        clc
        adc     #34                     ; y = 34 + 12k
        xba
        ora     #20                     ; x
        sta     f:$7e0200
        lda     #$2e02                  ; as the menu's hand: tile 2
        sta     f:$7e0202
        jsl     BestOamC2
        rts

BestHideHand:
        lda     #$f000
        sta     f:$7e0200
        jsl     BestOamC2
        rts

; ---------------------------------------------------------------------------

; [ list ]
.a16
BestDrawList:
        jsr     BestClear
        ; title "Bestiary"
        ldx     #BEST_TXT + 3 * $40 + 24 * 2
        ldy     #.loword(BestTxtTitle)
        jsr     BestLabel
        ; "Monsters slain", count %
        ldx     #BEST_TXT + 6 * $40 + 4 * 2
        ldy     #.loword(BestTxtSlain)
        jsr     BestLabel
        lda     #0
        sta     f:B_COUNT
        ldx     #(BEST_ENTRIES - 1) * 2
:       lda     f:SAVE_EX_KILLS,x
        beq     :+
        lda     f:B_COUNT
        inc
        sta     f:B_COUNT
:       dex2
        bpl     :--
        lda     f:B_COUNT               ; x 100 / 323
        asl2                            ; 4
        clc
        adc     f:B_COUNT               ; 5
        asl2                            ; 20
        sta     f:B_TMP
        asl2                            ; 80
        clc
        adc     f:B_TMP                 ; 100
        ldy     #0
:       cmp     #BEST_ENTRIES
        bcc     :+
        sbc     #BEST_ENTRIES
        iny
        bra     :-
:       tya
        ldx     #BEST_TXT + 6 * $40 + 25 * 2
        jsr     BestNum
        ldx     #BEST_TXT + 6 * $40 + 26 * 2
        ldy     #.loword(BestTxtPct)
        jsr     BestLabel
        ; the page's rows
        lda     #0
        sta     f:B_TMP
@row:   lda     f:B_PAGE
        clc
        adc     f:B_TMP
        cmp     #BEST_ENTRIES
        bcs     @done
        sta     f:B_ENTRY
        ; row cell base: $5000 + (8 + 2r) * $40
        lda     f:B_TMP
        asl
        clc
        adc     #8
        xba
        lsr2                            ; * $40
        clc
        adc     #BEST_TXT
        sta     f:B_COL
        ; number (1-based), last cell at x 7
        lda     f:B_ENTRY
        inc
        pha
        lda     f:B_COL
        clc
        adc     #7 * 2
        tax
        pla
        jsr     BestNum
        ; name or ? ? ?
        jsr     BestKills
        beq     @unknown
        pha
        lda     f:B_COL
        clc
        adc     #9 * 2
        tax
        jsr     BestEntryName
        pla
        pha
        lda     f:B_COL
        clc
        adc     #27 * 2
        tax
        pla
        jsr     BestNum
        bra     @next
@unknown:
        lda     f:B_COL
        clc
        adc     #9 * 2
        tax
        ldy     #.loword(BestTxtUnknown)
        jsr     BestLabel
@next:  lda     f:B_TMP
        inc
        sta     f:B_TMP
        cmp     #BEST_ROWS
        bne     @row
@done:  jsl     BestTfrC2
        jsr     BestHand
        rts

; [ the name of entry B_ENTRY at x ]
.a16
BestEntryName:
        phx
        lda     f:B_ENTRY
        asl
        tax
        lda     f:BestEntryMon,x
        sta     f:B_MON
        asl
        tax
        lda     f:MonsterNameEnPtrs,x
        tay
        plx
        lda     #(^MonsterNameEnPtrs) << 8
        jmp     BestStr

; ---------------------------------------------------------------------------

; [ detail page B_MODE (1-3) of entry B_ENTRY ]
.a16
BestDrawDetail:
        jsr     BestClear
        jsr     BestHideHand
        ldx     #BEST_TXT + 3 * $40 + 24 * 2
        ldy     #.loword(BestTxtTitle)
        jsr     BestLabel
        ldx     #BEST_TXT + 6 * $40 + 4 * 2      ; row 0: the name
        jsr     BestEntryName
        lda     f:B_MON                 ; x = MonsterProp offset (32 bytes)
        asl5
        sta     f:B_COL
        lda     f:B_MODE
        cmp     #2
        bcc     BestPage1
        bne     :+
        jmp     BestPage2
:       jmp     BestPage3

; stats; steal and drops
BestPage1:
        ldx     #BEST_TXT + 8 * $40 + 4 * 2      ; row 1
        ldy     #.loword(BestTxtNumSlain)
        jsr     BestLabel
        jsr     BestKills
        ldx     #BEST_TXT + 8 * $40 + 15 * 2
        jsr     BestNum
        ; left column: rows 2-9: LV, HP, MP, Strength, Defense, Evasion,
        ; Magic, Magic Defense (value at x 15)
        ldx     #0
@l:     phx
        lda     f:BestP1Lbl,x
        tay
        lda     f:BestP1Cell,x
        tax
        jsr     BestLabel
        plx
        phx
        lda     f:BestP1Off,x
        and     #$00ff
        clc
        adc     f:B_COL
        tay
        lda     f:BestP1Off,x
        and     #$ff00                  ; high byte: 1 = 16-bit value
        php
        tyx
        lda     f:MonsterProp,x
        plp
        bne     :+
        and     #$00ff
:       pha
        lda     3,s                     ; index
        tax
        lda     f:BestP1Cell,x
        clc
        adc     #11 * 2                 ; label x 4 -> value x 15
        tax
        pla
        jsr     BestNum
        plx
        inx2
        cpx     #8 * 2
        bne     @l
        ; right column: Gil (row 2), EXP (row 3), Steal (5-7), Drops (8-10)
        ldx     #BEST_TXT + 10 * $40 + 17 * 2
        ldy     #.loword(BestTxtGil)
        jsr     BestLabel
        pha
        lda     f:B_COL
        tax
        pla
        lda     f:MonsterProp + $0e,x
        ldx     #BEST_TXT + 10 * $40 + 28 * 2
        jsr     BestNum
        ldx     #BEST_TXT + 12 * $40 + 17 * 2
        ldy     #.loword(BestTxtExp)
        jsr     BestLabel
        pha
        lda     f:B_COL
        tax
        pla
        lda     f:MonsterProp + $0c,x
        ldx     #BEST_TXT + 12 * $40 + 28 * 2
        jsr     BestNum
        ldx     #BEST_TXT + 16 * $40 + 17 * 2
        ldy     #.loword(BestTxtSteal)
        jsr     BestLabel
        lda     #0                      ; MonsterItem bytes 0-1
        ldx     #BEST_TXT + 18 * $40 + 18 * 2
        jsr     BestItems
        ldx     #BEST_TXT + 22 * $40 + 17 * 2
        ldy     #.loword(BestTxtDrops)
        jsr     BestLabel
        lda     #2                      ; bytes 2-3
        ldx     #BEST_TXT + 24 * $40 + 18 * 2
        jsr     BestItems
        jsl     BestTfrC2
        rts

BestP1Lbl:
        .addr   BestTxtLV, BestTxtHP, BestTxtMP, BestTxtStr
        .addr   BestTxtDef, BestTxtEva, BestTxtMag, BestTxtMDef
BestP1Cell:
        best_cell 4, 2
        best_cell 4, 3
        best_cell 4, 4
        best_cell 4, 5
        best_cell 4, 6
        best_cell 4, 7
        best_cell 4, 8
        best_cell 4, 9
BestP1Off:                              ; MonsterProp offset; high byte 1: word
        .word   $001f, $0108, $010a, $0001, $0004, $0003, $0005, $0006

; [ the two items of MonsterItem + a (0 steal, 2 drops) at x, the second
;   on the next row (once if the same); "Nothing" if none ]
.a16
BestItems:
        sta     f:B_TMP2
        pha
        txa
        sta     f:B_TMP
        pla
        lda     f:B_MON
        asl2
        clc
        adc     f:B_TMP2
        tax
        lda     f:MonsterItem,x         ; two bytes: rare, common
        sta     f:B_TMP2
        bne     :+
        pha
        lda     f:B_TMP
        tax
        pla
        ldy     #.loword(BestTxtNothing)
        jmp     BestLabel
:       and     #$00ff
        beq     @second
        pha
        lda     f:B_TMP
        tax
        pla
        jsr     BestItemName
        lda     f:B_TMP
        clc
        adc     #$80                    ; the next row
        sta     f:B_TMP
@second:
        lda     f:B_TMP2
        xba
        and     #$00ff
        beq     @done
        sta     f:B_COUNT
        lda     f:B_TMP2
        and     #$00ff
        cmp     f:B_COUNT
        beq     @done
        lda     f:B_COUNT
        pha
        lda     f:B_TMP
        tax
        pla
        jsr     BestItemName
@done:  rts

; item a's name at x
BestItemName:
        phx
        asl
        tax
        lda     f:ItemNameEnPtrs,x
        tay
        plx
        lda     #(^ItemNameEnPtrs) << 8
        jmp     BestStr

; elements: immune ($11), weak ($17), absorbs ($15)
BestPage2:
        ldx     #BEST_TXT + 8 * $40 + 4 * 2
        ldy     #.loword(BestTxtElem)
        jsr     BestLabel
        ldx     #BEST_TXT + 10 * $40 + 4 * 2
        ldy     #.loword(BestTxtImmune)
        jsr     BestLabel
        lda     #$11
        ldy     #BEST_TXT + 12 * $40
        jsr     BestElems
        ldx     #BEST_TXT + 16 * $40 + 4 * 2
        ldy     #.loword(BestTxtWeak)
        jsr     BestLabel
        lda     #$17
        ldy     #BEST_TXT + 18 * $40
        jsr     BestElems
        ldx     #BEST_TXT + 22 * $40 + 4 * 2
        ldy     #.loword(BestTxtAbsorb)
        jsr     BestLabel
        lda     #$15
        ldy     #BEST_TXT + 24 * $40
        jsr     BestElems
        jsl     BestTfrC2
        rts

; the element names of MonsterProp + a, 4 a row from row address y
.a16
BestElems:
        clc
        adc     f:B_COL
        tax
        lda     f:MonsterProp,x
        and     #$00ff
        sta     f:B_TMP2                ; bits
        pha
        tya
        sta     f:B_TMP
        pla                 ; row address
        lda     #0
        sta     f:B_COUNT               ; shown
        ldx     #0                      ; element
@e:     lda     f:B_TMP2
        lsr
        sta     f:B_TMP2
        bcc     @next
        phx
        txa
        asl
        tax
        lda     f:BestElemPtrs,x
        tay
        jsr     BestGridCell            ; x = cell of the next name
        jsr     BestLabel
        plx
@next:  inx
        cpx     #8
        bne     @e
        lda     f:B_COUNT
        bne     :+
        jsr     BestGridCell
        ldy     #.loword(BestTxtNothing)
        jsr     BestLabel
:       rts

; x = cell of name number B_COUNT (4 a row at columns 5, 11, 17, 23 from
; the row address B_TMP), then B_COUNT + 1
.a16
BestGridCell:
        phy
        lda     f:B_COUNT
        and     #3
        asl2
        sta     f:B_GRID                ; 4i
        asl                             ; 8i
        clc
        adc     f:B_GRID                ; 12i: 6 cells x 2 bytes
        clc
        adc     #5 * 2
        sta     f:B_GRID
        lda     f:B_COUNT
        lsr2                            ; row of the grid
        xba
        lsr                             ; * $80 (two bg rows)
        clc
        adc     f:B_TMP
        clc
        adc     f:B_GRID
        tax
        lda     f:B_COUNT
        inc
        sta     f:B_COUNT
        ply
        rts

; type and status immunity
BestPage3:
        ldx     #BEST_TXT + 8 * $40 + 4 * 2
        ldy     #.loword(BestTxtType)
        jsr     BestLabel
        lda     #BEST_TXT + 10 * $40
        sta     f:B_TMP
        lda     #0
        sta     f:B_COUNT
        pha
        lda     f:B_COL
        tax
        pla
        lda     f:MonsterProp + $18,x
        and     #$00ff
        sta     f:B_TMP2
        ldx     #0
@t:     lda     f:BestTypeTbl,x
        and     #$00ff
        beq     @tdone
        and     f:B_TMP2
        beq     :+
        phx
        lda     f:BestTypeTbl + 1,x
        tay
        jsr     BestGridCell
        jsr     BestLabel
        plx
:       inx3
        bra     @t
@tdone: lda     f:B_COUNT
        bne     :+
        jsr     BestGridCell
        ldy     #.loword(BestTxtNothing)
        jsr     BestLabel
:       ldx     #BEST_TXT + 16 * $40 + 4 * 2
        ldy     #.loword(BestTxtImmunity)
        jsr     BestLabel
        lda     #BEST_TXT + 18 * $40
        sta     f:B_TMP
        lda     #0
        sta     f:B_COUNT
        ldx     #0
@s:     lda     f:BestStatTbl,x
        and     #$00ff
        cmp     #$00ff
        beq     @sdone
        phx
        clc
        adc     #$12                    ; StatusImmune1-3
        adc     f:B_COL
        tax
        lda     f:MonsterProp,x
        plx
        and     f:BestStatTbl + 1,x
        and     #$00ff
        beq     :+
        phx
        lda     f:BestStatTbl + 2,x
        tay
        jsr     BestGridCell
        jsr     BestLabel
        plx
:       inx4
        bra     @s
@sdone: lda     f:B_COUNT
        bne     :+
        jsr     BestGridCell
        ldy     #.loword(BestTxtNothing)
        jsr     BestLabel
:       jsl     BestTfrC2
        rts
