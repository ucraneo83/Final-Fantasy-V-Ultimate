; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/config_u.asm                                                   |
; |                                                                         |
; | description: Config as Advance's (P6, the GBA menu look)                |
; +-------------------------------------------------------------------------+

; Advance's Config: the selected row's name in a window above the list (here
; the top-left window, beside "Config"), its help below the list (here the
; Config window's last two rows), Window Color as one row ("R n G n B n")
; whose A opens the three gauges (up/down a colour, right more, left less,
; B back). The menu's frame routine (_c2fc2f) calls CfgFrame_ext: in Config
; (state 9), when the cursor's row changed or the screen was drawn again (the
; name cell blank), it draws them and asks for the bg3 transfer. The
; Bestiary, Music Player, Achievements and gauge screens set CFG_EX while
; they use the Config window (nothing drawn then); it is cleared only when the
; menu opens its next screen (ClearSaveShow_ext, from _c2a06b, the screen off):
; cleared before the fade out, Config's help showed over them for two frames.

.import _c0f402, _c2f810, _c2f71c, _c2d447, _c2faf0
.export CfgFrame_ext, WinColor_ext

CFG_VAR         = SAVE_EX_LIVE + $380   ; not saved data
CFG_EX          = CFG_VAR + 0           ; an ex screen uses the Config window
CFG_LAST        = CFG_VAR + 2           ; cursor id drawn
CFG_CH          = CFG_VAR + 4           ; gauge screen: colour 0-2
CFG_KEY         = CFG_VAR + 6
CFG_T           = CFG_VAR + 8

CFG_NAME_CELL   = BEST_TXT + 3 * $40 + 2 * 2        ; top-left window
CFG_HELP_ROW    = 11                                ; rows 11, 12 (bg $1c)
CFG_COLOR_ROW   = 8                                 ; Window Color (bg $16)

; row k (12 px rows) column x: BEST_TXT + (6 + 2k) * $40 + 2x (bestiary.asm)

.a8
.i16

; [ the menu's frame routine (_c2fc2f, a8): Config's name, help, colours ]

CfgFrame_ext:
        php
        longai
        pha
        phx
        phy
        jsr     ShopFrame               ; (shop_u.asm)
        lda     $43                     ; menu state (dp $0100)
        and     #$00ff
        cmp     #$0009
        bne     @done
        lda     f:CFG_EX
        bne     @done
        lda     $55                     ; the cursor's id
        and     #$00ff
        cmp     f:CFG_LAST
        bne     @draw
        lda     f:$7e0000 + CFG_NAME_CELL
        and     #$03ff
        cmp     #BEST_BLANK             ; the screen was drawn again
        bne     @done
@draw:  lda     $55
        and     #$00ff
        sta     f:CFG_LAST
        jsr     CfgDraw
@done:  ply
        plx
        pla
        plp
        rtl

; [ draw the name, help and colour row for cursor id CFG_LAST; send bg3 ]
.a16
CfgDraw:
        lda     #1
        sta     f:$7e0000 + V_PROSE
        ldx     #CFG_NAME_CELL          ; blank the name and help cells
        ldy     #20
        jsr     CfgBlank
        ldx     #BEST_TXT + (6 + 2 * (CFG_HELP_ROW)) * $40 + 2 * 3
        ldy     #26
        jsr     CfgBlank
        ldx     #BEST_TXT + (6 + 2 * (CFG_HELP_ROW + 1)) * $40 + 2 * 3
        ldy     #26
        jsr     CfgBlank
        lda     f:CFG_LAST
        cmp     #14
        bcs     @colors
        asl
        sta     f:CFG_T
        tax
        lda     f:CfgNamePtrs,x
        tay
        ldx     #CFG_NAME_CELL
        jsr     BestLabel
        lda     f:CFG_T
        tax
        lda     f:CfgHelpAPtrs,x
        tay
        ldx     #BEST_TXT + (6 + 2 * (CFG_HELP_ROW)) * $40 + 2 * 3
        jsr     BestLabel
        lda     f:CFG_T
        tax
        lda     f:CfgHelpBPtrs,x
        tay
        ldx     #BEST_TXT + (6 + 2 * (CFG_HELP_ROW + 1)) * $40 + 2 * 3
        jsr     BestLabel
@colors:
        jsr     CfgColors
        lda     #0
        sta     f:$7e0000 + V_PROSE
        jsr     CfgSend
        rts

; [ the Window Color row: "R n  G n  B n" (the values 0-31 at $2ca6) ]
CfgColors:
        ldx     #BEST_TXT + (6 + 2 * (CFG_COLOR_ROW)) * $40 + 2 * 15
        ldy     #14
        jsr     CfgBlank
        ldx     #BEST_TXT + (6 + 2 * (CFG_COLOR_ROW)) * $40 + 2 * 15
        ldy     #.loword(CfgTxtR)
        jsr     BestLabel
        ldx     #BEST_TXT + (6 + 2 * (CFG_COLOR_ROW)) * $40 + 2 * 20
        ldy     #.loword(CfgTxtG)
        jsr     BestLabel
        ldx     #BEST_TXT + (6 + 2 * (CFG_COLOR_ROW)) * $40 + 2 * 25
        ldy     #.loword(CfgTxtB)
        jsr     BestLabel
        lda     f:$7e2ca6
        and     #$00ff
        ldx     #BEST_TXT + (6 + 2 * (CFG_COLOR_ROW)) * $40 + 2 * 18
        jsr     BestNum
        lda     f:$7e2ca7
        and     #$00ff
        ldx     #BEST_TXT + (6 + 2 * (CFG_COLOR_ROW)) * $40 + 2 * 23
        jsr     BestNum
        lda     f:$7e2ca8
        and     #$00ff
        ldx     #BEST_TXT + (6 + 2 * (CFG_COLOR_ROW)) * $40 + 2 * 28
        jsr     BestNum
        rts

