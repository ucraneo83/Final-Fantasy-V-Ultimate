; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/grad_u.asm                                                     |
; |                                                                         |
; | description: the gradient of the field and battle windows (R4)          |
; +-------------------------------------------------------------------------+

; As Advance: each window has the whole ramp of the menus (menu_u.asm: 18
; shades of the window colour, from 5 steps brighter to 12 darker), fitted
; to its height. The windows are filled with colour 1 of bg3 palette 0; in
; battle the text has 4 palettes, so there one of the 4 is set each line.
; The hdma tables are made when a map or a battle is loaded, in sram past
; the field data kept during battles, and used in the nmi: channel 0 in the
; field, 4 in battle (both are the nmi's own dma channels, so they are set up
; after its last dma). Only while the palette holds the plain window colour:
; not when a fade or a flash changes it.

.export GradFldInit_ext, GradFldNmi_ext, GradFldOff_ext, GradBtlInit_ext, GradBtlNmi_ext
.export BtlNmiFast_ext
.import _c119ea

GR_LINE         = $317b54               ; scratch
GR_KIND         = $317b50               ; field window: 0 dialogue, 1 map title
GR_ON           = $317b52               ; the field's channel 0 is on
GR_SH           = $3478c0               ; the 18 shades
GR_FLD_BOT      = $347900               ; dialogue at the bottom
GR_FLD_MAP      = $347a00               ; the map title
GR_FLD_TOP      = $347a80               ; at the top (the inn: gil, yes/no below)
GR_BTL          = $347c00               ; battle

; entry: lines, cgram address, shade (x 2)
.macro gr_entry lines, cg, shade
        .byte   lines, cg, (shade) * 2
.endmacro

; a field window: the shades over h lines
.macro gr_ramp h
        .repeat GR_BANDS, b
        gr_entry ((b + 1) * (h)) / GR_BANDS - (b * (h)) / GR_BANDS, 1, b
        .endrepeat
.endmacro

; a battle window: a palette a line, in turn (each holds for 4 lines)
.macro gr_ramp4 h
        .repeat h, i
        .if (i * GR_BANDS + 27) / (h) >= GR_BANDS
        gr_entry 1, 1 + 4 * (i .mod 4), GR_BANDS - 1
        .else
        gr_entry 1, 1 + 4 * (i .mod 4), (i * GR_BANDS + 27) / (h)
        .endif
        .endrepeat
.endmacro

.macro gr_first4
        .repeat 4, i
        gr_entry 1, 1 + 4 * i, 0
        .endrepeat
.endmacro

GR_DLG_Y        = 19                    ; the fill's first line, its height
GR_DLG_H        = 72
GR_LOW_Y        = GR_DLG_Y + 7 * 16
GR_MSG_Y        = 10
GR_MSG_H        = 20
GR_CMD_Y        = 162
GR_CMD_H        = 50

GrFldBot:
        gr_entry 100, 1, 0              ; (at most 127 an entry)
        gr_entry GR_LOW_Y - 100, 1, 0
        gr_ramp GR_DLG_H
        .byte   0
GrFldTop:
        gr_entry GR_DLG_Y, 1, 0
        gr_ramp GR_DLG_H
        gr_entry 8, 1, 0                ; the borders between
        gr_ramp 24                      ; gil: 2 blocks of 16 lines
        gr_entry 8, 1, 0
        gr_ramp 40                      ; yes / no: 3
        .byte   0
GrFldMap:
        gr_entry GR_DLG_Y, 1, 0
        gr_ramp 24
        .byte   0
GrBtl:
        gr_first4
        gr_entry GR_MSG_Y - 4, 1, 0
        gr_ramp4 GR_MSG_H
        gr_first4
        gr_entry GR_CMD_Y - GR_MSG_Y - GR_MSG_H - 4, 1, 0
        gr_ramp4 GR_CMD_H
        .byte   0

.a16
.i16

; [ the 18 shades of the window colour ]
GrShades:
        jsr     GrSetup
        ldx     #0
@band:  jsr     GrColor
        lda     f:GR_OUT
        sta     f:GR_SH,x
        lda     f:GR_LVL
        dec
        sta     f:GR_LVL
        inx2
        cpx     #GR_BANDS * 2
        bne     @band
        rts

; [ x: list (this bank, $e0), y: its hdma table; the data bank is $34 ]
GrTable:
        shorta
        lda     f:$e00000,x
        sta     a:$0000,y
        beq     @done
        lda     f:$e00001,x
        sta     a:$0001,y
        sta     a:$0002,y
        longa
        lda     f:$e00002,x
        and     #$00ff
        phx
        tax
        lda     f:GR_SH,x
        plx
        sta     a:$0003,y
        inx3
        tya
        clc
        adc     #5
        tay
        bra     GrTable
@done:  longa
        rts

.macro gr_begin
        php
        longai
        phb
        pha
        phx
        phy
        pea     $3434
        plb
        plb
.endmacro

.macro gr_end
        ply
        plx
        pla
        plb
        plp
        rtl
.endmacro

