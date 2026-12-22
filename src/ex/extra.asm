; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/extra.asm                                                      |
; |                                                                         |
; | description: the load screen's Extra (Bestiary per file, Music Player)  |
; +-------------------------------------------------------------------------+

; Advance's title screen has an Extra choice (its Music Player); FF6 Ultimate
; puts one on the SNES load screen, and so does this (user, 2026-12-19). The
; load screen's title row reads "New Game" and "Extra" (menu text 91, from
; column 7); left/right move the hand between them (LoadLeft_ext /
; LoadRight_ext, in the menu's cursor states: x 40 or 128 in the title row's
; cursor record), A on "Extra" opens this screen instead of a New Game
; (LoadNewGame_ext).
; The screen is the Config window as the Achievements' (AchOpen): "Extra",
; then Bestiary and Music Player (grey and refused until a file has cleared
; the game, as Config's row); Bestiary asks for a file (1-4, "Empty" ones
; refused) and opens the Bestiary with that file's counts (its block copied
; to the live block: nothing is loaded yet at the title, and New Game and
; loading a file set the live block again). The Bestiary and the Music
; Player come back here (ExtraReturn_ext, from BestReturnC2); B here goes
; back to the load screen.

.export LoadLeft_ext, LoadRight_ext, LoadNewGame_ext, ExtraReturn_ext
.import LoadNewGameC2, _c2e0a8, _c2e0b0, _c2e0b8

EX_VAR          = $317b10               ; sram, outside the save blocks (not
EX_RET          = EX_VAR + 0            ; saved; EX_RET cleared at power on):
EX_MODE         = EX_VAR + 2            ; 0 the list, 1 the files
EX_ROW          = EX_VAR + 4
EX_KEY          = EX_VAR + 6
EX_VALID        = EX_VAR + 8            ; 4 words: the load screen's file
                                        ; states ($7e2c14 + 32 n: 0 = a file)
EX_SLOT         = EX_VAR + 16
EX_BACK         = EX_VAR + 18           ; coming back from a screen

EX_NG_X         = $28                   ; the title row's hand: New Game
EX_EXTRA_X      = $80                   ; ... Extra
EX_TITLE_REC    = $7e7602               ; its cursor record's x (record 0)

.a8
.i16

; ---------------------------------------------------------------------------

; [ menu: cursor left / right (replace "jsr _c2e4df / lda $7606 (7607),x") ]
; out: a = the target record, x = the current record's offset (as before)

LoadLeft_ext:
        phy
        ldy     #0
        bra     LoadLR
LoadRight_ext:
        phy
        ldy     #1
LoadLR: php
        shorta
        longi
        lda     $53                     ; the current record
        longa
        and     #$00ff
        asl3
        tax
        shorta
        lda     $43                     ; menu state $0c (the load screen)
        cmp     #$0c
        bne     @plain
        lda     $53                     ; its title row
        bne     @plain
        cpy     #0
        bne     :+
        lda     #EX_NG_X
        bra     :++
:       lda     #EX_EXTRA_X
:       sta     f:EX_TITLE_REC
        lda     #0                      ; stays on the row (the hand moves)
        plp
        ply
        rtl
@plain: cpy     #0
        bne     :+
        lda     $7606,x
        plp
        ply
        rtl
:       lda     $7607,x
        plp
        ply
        rtl

; ---------------------------------------------------------------------------

; [ menu: A on the load screen's title row (replaces "stz $62 / longa") ]

LoadNewGame_ext:
        lda     f:EX_TITLE_REC
        cmp     #EX_EXTRA_X
        beq     @extra
        stz     $62
        longa
        jml     LoadNewGameC2
@extra: longa                            ; the files' states for the file choice
        lda     #0
        bra     ExtraStart
; from the title's menu (TitleOpen_ext; the screen is off)
ExtraTitle:
        longa
        lda     #1
ExtraStart:
        sta     f:EX_BACK
        ldx     #0
:       txa                             ; x = 2 n
        asl4                            ; 32 n
        tay
        lda     $2c14,y
        sta     f:EX_VALID,x
        inx2
        cpx     #8
        bne     :-
        lda     #0
        sta     f:EX_MODE
        sta     f:EX_ROW
        shorta
        ; fall through

; [ open (or come back to) the Extra screen ]

Extra_ext:
        php
        longai
        lda     #1
        sta     f:EX_RET
        sta     f:CFG_EX                ; Config's name/help: not now
        lda     f:EX_BACK
        bne     :+
        jsr     AchOpen                 ; fade out, the Config window
        bra     :++
:       lda     #0                      ; back from a screen: faded out
        sta     f:EX_BACK
        jsr     AchOpenFaded
        shorta
        lda     #$02                    ; the palettes once more (from the
        tsb     $ca                     ; title some colours were not in)
