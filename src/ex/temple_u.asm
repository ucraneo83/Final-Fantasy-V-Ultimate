; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/temple_u.asm                                                   |
; |                                                                         |
; | description: the sealed temple settles on the sea floor                 |
; +-------------------------------------------------------------------------+

; Event command $BF $1B, Advance's own (event 2054, the switch after the
; Cloister of the Dead; its rom, 0x080A847C): a shadow on the sand, the temple
; sinks from the top of the screen in 128 frames, every fourth with a bubble,
; the ground shakes under the dust, and its eyes light up. Steps, times and
; pictures are Advance's (tools/gba_temple.py, build/gba); the way down is
; longer here, as the screen is taller, in the same time.
; Called from bank c0 (EventCmd_bf1b) with the sea floor on the screen, the
; field's direct page; in the oam only the distance's sprites, which stay.

.export TempleSink_ext
.import RNGTbl, C0Rtl_u, WaitVBlank, TfrVRAM, ResetSprites, PlaySfx, InitFadeOut

; the scene's variables, a direct page on the stack
TS_T            = $00                   ; 2: frames since the temple appeared
TS_Y            = $02                   ; its y
TS_STEP         = $03                   ; 2: the step list
TS_LEFT         = $05                   ; frames left of the step
TS_N            = $06                   ; 2: scratch: bubble, count
TS_PX           = $08                   ; where the picture goes
TS_PY           = $09
TS_AT           = $0a                   ; scratch: attributes
TS_ON           = $0b                   ; what is drawn: 1 temple, 2 shadow, 4 bubbles
TS_H            = $0c                   ; 2: scratch (Height)
TS_SIZE         = $0e

TS_X            = 112                   ; the temple's x (the submarine's place)
TS_END          = 88                    ; and where it lands
TS_VRAM         = $6600                 ; the vehicles' tiles: nobody is here ($42 and
                                        ; colours 4 are the distance's, sprites 96-126)
TS_TILE         = (TS_VRAM - $6000) / 16
TS_PAL          = 5                     ; sprite palettes 5-7

; jsr to a routine of bank c0 on the field's direct page (it defines a
; nameless label: never branch to :+ across it)
.macro c0call target
        phd
        pea     $0b00
        pld
        phk
        per     :+ - 1
        pea     .loword(C0Rtl_u) - 1
        jml     f:target
:       pld
.endmacro

.segment "temple_code"

.a8
.i16

.proc TempleSink_ext
        phd
        longa
        tsc
        sec
        sbc     #TS_SIZE
        tcs
        inc
        tcd
        lda     #0
        sta     TS_T
        shorta
        stz     TS_ON
        jsr     Load
; the sand alone
        lda     #120
        jsr     Pause
; the shadow
        lda     #2
        sta     TS_ON
        lda     #TS_END
        sta     TS_Y
        lda     #9
        jsr     Pause
        lda     #$ae
        c0call  PlaySfx
; down
        lda     #7
        sta     TS_ON
        ldx     #0
        stx     TS_T
@down:  ldx     TS_T
        jsr     Height
        sta     TS_Y
        jsr     Frame
        ldx     TS_T
        cpx     #128
        bne     @down
        lda     #TS_END
        sta     TS_Y
; it touches the ground
        lda     #$ca
        c0call  PlaySfx
        lda     #$05
        sta     a:$0b00+$d3             ; shake
        lda     #5
        sta     TS_ON
        ldx     #.loword(TempleDust)
        jsr     Steps
        lda     #$40                    ; still again (the field's own value)
        sta     a:$0b00+$d3
; the eyes
        lda     #1
        sta     TS_ON
        ldx     #.loword(TempleEyes)
        jsr     Steps
        c0call  InitFadeOut
        lda     #20
        jsr     Pause
        c0call  ResetSprites
        longa
        tsc
        clc
        adc     #TS_SIZE
        tcs
        lda     #0
        shorta
        pld
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ a frames of what TS_ON says ]

.proc Pause
:       pha
        jsr     Frame
        pla
        dec
        bne     :-
        rts
.endproc

; ---------------------------------------------------------------------------

; [ a step list (x), its pictures over the temple ]
; the eyes (palette TS_PAL + 2) on every other frame only, as in Advance: they glow

.proc Steps
@step:  stx     TS_STEP
        lda     f:TempleFrames & $ff0000,x
        cmp     #$ff
        beq     @end
        lda     f:1 + (TempleFrames & $ff0000),x
        sta     TS_LEFT
@frame: jsr     Begin
        ldx     TS_STEP
        lda     f:TempleFrames & $ff0000,x
        cmp     #TEMPLE_EYES
        bcc     :+
        lda     TS_T
        lsr
        bcc     @hid
        ldx     TS_STEP
        lda     f:TempleFrames & $ff0000,x
:       jsr     AtTemple
@hid:   jsr     Rest
        dec     TS_LEFT
        bne     @frame
        ldx     TS_STEP
        inx2
        bra     @step
@end:   rts
.endproc

; ---------------------------------------------------------------------------

; [ one frame ]

.proc Frame
        jsr     Begin
::Rest:
        lda     TS_ON
        and     #4
        beq     :+
        jsr     Bubbles
:       lda     TS_ON
        lsr
        bcc     :+
        lda     #0                      ; the temple
        jsr     AtTemple
