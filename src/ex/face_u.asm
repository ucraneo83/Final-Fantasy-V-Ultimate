; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/face_u.asm                                                     |
; |                                                                         |
; | description: speaker portraits in the field dialogue window (advance)  |
; +-------------------------------------------------------------------------+

; Advance draws the speaker's portrait (32 x 40) at the left of the dialogue
; window and starts the text after it. Here the dialogue code $18 n at the
; start of a page (tools/gba_dlg_import.py) asks for portrait n on that page;
; the page's lines are indented by blank letters ($F0, $F1: 40 pixels).
;
; The window is bg1 tiles over the map (bg2 and the sprites are masked in its
; rectangle by window 2, hdma: $7f6a8a its edges, $7f6abb the sprites' mask
; setting, one entry of 16 lines a tile row). The portrait is six 16 x 16
; sprites, priority 3 (over bg1), in the three 16-line rows that hold it; in
; those rows the sprites' mask setting is the one of the rows outside the
; window, and every other sprite that reaches into them is hidden each frame
; (none could be seen there: the window covers the rows from edge to edge).
; The main thread does this where it waits for the frame (WaitVBlank); the
; nmi only sends the portrait's tiles.
; - tiles: sprite tiles $1e0-$1eb and $1f0-$1fb (vram $7e00, $7f00), which
;   the field leaves alone (party $6000, npcs $6500-, alt. party $7300,
;   overlays $7c00-$7dff);
; - palette: a sprite palette no sprite on the screen uses (3 to 0 first:
;   4-7 are their copies with colour math), saved and put back;
; - oam: six entries the map leaves hidden.
; Not on the world maps (mode 7): the page keeps its indent only.
;
; State in work ram the english dialogue leaves free ($19d3-$1a52).

.a8
.i16

F_MAGIC         := $19e0                ; F_MAGIC_VALUE once the state is clear
F_REQ           := $19e1                ; code $18 of the page being loaded: n + 1
F_TARGET        := $19e2                ; portrait + 1 the page shows (0: none)
F_SHOWN         := $19e3                ; portrait + 1 on the screen
F_LOAD          := $19e4                ; its tiles wait for the nmi (no sprites yet)
F_SLOT          := $19e5                ; its sprite palette (0-7)
F_ROWX          := $19e6                ; word: its first row's hdma entry * 3
F_GIVEUP        := $19e8                ; portrait + 1 that found no palette
F_BAND          := $19e9                ; first line of its three rows
F_ATTR          := $19ea                ; its sprites' attribute byte
F_MAGIC2        := $19eb                ; F_MAGIC2_VALUE (work ram holds anything at power on)
F_OAM           := $19ec                ; 6 words: oam offsets of its sprites
F_PAL           := $19f8                ; 32 bytes: the palette it took
F_USED          := $1a18                ; 8 bytes: palettes on the screen
F_I             := $1a20                ; scratch (the nmi keeps off the direct page)
F_OFS           := $1a22                ; word: the portrait's offset in FaceGfx
F_MAGIC_VALUE   = $a5
F_MAGIC2_VALUE  = $3c

FACE_COUNT      = 14
FACE_SIZE       = 800
FACE_X          = 20                    ; screen position: x
FACE_DY         = 8                     ; lines below its rows' first line
FACE_TILE       = $e0                   ; tile $1e0
FACE_VRAM       = $7e00
OBJ_PAL         := $0d00                ; sprite palette buffer (sent each nmi)
OAM_BUF         := $0200
HDMA_OBJSEL     := $7f6abc              ; pointers of the sprites' mask setting
OBJSEL_IN       = $6d6c                 ; ... inside the window ($bb)
OBJSEL_OUT      = $6d7c                 ; ... outside ($33)

.segment "ex_text"

; 14 portraits (tools/gba_portraits.py; GBA graphics, made at build)
FaceGfx:
        .incbin "portraits_u.bin"

.segment "ex_code"

.export FaceCode_ext, FaceApply_ext, FaceClose_ext, FaceNmi_ext, FaceFrame_ext

; ---------------------------------------------------------------------------

; [ first use: clear the state ]

.proc FaceInit
        lda     F_MAGIC
        cmp     #F_MAGIC_VALUE
        bne     @clear
        lda     F_MAGIC2
        cmp     #F_MAGIC2_VALUE
        beq     @done
@clear: stz     F_REQ
        stz     F_TARGET
        stz     F_SHOWN
        stz     F_LOAD
        stz     F_GIVEUP
        lda     #F_MAGIC_VALUE
        sta     F_MAGIC
        lda     #F_MAGIC2_VALUE
        sta     F_MAGIC2
@done:  rts
.endproc

; ---------------------------------------------------------------------------

; [ dialogue code $18 n (page loader): portrait n for this page ]

; $b1: the code's offset; out: $b1 at its second byte