:       longai
        jsr     ExDraw
@loop:  jsl     BestWaitC2
        longai
        lda     f:$00010a               ; buttons pressed (menu dp $0100)
        beq     @loop
        sta     f:EX_KEY
        jsr     ExInput                 ; carry: leave (x = where)
        bcc     @loop
        phx
        shorta
        lda     #$f0                    ; hide the hand
        sta     f:$7e0201
        jsl     BestOamC2
        longi
        plx
        longa
        lda     #0
        sta     f:CFG_EX
        txa
        plp
        shorta
        cpx     #0
        beq     @load
        phx
        php
        longa
        ldx     #3 * 2
        lda     #BEST_BLANK
:       sta     f:$7e0000 + BEST_TXT + 3 * $40,x
        inx2
        cpx     #29 * 2
        bne     :-
        plp
        plx
        cpx     #1
        beq     @best
        bra     @music
@load:
        longa                    ; back to the load screen
        lda     #0
        sta     f:EX_RET
        lda     f:TM_CHOICE             ; opened by the title: back there
        cmp     #3
        bne     :+
        jmp     TitleLeave
:       shorta
        c2call  _c2b2bd
        lda     #$0c
        jml     _c2a06b
@best:  jml     Bestiary_ext
@music: jml     Music_ext

; ---------------------------------------------------------------------------

; [ back from the Bestiary or the Music Player (BestReturnC2, faded out) ]

ExtraReturn_ext:
        longa
        lda     f:EX_RET
        shorta
        bne     :+
        lda     #$09                    ; Config's: back to Config
        jml     _c2a06b
:       lda     #1
        sta     f:EX_BACK
        jml     Extra_ext

; ---------------------------------------------------------------------------

; [ input: carry clear = stay; set = leave, x = 0 load screen, 1 Bestiary,
;   2 Music Player ]
.a16
ExInput:
        lda     f:EX_KEY
        bit     #BJOY_UP
        beq     @down
        lda     f:EX_ROW
        jeq     @buzz
        dec
        sta     f:EX_ROW
        bra     @moved
@down:  bit     #BJOY_DN
        beq     @a
        jsr     ExRows
        dec
        cmp     f:EX_ROW
        jeq     @buzz
        lda     f:EX_ROW
        inc
        sta     f:EX_ROW
@moved: c2call  _c2e0a8                 ; the cursor's sound
        jsr     ExDraw
        clc
        rts
@a:     bit     #BJOY_A
        beq     @b
        lda     f:EX_MODE
        bne     @file
        lda     f:EX_ROW
        bne     @mus
        lda     #1                      ; Bestiary: choose a file
        sta     f:EX_MODE
        lda     #0
        sta     f:EX_ROW
        c2call  _c2e0b0                 ; the confirm sound
        jsr     ExDraw
        clc
        rts
@mus:   jsr     MusUnlocked
        bcc     @buzz
        ldx     #2
        sec
        rts
@file:  lda     f:EX_ROW
        asl
        tax
        lda     f:EX_VALID,x
        bne     @buzz                   ; no file there
        lda     f:EX_ROW
        jsr     ExUseFile
        ldx     #1
        sec
        rts
@b:     bit     #BJOY_B
        beq     @none
        lda     f:EX_MODE
        beq     @leave
        lda     #0                      ; the files: back to the list (on
        sta     f:EX_MODE               ; Bestiary)
        sta     f:EX_ROW
        c2call  _c2e0b8
        jsr     ExDraw
        clc
        rts
@leave: c2call  _c2e0b8
        ldx     #0
        sec
        rts
@buzz:  c2call  _c2e0c0
@none:  clc
        rts

; rows of the current list
ExRows: lda     f:EX_MODE
        beq     :+
        lda     #4
        rts
:       lda     #2
        rts

; [ file a (0-3): its block's first $300 bytes (the saved data) into the
;   live block, or zeros if it has none (a save of the SNES game) ]
ExUseFile:
        sta     f:EX_SLOT
        xba                             ; a x $400
        asl2
        tax
        lda     f:SAVE_EX_COPY,x
        cmp     #SAVE_EX_MAGIC_VALUE
        bne     @none
        txa
        clc
        adc     #.loword(SAVE_EX_COPY)
        tax
        ldy     #.loword(SAVE_EX_LIVE)
        lda     #$02ff
        phb
        mvn     #^SAVE_EX_COPY, #^SAVE_EX_LIVE
        plb
        rts