:       lda     TS_ON
        and     #2
        beq     :+
        lda     #TS_X
        sta     TS_PX
        lda     #TS_END + 13
        sta     TS_PY
        lda     #TEMPLE_SHADOW
        jsr     Draw
:       ldx     TS_T
        inx
        stx     TS_T
        rts
.endproc

; [ the vertical blank, none of our sprites; y: the first entry ]

.proc Begin
        c0call  WaitVBlank
        ldy     #95 * 4
        lda     #$f0
:       sta     $0201,y
        dey4
        bpl     :-
        ldy     #0
        rts
.endproc

; ---------------------------------------------------------------------------

; [ a: the temple's y at frame x of its way (0-127) ]

.proc Height
        longa
        txa
        sta     TS_H
        asl
        adc     TS_H                    ; x 3
        asl2
        adc     TS_H                    ; x 13
        lsr4
        sec
        sbc     #16
        shorta
        rts
.endproc

; ---------------------------------------------------------------------------

; [ the bubbles ]
; bubble n leaves the temple's top at frame 4 n and rises a line a frame; what
; it looks like follows from its age, so nothing is kept of it

.proc Bubbles
        ldx     #0
@next:  stx     TS_N
        txa
        asl2
        cmp     TS_T                    ; (n < 32: 8 bits)
        beq     :+
        bcc     :+
        lda     TS_T + 1
        beq     @end                    ; not yet, nor those after it
:       lda     f:RNGTbl,x
        and     #$0f
        clc
        adc     #TS_X - 8
        sta     TS_PX
        longa
        txa
        asl2
        tax
        eor     #$ffff
        sec
        adc     TS_T                    ; its age
        shorta
        xba
        bne     @skip                   ; (more than 255)
        xba
        sta     TS_PY
        jsr     Height
        cmp     #$80
        bcs     @skip                   ; the temple was not in the picture yet
        sec
        sbc     TS_PY
        bcc     @skip                   ; above the screen
        xba
        lda     TS_PY
        cmp     #32                     ; 4 pictures of 8 frames
        bcs     @old
        lsr3
        bra     @pic
@old:   sbc     #32                     ; then two of 10 by turns
@turn:  sbc     #20
        bcs     @turn
        cmp     #.lobyte(-10)
        lda     #3
        adc     #0
@pic:   inc
        xba
        sta     TS_PY
        xba
        jsr     Draw
@skip:  lda     #0
        xba
        ldx     TS_N
        inx
        cpx     #32
        bne     @next
@end:   rts
.endproc

; ---------------------------------------------------------------------------

; [ picture a at the temple ]

.proc AtTemple
        xba
        lda     #TS_X
        sta     TS_PX
        lda     TS_Y
        sta     TS_PY
        xba
.endproc

; [ picture a at TS_PX, TS_PY; y: the next sprite's entry ]

.proc Draw
        longa
        and     #$00ff
        asl
        tax
        lda     f:TempleFrames,x
        clc
        adc     #.loword(TempleFrames)
        tax
        lda     #0
        shorta
        lda     f:TempleFrames & $ff0000,x
        beq     @end
@tile:  pha
        lda     f:1 + (TempleFrames & $ff0000),x
        clc
        adc     TS_PX
        sta     $0200,y
        lda     f:2 + (TempleFrames & $ff0000),x
        clc
        adc     TS_PY
        sta     $0201,y
        lda     f:3 + (TempleFrames & $ff0000),x
        clc
        adc     #TS_TILE
        sta     $0202,y
        lda     f:4 + (TempleFrames & $ff0000),x
        and     #$c0                    ; flips
        sta     TS_AT
        lda     f:4 + (TempleFrames & $ff0000),x
        and     #$03
        clc
        adc     #TS_PAL
        asl
        ora     #$30                    ; before everything
        ora     TS_AT
        sta     $0203,y
        inx4
        iny4
        pla
        dec
        bne     @tile
@end:   rts
.endproc

; ---------------------------------------------------------------------------

; [ tiles and colours ]

.proc Load
        ldx     #0
:       lda     f:TemplePal,x
        sta     a:$0c00 + (128 + 16 * TS_PAL) * 2,x
        inx
        cpx     #96
        bne     :-
        lda     #1                      ; a short nmi, or the blank is over before
        sta     a:$0b00+$52             ; the tiles, in two halves
        c0call  WaitVBlank
        ldx     #.loword(TempleTiles)
        stx     a:$0b00+$23
        lda     #^TempleTiles
        sta     a:$0b00+$25
        ldx     #TS_VRAM
        stx     a:$0b00+$2e
        ldx     #TS_HALF
        stx     a:$0b00+$2c
        c0call  TfrVRAM
        c0call  WaitVBlank
        ldx     #.loword(TempleTiles) + TS_HALF
        stx     a:$0b00+$23
        lda     #^TempleTiles
        sta     a:$0b00+$25
        ldx     #TS_VRAM + TS_HALF / 2
        stx     a:$0b00+$2e
        ldx     #TEMPLE_TILES * 32 - TS_HALF
        stx     a:$0b00+$2c
        c0call  TfrVRAM
        stz     a:$0b00+$52
        rts
.endproc

; ---------------------------------------------------------------------------

.include "temple_u.inc"                 ; tools/gba_temple.py (build/gba)
TS_HALF         = (TEMPLE_TILES / 2) * 32
TEMPLE_EYES     = 13                    ; the eyes' first picture
TempleTiles:
        .incbin "temple_tiles.dat"      ; tools/gba_temple.py (build/gba)