.proc FaceCode_ext
        jsr     FaceInit
        ldx     $b1
        jsl     DlgReadByte1_ext
        inc
        sta     F_REQ
        inx
        stx     $b1
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ a page is loaded: what it asked for is what the window shows ]

.proc FaceApply_ext
        pha
        jsr     FaceInit
        lda     F_REQ
        sta     F_TARGET
        stz     F_REQ
        stz     F_GIVEUP
        pla
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ the window closes ]

.proc FaceClose_ext
        jsr     FaceInit
        stz     F_REQ
        stz     F_TARGET
        stz     F_GIVEUP
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ nmi, before the sprites are sent: the portrait's tiles ]

; (only this in the nmi: the pass over the 128 sprites took 27 lines of the
; vertical blank there, and the dialogue's letters, sent after it, were lost)

.proc FaceNmi_ext
        lda     F_MAGIC
        cmp     #F_MAGIC_VALUE
        bne     @done
        lda     F_MAGIC2
        cmp     #F_MAGIC2_VALUE
        bne     @done
        lda     F_LOAD
        beq     @done
        stz     F_LOAD
        lda     #$80
        sta     hVMAINC
        stz     hMDMAEN
        lda     #$01
        sta     hDMA0::CTRL
        lda     #<hVMDATAL
        sta     hDMA0::HREG
        lda     #^FaceGfx
        sta     hDMA0::ADDR_B
        longa
        lda     F_OFS
        clc
        adc     #.loword(FaceGfx)
        sta     hDMA0::ADDR
        lda     #384
        sta     hDMA0::SIZE
        lda     #FACE_VRAM
        sta     hVMADDL
        shorta
        lda     #$01
        sta     hMDMAEN
        longa
        lda     #384
        sta     hDMA0::SIZE
        lda     #FACE_VRAM + $100
        sta     hVMADDL
        lda     #0
        shorta
        lda     #$01
        sta     hMDMAEN
@done:  rtl
.endproc

; ---------------------------------------------------------------------------

; [ every frame, main thread (WaitVBlank): the portrait and its sprites ]

.proc FaceFrame_ext
        php
        shorta
        longi
        lda     F_MAGIC
        cmp     #F_MAGIC_VALUE
        bne     @out                    ; no page was loaded yet
        lda     F_MAGIC2
        cmp     #F_MAGIC2_VALUE
        bne     @out
        lda     F_TARGET
        ora     F_SHOWN
        beq     @out
        phx
        phy
        lda     F_TARGET
        cmp     F_SHOWN
        beq     @same
        lda     F_SHOWN
        beq     :+
        jsr     Hide
:       lda     F_TARGET
        beq     @done
        cmp     F_GIVEUP
        beq     @done
        jsr     Show
        bra     @done
@same:  lda     F_LOAD
        bne     @done                   ; its tiles are not in vram yet
        jsr     HideBand
        jsr     Sprites
@done:  ply
        plx
@out:   plp
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ take the portrait off ]

.proc Hide
        lda     F_SLOT                  ; the palette back
        longa
        and     #$0007
        asl5
        tax
        shorta
        ldy     #0
:       lda     F_PAL,y
        sta     OBJ_PAL,x
        inx
        iny
        cpy     #32
        bne     :-
        longa                           ; its rows mask the sprites again
        ldx     F_ROWX
        lda     #OBJSEL_IN
        sta     f:HDMA_OBJSEL,x
        sta     f:HDMA_OBJSEL+3,x
        sta     f:HDMA_OBJSEL+6,x
        lda     #0
        shorta
        jsr     HideBand                ; and its sprites off
        stz     F_SHOWN
        rts
.endproc

; ---------------------------------------------------------------------------

; [ put the portrait F_TARGET up (its sprites follow when its tiles are in) ]

.proc Show
        lda     $53
        jeq     @giveup                 ; a world map
        lda     $b5
        cmp     #$05
        jne     @done                   ; the window is not open yet
        lda     F_TARGET
        cmp     #FACE_COUNT + 1
        jcs     @giveup
; a sprite palette no sprite on the screen uses
        ldx     #7
:       stz     F_USED,x
        dex
        bpl     :-
        ldy     #0
@scan:  lda     OAM_BUF+1,y
        cmp     #$e0
        bcc     :+
        cmp     #$f1
        bcc     @next                   ; hidden
:       lda     OAM_BUF+3,y
        lsr
        and     #$07
        longa
        and     #$00ff
        tax
        shorta
        inc     F_USED,x
@next:  iny4
        cpy     #$0200
        bne     @scan
        ldy     #0
:       tyx
        lda     f:SlotOrder,x
        longa
        and     #$00ff
        tax
        shorta
        lda     F_USED,x
        beq     @slot
        iny
        cpy     #8
        bne     :-
@giveup:
        lda     F_TARGET                ; all in use: no portrait on this page
        sta     F_GIVEUP
        rts