@none:  ldx     #$02fe
        lda     #0
:       sta     f:SAVE_EX_LIVE,x
        dex2
        bpl     :-
        lda     #SAVE_EX_MAGIC_VALUE
        sta     f:SAVE_EX_LIVE
        rts

; ---------------------------------------------------------------------------

; [ draw: title "Extra"; the list (Bestiary, Music Player) or the files ]
ExDraw:
        lda     #1                      ; digits in the proportional font
        sta     f:$7e0000 + V_PROSE
        jsr     BestClear
        ldx     #3 * 2                  ; and the title row
        lda     #BEST_BLANK
:       sta     f:$7e0000 + BEST_TXT + 3 * $40,x
        inx2
        cpx     #29 * 2
        bne     :-
        ldx     #BEST_TXT + 3 * $40 + 16 * 2
        ldy     #.loword(ExtraTxtTitle)
        jsr     ExLabel
        lda     f:EX_MODE
        bne     @files
        lda     #0                      ; row 0: Bestiary
        jsr     ExRowCell
        ldy     #.loword(ExtraTxtBest)
        jsr     ExLabel
        lda     #1                      ; row 1: Music Player
        jsr     ExRowCell
        ldy     #.loword(ExtraTxtMusic)
        jsr     ExLabel
        jsr     MusUnlocked
        jcs     @hand
        lda     #1
        jsr     ExRowCell
        jsr     ExGrey
        jmp     @hand
@files: ldx     #BEST_TXT + 3 * $40 + 22 * 2  ; "Choose a file" by the title
        ldy     #.loword(ExtraTxtChoose)
        jsr     ExLabel
        lda     #0
        sta     f:EX_SLOT
@file:  lda     f:EX_SLOT
        jsr     ExRowCell
        ldy     #.loword(ExtraTxtFile)
        jsr     ExLabel
        lda     f:EX_SLOT
        jsr     ExRowCell
        txa
        clc
        adc     #6 * 2                  ; the number
        tax
        lda     f:EX_SLOT
        inc
        jsr     BestNum
        lda     f:EX_SLOT
        asl
        tax
        lda     f:EX_VALID,x
        beq     @lv
        lda     f:EX_SLOT               ; no file: "Empty", grey
        jsr     ExRowCell
        txa
        clc
        adc     #9 * 2
        tax
        ldy     #.loword(ExtraTxtEmpty)
        jsr     ExLabel
        lda     f:EX_SLOT
        jsr     ExRowCell
        jsr     ExGrey
        bra     @next
@lv:    lda     f:EX_SLOT               ; "Lv" and the first character's level
        jsr     ExRowCell
        txa
        clc
        adc     #9 * 2
        tax
        ldy     #.loword(ExtraTxtLv)
        jsr     ExLabel
        lda     f:EX_SLOT               ; file n: sram $30:6000 + $700 n
        tay
        lda     #0
:       cpy     #0
        beq     :+
        clc
        adc     #$0700
        dey
        bra     :-
:       tax
        lda     f:$306002,x             ; $0502: its level
        and     #$00ff
        pha
        lda     f:EX_SLOT
        jsr     ExRowCell
        txa
        clc
        adc     #13 * 2
        tax
        pla
        jsr     BestNum
@next:  lda     f:EX_SLOT
        inc
        sta     f:EX_SLOT
        cmp     #4
        jne     @file
@hand:  lda     f:EX_ROW
        dec
        sta     f:B_ROW                 ; BestHand: row B_ROW + 1
        jsr     BestHand
        lda     #0
        sta     f:$7e0000 + V_PROSE
        sta     f:EX_KEY
        jsl     BestTfrC2
        rts

; x = the cell of list row a's text (bg row 6 + 2 a, column 8)
ExRowCell:
        asl
        clc
        adc     #6
        xba
        lsr2
        clc
        adc     #BEST_TXT + 8 * 2
        tax
        rts

; grey the row whose text cell is x (AchGreyRow: from its column 3)
ExGrey: txa
        sec
        sbc     #8 * 2
        sta     f:ACH_CELL
        jmp     AchGreyRow

; a label of the Extra screen (x = cell, y = its address)
ExLabel:
        lda     #(^ExtraTxtTitle) << 8
        jmp     BestStr

.a8
.include "extra_u.inc"
