; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/title_u.asm                                                    |
; |                                                                         |
; | description: the title screen's menu (New Game, Load Game, Extra)       |
; +-------------------------------------------------------------------------+

; As FF6 Ultimate's (its ex/title_menu_ex.asm) and Advance's: under the logo
; "PRESS ANY BUTTON", then New Game, Load Game and Extra, the last two grey
; and passed over without a saved game. They are sprites 0-15 of the title
; cutscene ($f1), tiles $180-$1ff and sprite palettes 2 and 3 (kept, and put
; back when the staff roll starts: it has them for Boko and the others).
; A button while the logo still rises brings the menu at once. The menu waits;
; "PRESS ANY BUTTON" does not: the staff roll plays, and a button there comes
; back to the title.
; The ribbon "ULTIMATE" is there with the logo, over its reflection: sprites
; 16-51, 16 tiles more ($0b0-$0bf) and sprite palettes 0 and 1 (all put back
; for the staff roll).
; New Game starts the game at once; Load Game opens the load screen; Extra its
; screen (ex/extra.asm). B in either comes back here, on the same choice.

.export TitleInit_ext, TitleEarly_ext, TitleLogo_ext, TitleHide_ext
.export Boot_ext, TitlePick_ext, TitleBack_ext, TitleNew_ext, TitleOpen_ext, TitleLoadB_ext
.import CommonReturn, _c2a4f0
.include "sound/song_script.inc"

TM_SAVES        = $317b80               ; a saved game exists
TM_CUR          = $317b82               ; the hand's row: 0-2
TM_SHOWN        = $317b84               ; the menu is up
TM_CHOICE       = $317b86               ; 0 none, 1 New Game, 2 Load Game, 3 Extra
TM_BACK         = $317b88               ; the load menu was left with B
TM_PREV         = $317b8a               ; buttons of the last frame
TM_NEW          = $317b8c               ; pressed now
TM_PAL          = $317b8e               ; palettes: 0 to do, 1 one done, 2 both
TM_LOGO         = $317b90               ; the logo is up
TM_TIME         = $317b92
TM_KEEP         = $317ba0               ; the palettes that were there (128 bytes)
TM_SPR          = $317c20               ; and the sprites 16-51 (144 bytes),
TM_HIGH         = $317cb0               ; their high bits (9)

TM_OAM          = $0200
TM_TILE         = $80                   ; (of name page 1)
TM_ATTR         = $35                   ; page 1, palette 2, priority 3
TM_GREY         = $37                   ; palette 3
TM_CGRAM        = 128 + 2 * 16
TM_Y            = 138                   ; first row, 13 apart
TM_X            = 104
TM_HAND_X       = 84

.a8
.i16

; [ the title is loaded, the screen off ]
TitleInit_ext:
        php
        phb
        longai
        pea     $0000
        plb
        plb
        ldx     #0                      ; a file's magic number
        lda     #0
        sta     f:TM_SAVES
:       lda     f:$307ff8,x
        cmp     #$e41b
        bne     :+
        lda     #1
        sta     f:TM_SAVES
:       inx2
        cpx     #8
        bne     :--
        lda     f:TM_BACK               ; back from the load menu: the menu, on
        cmp     #1                      ; what was chosen
        bne     @first
        lda     f:TM_CHOICE
        dec
        sta     f:TM_CUR
        lda     #1
        bra     :+
@first: lda     f:TM_SAVES              ; Load Game, or New Game without a file
        sta     f:TM_CUR
        lda     #0