; [ a map is loaded ]
GradFldInit_ext:
        gr_begin
        jsr     GrShades
        ldx     #.loword(GrFldBot)
        ldy     #.loword(GR_FLD_BOT)
        jsr     GrTable
        ldx     #.loword(GrFldTop)
        ldy     #.loword(GR_FLD_TOP)
        jsr     GrTable
        ldx     #.loword(GrFldMap)
        ldy     #.loword(GR_FLD_MAP)
        jsr     GrTable
        gr_end

; [ a battle is loaded ]
GradBtlInit_ext:
        gr_begin
        jsr     GrShades
        ldx     #.loword(GrBtl)
        ldy     #.loword(GR_BTL)
        jsr     GrTable
        gr_end

; [ the field's nmi starts: channel 0 back to its dma; data bank 0 ]
; (the hdma would start on what they leave there if they took too long)
.a8
GradFldOff_ext:
        lda     f:GR_ON
        beq     :+
        lda     #$00
        sta     f:GR_ON
        lda     $5e
        sta     hHDMAEN
:       rtl

; [ the field's nmi, after its last dma: the frame's hdma on ($5e) ]
; (a page of text cleared or a portrait can take it into the picture, to
; line 18: too late for the hardware's start of the channel, so it is always
; started by hand too, as if it had run since line 0)
GradFldNmi_ext:
        lda     $b5                     ; a window is open
        jeq     @off
        ldx     $0971
        cpx     $0c02
        bne     @off
        ldx     #.loword(GR_FLD_MAP)
        lda     f:GR_KIND
        bne     :+
        ldx     #.loword(GR_FLD_BOT)
        lda     $b4
        cmp     #$08
        beq     :+
        ldx     #.loword(GR_FLD_TOP)
:       stx     hDMA0::ADDR
        lda     #^GR_FLD_BOT
        sta     hDMA0::ADDR_B
        lda     #$03
        sta     hDMA0::CTRL
        lda     #<hCGADD
        sta     hDMA0::HREG
        lda     hHVBJOY
        asl
        lda     #$00
        bcs     :+                      ; in the vertical blank: line 0
        lda     hSTAT78                 ; (the low byte first)
        lda     hSLHV
        lda     hOPVCT
:       sta     f:GR_LINE
        lda     f:GR_FLD_BOT & $ff0000,x ; what is left of the first entry
        sec
        sbc     f:GR_LINE
        beq     :+
        bcs     :++
:       lda     #$01
:       sta     hDMA0 + $0a             ; its lines
        inx
        stx     hDMA0 + $08             ; its data (sent on the first line)
        lda     #$01
        sta     f:GR_ON
        ora     $5e
        sta     hHDMAEN
        lda     f:GR_LINE
        beq     @done
; started by hand: whether the first line sends the data or only counts is
; not certain on every console, so see which it did, and step past the data
:       bit     hHVBJOY                 ; (a line's end, and the next begins)
        bvc     :-
:       bit     hHVBJOY
        bvs     :-
        cpx     hDMA0 + $08
        bne     @done
        inx4
        stx     hDMA0 + $08
@done:  rtl
@off:   lda     $5e
        sta     hHDMAEN
        rtl

; [ the battle's nmi, after its dma on channel 4; data bank $7e ]
; ($bc84 is the frame's hdma, already on)
GradBtlNmi_ext:
        lda     $dbd3                   ; the credits
        bne     @off
        ldx     $0971
        cpx     $7e0b
        bne     @off
        cpx     $7e13
        bne     @off
        cpx     $7e1b
        bne     @off
        cpx     $7e23
        bne     @off
        lda     #<GR_BTL
        sta     f:hDMA4::ADDR
        lda     #>GR_BTL
        sta     f:hDMA4::ADDR + 1
        lda     #^GR_BTL
        sta     f:hDMA4::ADDR_B
        lda     #$03
        sta     f:hDMA4::CTRL
        lda     #<hCGADD
        sta     f:hDMA4::HREG
        lda     #<GR_BTL + 1            ; (also by hand, as in the field,
        sta     f:hDMA4 + $08           ; for an nmi just past the blank: the
        lda     #>GR_BTL                ; first entries are a line each)
        sta     f:hDMA4 + $09
        lda     #$01
        sta     f:hDMA4 + $0a
        lda     $bc84
        ora     #$10
        sta     f:hHDMAEN
@off:   rtl

; [ the battle's nmi vector: _c119ea in fast rom ]
; The battle's logic takes just under 2 or 3 frames a turn of its loop, and
; the hdma's share of each line pushed many over: the gauges ran up to a
; fifth slower. The nmi in fast rom gives that time back (the logic itself
; stays in slow rom, as the original).
BtlNmiFast_ext:
        longa
        pha
        shorta
        lda     #$01
        sta     f:$000000 | hMEMSEL
        longa
        pla
        phk                             ; the nmi's rti comes back here
        pea     .loword(@back)
        php
        jml     _c119ea
@back:  longa
        pha
        shorta
        lda     #$00
        sta     f:$000000 | hMEMSEL
        longa
        pla
        rti