@slot:  txa
        sta     F_SLOT
        asl
        ora     #$31                    ; priority 3, tiles $1xx
        sta     F_ATTR
; its palette (the one there is kept)
        lda     F_TARGET
        dec
        longa
        and     #$00ff
        asl
        tax
        lda     f:FaceOfs,x
        sta     F_OFS                   ; the portrait's offset in FaceGfx
        lda     F_SLOT
        and     #$0007
        asl5
        tax
        shorta
        ldy     #0
:       lda     OBJ_PAL,x
        sta     F_PAL,y
        inx
        iny
        cpy     #32
        bne     :-
        longa
        txa
        sec
        sbc     #32
        tay                             ; y: the palette in the buffer
        lda     F_OFS
        clc
        adc     #768
        tax                             ; x: the portrait's palette
        shorta
        lda     #32
        sta     F_I
:       lda     f:FaceGfx,x
        sta     OBJ_PAL,y
        inx
        iny
        dec     F_I
        bne     :-
; its rows show sprites: the first three of the window's five (48 lines:
; the border and the first two and a half lines of text)
        lda     $b4
        sta     F_BAND
        asl
        clc
        adc     F_BAND
        sta     F_ROWX
        stz     F_ROWX+1
        lda     F_BAND
        asl4
        sta     F_BAND
        longa
        ldx     F_ROWX
        lda     #OBJSEL_OUT
        sta     f:HDMA_OBJSEL,x
        sta     f:HDMA_OBJSEL+3,x
        sta     f:HDMA_OBJSEL+6,x
; six hidden oam entries, from the last down
        ldx     #0
        ldy     #$01fc
:       lda     OAM_BUF,y
        and     #$ff00
        cmp     #$f000
        bne     :+
        tya
        sta     F_OAM,x
        inx2
        cpx     #12
        beq     @got
:       dey4
        bpl     :--
:       lda     #$01fc                  ; (fewer than six: the last entry)
        sta     F_OAM,x
        inx2
        cpx     #12
        bne     :-
@got:   lda     #0
        shorta
        lda     F_TARGET
        sta     F_SHOWN
        lda     #1
        sta     F_LOAD                  ; the nmi sends its tiles; then the sprites
@done:  rts

SlotOrder:
        .byte   3,2,1,0,7,6,5,4
.endproc

FaceOfs:
.repeat FACE_COUNT, i
        .word   i * FACE_SIZE
.endrep

; ---------------------------------------------------------------------------

; [ hide every sprite that reaches into the portrait's rows ]

; a sprite at y shows on the lines y + 1 to y + 16 (large) or y + 8 (small)

.proc HideBand
        ldy     #0
@loop:  lda     OAM_BUF+1,y
        clc
        adc     #16
        sec
        sbc     F_BAND                  ; y - (first line - 16)
        cmp     #16 + 47
        bcs     @next                   ; below the rows, or hidden
        cmp     #8
        bcs     @hide
        longa                           ; in the 8 lines where only a large
        tya                             ; sprite reaches the rows: its size
        lsr2
        pha
        and     #$0003
        tax
        pla
        lsr2
        phy
        tay
        shorta
        lda     OAM_BUF+$200,y
        ply
        and     f:HiLarge,x
        beq     @next                   ; small: it ends above them
@hide:  lda     #$f0
        sta     OAM_BUF+1,y
@next:  iny4
        cpy     #$0200
        bne     @loop
        rts
.endproc

HiClear:
        .byte   %11111100, %11110011, %11001111, %00111111
HiLarge:
        .byte   %00000010, %00001000, %00100000, %10000000

; ---------------------------------------------------------------------------

; [ the portrait's six sprites ]

.proc Sprites
        stz     F_I                     ; sprite 0-5
@loop:  lda     F_I
        longa
        and     #$00ff
        asl
        tax
        ldy     F_OAM,x
        shorta
        lda     F_I
        and     #$01
        beq     :+
        lda     #16
:       clc
        adc     #FACE_X
        sta     OAM_BUF,y
        lda     F_I
        lsr
        asl4
        clc
        adc     F_BAND
        clc
        adc     #FACE_DY - 1            ; (a sprite shows one line below its y)
        sta     OAM_BUF+1,y
        lda     F_I
        asl
        clc
        adc     #FACE_TILE
        sta     OAM_BUF+2,y
        lda     F_ATTR
        sta     OAM_BUF+3,y
; high table: large, x < 256
        longa
        tya
        lsr2                            ; entry
        pha
        and     #$0003
        tax                             ; its two bits
        pla
        lsr2
        tay                             ; its byte
        shorta
        lda     f:HiClear,x
        and     OAM_BUF+$200,y
        ora     f:HiLarge,x
        sta     OAM_BUF+$200,y
        inc     F_I
        lda     F_I
        cmp     #6
        bne     @loop
        rts
.endproc