:       sta     f:TM_SHOWN
        lda     #0
        sta     f:TM_BACK
        sta     f:TM_CHOICE
        sta     f:TM_PAL
        sta     f:TM_LOGO
        sta     f:TM_TIME
        dec                             ; buttons held now do not count
        sta     f:TM_PREV
        shorta
        lda     #$80                    ; the tiles
        sta     hVMAINC
        ldx     #$5800
        stx     hVMADDL
        ldx     #$1801
        stx     hDMA0::CTRL
        ldx     #.loword(TitleGfx)
        stx     hDMA0::ADDR
        lda     #^TitleGfx
        sta     hDMA0::ADDR_B
        ldx     #$1000
        stx     hDMA0::SIZE
        lda     #$01
        sta     hMDMAEN
        ldx     #$4b00                  ; .. the ribbon's other 16
        stx     hVMADDL
        ldx     #$0200
        stx     hDMA0::SIZE
        sta     hMDMAEN
        stz     hVMAINC
        ldx     #143                    ; the sprites that are there
:       lda     TM_OAM + 64,x
        sta     f:TM_SPR,x
        dex
        bpl     :-
        ldx     #8
:       lda     TM_OAM + $204,x
        sta     f:TM_HIGH,x
        dex
        bpl     :-
        plb
        plp
        rtl

; [ a frame of the title while the logo rises / once it is up ]
; out: carry set to end the title
TitleEarly_ext:
        php
        longa
        lda     #0
        bra     TitleFrame
TitleLogo_ext:
        php
        longa
        lda     #1
TitleFrame:
        longi
        sta     f:TM_LOGO
        phb
        pea     $0000
        plb
        plb
        jsr     TitlePal
        lda     hSTDCNTRL1L
        pha
        eor     f:TM_PREV
        and     1,s
        sta     f:TM_NEW
        pla
        sta     f:TM_PREV
        lda     f:TM_SHOWN
        bne     @menu
        lda     f:TM_NEW
        and     #$f0f0                  ; a button (not the pad)
        beq     @draw
        lda     #1
        sta     f:TM_SHOWN
        lda     #$10
        jsr     TitleSound
        bra     @draw

@menu:  lda     f:TM_NEW
        bit     #$0c00                  ; up, down
        beq     @pick
        bit     #$0800
        bne     @up
        lda     f:TM_SAVES
        beq     @no                     ; nothing else is on
        lda     f:TM_CUR
        inc
        cmp     #3
        bne     @to
        lda     #0
        bra     @to
@up:    lda     f:TM_SAVES
        beq     @no
        lda     f:TM_CUR
        dec
        bpl     @to
        lda     #2
@to:    sta     f:TM_CUR
        lda     #$11
        jsr     TitleSound
        bra     @draw
@no:    lda     #$12
        jsr     TitleSound
        bra     @draw
@pick:  bit     #$1080                  ; start, a
        beq     @draw
        lda     f:TM_CUR
        inc
        sta     f:TM_CHOICE
        lda     #$10
        jsr     TitleSound
        jsr     TitleDraw
        plb
        plp
        sec
        rtl
@draw:  jsr     TitleDraw
        plb
        plp
        clc
        rtl

; [ sound effect a ]
.a16
TitleSound:
        php
        shorta
        sta     $1d00
        jsl     ExecSound_ext
        plp
        rts

; [ the four palettes (2, 3, 0, 1), one a frame, in what is left of the vertical
;   blank ]
.a16
TitlePal:
        lda     f:TM_PAL
        cmp     #4
        bcs     @done
        shorta
        lda     hHVBJOY
        bpl     @late
        longa
        lda     f:TM_PAL
        asl4
        tax                             ; x: colour (0 or 16)
        jsr     TitleColour
        longa
        txa
        asl
        tax
        phx
        shorta
        ldy     #32
:       lda     hRCGDATA
        sta     f:TM_KEEP,x
        inx
        dey
        bne     :-
        longa
        lda     1,s
        lsr
        jsr     TitleColour
        .a8
        plx
        ldy     #32
:       lda     f:TitleGfx + $1200,x
        sta     hCGDATA
        inx
        dey
        bne     :-
        longa
        lda     f:TM_PAL
        inc
        sta     f:TM_PAL
@done:  rts
@late:  longa
        rts

; [ a (a16, its low byte): colour of the four palettes -> cgram address (a8) ]
.a16
TitleColour:
        shorta
        clc
        adc     #TM_CGRAM - 128
        and     #63
        ora     #128
        sta     hCGADD
        rts
        .a16