; [ y cells from x (bank $7e): blank ]
CfgBlank:
        lda     #BEST_BLANK
:       sta     f:$7e0000,x
        inx2
        dey
        bne     :-
        rts

; [ bg3 buffer to vram at the next nmi (as _c2a698, without waiting) ]
CfgSend:
        shorta
        ldx     #0
:       lda     f:_c0f402,x
        sta     f:$7e7514,x
        inx
        cpx     #9
        bne     :-
        lda     #1
        sta     f:$7e7511
        longa
        rts

; ---------------------------------------------------------------------------

; [ Config's Window Color row: A (jml from the menu bank, a8 i16) ]

; The three gauges in the Config window (rows 1, 3, 5: _c0f0bd), each with
; its letter and value; up/down pick, right more, left less (0-31, as the
; SNES's gauges), B back to Config.

.a8
WinColor_ext:
        php
        longai
        lda     #1
        sta     f:CFG_EX
        lda     #0
        sta     f:CFG_CH
        jsr     WcDraw
@loop:  jsl     BestWaitC2
        longa
        lda     f:$00010a               ; buttons pressed (menu dp $0100)
        beq     @loop
        sta     f:CFG_KEY
        bit     #BJOY_B
        beq     :+
        jmp     @exit
:       bit     #BJOY_UP
        beq     :+
        lda     f:CFG_CH
        dec
        bpl     @ch0
        lda     #2
@ch0:   jmp     @ch
:       bit     #BJOY_DN
        beq     :+
        lda     f:CFG_CH
        inc
        cmp     #3
        bcc     @ch1
        lda     #0
@ch1:   jmp     @ch
:       bit     #BJOY_RT | BJOY_R
        beq     :+
        lda     #1
        bra     @value
:       bit     #BJOY_LT | BJOY_L
        beq     @loop
        lda     #$ffff
@value: sta     f:CFG_T
        lda     f:CFG_CH
        tax
        lda     f:$7e2ca6,x
        and     #$00ff
        clc
        adc     f:CFG_T
        bmi     @loop                   ; below 0
        cmp     #32
        bcs     @loop                   ; above 31
        shorta
        sta     f:$7e2ca6,x
        c2call  _c2f71c                 ; the settings ($0971: the colour)
        c2call  _c2d447                 ; to the palette buffer
        c2call  _c2faf0                 ; and to cgram
        longa
        jsr     WcDraw
        jmp     @loop
@ch:    sta     f:CFG_CH
        jsr     WcDraw
        jmp     @loop
@exit:  shorta
        lda     #$f0                    ; hide the hand
        sta     f:$7e0201
        jsl     BestOamC2
        longa
        plp
        jml     BestReturnC2

; [ the gauge screen ]
.a16
WcDraw:
        lda     #1
        sta     f:$7e0000 + V_PROSE
        jsr     BestClear
        ldx     #BEST_TXT + (6 + 2 * (1)) * $40 + 2 * 5
        ldy     #.loword(CfgTxtR)
        jsr     BestLabel
        ldx     #BEST_TXT + (6 + 2 * (3)) * $40 + 2 * 5
        ldy     #.loword(CfgTxtG)
        jsr     BestLabel
        ldx     #BEST_TXT + (6 + 2 * (5)) * $40 + 2 * 5
        ldy     #.loword(CfgTxtB)
        jsr     BestLabel
        lda     f:$7e2ca6
        and     #$00ff
        ldx     #BEST_TXT + (6 + 2 * (1)) * $40 + 2 * 8
        jsr     BestNum
        lda     f:$7e2ca7
        and     #$00ff
        ldx     #BEST_TXT + (6 + 2 * (3)) * $40 + 2 * 8
        jsr     BestNum
        lda     f:$7e2ca8
        and     #$00ff
        ldx     #BEST_TXT + (6 + 2 * (5)) * $40 + 2 * 8
        jsr     BestNum
        ldx     #BEST_TXT + (6 + 2 * (CFG_HELP_ROW)) * $40 + 2 * 3
        ldy     #.loword(CfgHelpA11)
        jsr     BestLabel
        ldx     #BEST_TXT + (6 + 2 * (CFG_HELP_ROW + 1)) * $40 + 2 * 3
        ldy     #.loword(CfgTxtMoreLess)
        jsr     BestLabel
        lda     #0
        sta     f:$7e0000 + V_PROSE
        c2call  _c2f810                 ; the gauges (_c0f0bd)
        lda     f:CFG_CH                ; the hand: row 1 + 2 x colour
        asl
        sta     f:B_ROW                 ; BestHand: row B_ROW + 1
        jsr     BestHand
        jsl     BestTfrC2
        rts

.a8