; [ the ribbon: with the logo, or the menu ]
.a16
TitleRibbon:
        lda     f:TM_PAL
        cmp     #4
        bcc     @done
        lda     f:TM_SHOWN
        ora     f:TM_LOGO
        beq     @done
        ldx     #142
:       lda     f:TitleGfx + $1280,x
        sta     TM_OAM + 64,x
        dex2
        bpl     :-
        shorta
        ldx     #8
:       lda     f:TitleGfx + $1280 + 144,x
        sta     TM_OAM + $204,x
        dex
        bpl     :-
        longa
@done:  rts

; [ the sprites, in the list the cutscene's nmi sends ]
.a16
TitleDraw:
        jsr     TitleRibbon
        ldx     #15 * 4                 ; none
        lda     #$f000
:       sta     TM_OAM,x
        dex4
        bpl     :-
        lda     #$aaaa                  ; 16 x 16
        sta     TM_OAM + $200
        sta     TM_OAM + $202
        lda     f:TM_PAL
        cmp     #2
        bcc     @done                   ; not in their colours yet
        lda     f:TM_SHOWN
        bne     @menu
        lda     f:TM_LOGO
        beq     @done
        lda     f:TM_TIME               ; it blinks
        inc
        sta     f:TM_TIME
        and     #$003f
        cmp     #$0030
        bcs     @done
        ldy     #0
        lda     #(TM_Y + 13) << 8 | 72
        ldx     #TM_ATTR << 8 | TM_TILE
        pea     7
        jsr     TitleWord
        pla
@done:  rts

@menu:  ldy     #0
        lda     f:TM_CUR                ; the hand
        jsr     TitleRow
        clc
        adc     #2 << 8 | TM_HAND_X     ; (the letters start 2 lines down)
        sta     TM_OAM
        lda     #TM_ATTR << 8 | (TM_TILE + $46)
        sta     TM_OAM + 2
        ldy     #4
        lda     #TM_Y << 8 | TM_X
        ldx     #TM_ATTR << 8 | (TM_TILE + $20)
        pea     4
        jsr     TitleWord
        pla
        lda     #(TM_Y + 13) << 8 | TM_X
        ldx     #TM_ATTR << 8 | (TM_TILE + $28)
        jsr     @grey
        pea     4
        jsr     TitleWord
        pla
        lda     #(TM_Y + 26) << 8 | TM_X
        ldx     #TM_ATTR << 8 | (TM_TILE + $40)
        jsr     @grey
        pea     3
        jsr     TitleWord
        pla
        rts
; x in grey without a file
@grey:  pha
        lda     f:TM_SAVES
        bne     :+
        txa
        clc
        adc     #(TM_GREY - TM_ATTR) << 8
        tax
:       pla
        rts

; [ a: row -> its y in the high byte ]
TitleRow:
        pha
        asl
        asl
        clc
        adc     1,s                     ; x 5
        asl
        clc
        adc     1,s
        clc
        adc     1,s
        clc
        adc     1,s                     ; x 13
        clc
        adc     #TM_Y
        xba
        plx
        rts

; [ a: y, x; x: attributes, tile; y: place in the list (moved on); the stack:
;   sprites ]
TitleWord:
:       sta     TM_OAM,y
        pha
        txa
        sta     TM_OAM + 2,y
        inx2
        iny4
        pla
        clc
        adc     #16
        pha
        lda     5,s
        dec
        sta     5,s
        beq     :+
        pla
        bra     :-
:       pla
        rts

; [ the staff roll starts: the sprites and palettes as they were ]
.a8
TitleHide_ext:
        php
        phb
        longai
        pea     $0000
        plb
        plb
        ldx     #15 * 4
        lda     #$f000
:       sta     TM_OAM,x
        stz     TM_OAM + 2,x
        dex4
        bpl     :-
        stz     TM_OAM + $200
        stz     TM_OAM + $202
        ldx     #142
:       lda     f:TM_SPR,x
        sta     TM_OAM + 64,x
        dex2
        bpl     :-
        shorta
        ldx     #8
:       lda     f:TM_HIGH,x
        sta     TM_OAM + $204,x
        dex
        bpl     :-
        longa
        lda     f:TM_PAL
        cmp     #4
        bcc     @done
        ldx     #0                      ; a palette in each of four vertical
@pal:   shorta                          ; blanks
:       lda     hHVBJOY
        bmi     :-
:       lda     hHVBJOY
        bpl     :-
        longa
        txa
        lsr
        jsr     TitleColour
        .a8
        ldy     #32
:       lda     f:TM_KEEP,x
        sta     hCGDATA
        inx
        dey
        bne     :-
        cpx     #128
        bne     @pal
@done:  plb
        plp
        rtl

; ---------------------------------------------------------------------------

; [ power on (Start; a8 i16) ]
Boot_ext:
        lda     #0                      ; movie 0: the PSX opening (MSU-1)
        jsl     PlayMovie_ext
        lda     f:$002002               ; without the movies ("S-MSU1"): Advance's
        cmp     #'S'                    ; own opening (ex/intro_u.asm)
        bne     :+
        lda     f:$002003
        cmp     #'-'
        beq     :++
:       jsl     Intro_ext
:
        jsl     ClearBoot_ext           ; no cleared-game save in progress
        longa
        lda     #0
        sta     f:TM_BACK
        shorta
        lda     #0
        rtl

; [ boot: the title has ended; carry set: nothing chosen, show it again ]
TitlePick_ext:
        php
        longa
        lda     f:TM_CHOICE
        bne     :+
        plp
        sec
        rtl
:       plp
        clc
        rtl

; [ boot: the load menu has ended; carry set: back to the title ]
TitleBack_ext:
        php
        longa
        lda     f:TM_BACK
        lsr
        bcs     :+
        lda     #0
        sta     f:TM_CHOICE
        plp
        clc
        rtl
:       plp
        sec
        rtl

; [ the load menu starts (_c2a043); carry set: New Game, no screen ]
TitleNew_ext:
        php
        longa
        lda     f:TM_CHOICE
        cmp     #1
        beq     :+
        plp
        clc
        rtl
:       plp
        sec
        rtl

; [ the load screen is ready, the screen off (_c2a06b, a16); Extra instead? ]
.a16
TitleOpen_ext:
        lda     f:TM_CHOICE
        cmp     #3
        beq     :+
        rtl
:       pla                             ; (this return address)
        shorta
        pla
        jml     ExtraTitle              ; ex/extra.asm

; [ the title begins (a8 i16; the staff roll's song, unheard, is at $1d00: its
;   instruments are then there when the roll starts): Advance's title plays The
;   Prelude, the SNES's was silent ]
.export TitleMusic_ext
.a8
TitleMusic_ext:
        jsl     ExecSound_ext
        lda     #SONG::THE_PRELUDE
        sta     f:$001d01
        lda     #$01
        sta     f:$001d00
        lda     #$08
        sta     f:$001d02
        lda     #$0f
        sta     f:$001d03
        jml     ExecSound_ext

; [ the title has ended: the song again, for the load screen (a8, the command
;   at $1d00). New Game goes past that screen: its two seconds before the
;   opening's song are silent ]
.export TitleSong_ext
.a8
TitleSong_ext:
        lda     f:TM_CHOICE
        cmp     #1
        beq     :+
        jml     ExecSound_ext
:       rtl

; [ B in the load screen (_c2bdb5) ]
.a8
TitleLoadB_ext:
        longa
        lda     f:TM_CHOICE
        shorta
        bne     TitleLeave
        jml     _c2a4f0                 ; (not from the title)
TitleLeave:
        longa
        lda     #1
        sta     f:TM_BACK
        shorta
        jml     CommonReturn

.pushseg
.segment "ach_icons"                    ; (the code's bank is full)
TitleGfx:
        .incbin "title_menu.dat"        ; tools/gba_title.py (build/gba)
.popseg
