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

; the letters' shadow (below)
S_ADDR          := $1a24                ; word: vram of the block the shadow is of
S_CIN           := $1a26                ; word: bit r: the block before it has a
                                        ; letter pixel in its last column, row r
S_COUT          := $1a28                ; word: the same of this block
S_BITS          := $1a2a                ; words: scratch
S_PREV          := $1a2c
S_L             := $1a2e
S_R1            := $1a30
S_TMP           := $1a32
S_SEND          := $1a34                ; the shadow rows wait for the nmi
S_CLR           := $1a35                ; the page is being cleared: 1, then 2
SH_L            := $1a36                ; 13 rows: plane 0 of the left 8 pixels
SH_R            := $1a43                ; 13 rows: of the right 8 pixels
DLG_BLOCK       := $19a3                ; the 16-pixel block being drawn: 12 rows
                                        ; of its left byte, 12 of its right byte
DLG_VRAM        = $3000                 ; the text's tiles (26 x 8, tiles $300-)
DLG_VSIZE       = $0d00
F_MAGIC_VALUE   = $a5
F_MAGIC2_VALUE  = $3c

FACE_COUNT      = 14
FACE_SIZE       = 800
FACE_X          = 28                    ; screen position: x (8 from the inner
                                        ; edge, as Advance; text just after)
FACE_DY         = 8                     ; lines below its rows' first line
FACE_TILE       = $e0                   ; tile $1e0
FACE_VRAM       = $7e00
OBJ_PAL         := $0d00                ; sprite palette buffer (sent each nmi)
OAM_BUF         := $0200
HDMA_OBJSEL     := $7f6abc              ; pointers of the sprites' mask setting
OBJSEL_IN       = $6d6c                 ; ... inside the window ($bb)
OBJSEL_OUT      = $6d7c                 ; ... outside ($33)
; the portrait's rows: sprites unmasked, the colour window as inside ($b3;
; $33 also dropped window 2 from colour maths: a map's translucent water or
; night shade showed inside the window there). 16 bytes, one a line, in a
; part of bank $7f the field never touches (test/probe.lua RAMUSE)
FACE_SEL        = $5a00                 ; (bank $7f, the hdma's indirect bank)
FACE_SEL_VALUE  = $b3
; the sprite tiles the portrait takes ($1e0-$1ff), kept while it shows and
; put back when it goes: some maps' objects use them (the pirate ship)
FACE_SAVE       = $7f5700               ; 2 x 384 bytes
F_SAVED         = $7f5a10               ; the map's tiles are in FACE_SAVE
F_REST          = $7f5a11               ; the nmi puts them back
F_PALMAP        = $7f5a14               ; word: the map its palette is of
; while a portrait shows, the nmi sends a finished copy of the sprite buffer
; (made at the end of the field loop, after the portrait's sprites): on a
; frame the loop runs late the nmi came while the game was rebuilding the
; buffer, and the portrait's entries were empty or another sprite's (Tule:
; Faris's portrait flickered with the old man in it)
FACE_OAM        = $7f5b00               ; $220 bytes
F_SHADOW        = $7f5a16               ; word: F_SHADOW_ON: FACE_OAM is ready
F_SHADOW_ON     = $a55a                 ; (a word: bank $7f holds anything
                                        ; after a battle or at power on)
.import TfrSpritesDone
F_SAVEMAP       = $7f5a12               ; word: the map they are of (a map
                                        ; loaded since has its own: an event
                                        ; changes maps before the portrait
                                        ; goes, Faris's cabin -> the deck)

.segment "ex_text"

; 14 portraits (tools/gba_portraits.py; GBA graphics, made at build)
FaceGfx:
        .incbin "portraits_u.bin"

.segment "ex_code"

.export FaceCode_ext, FaceApply_ext, FaceClose_ext, FaceNmi_ext, FaceFrame_ext
.export ShadowNmi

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
        stz     S_SEND
        stz     S_CLR
        stz     S_ADDR
        stz     S_ADDR+1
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
        jne     @done
        lda     F_MAGIC2
        cmp     #F_MAGIC2_VALUE
        jne     @done
        longa                           ; the finished copy instead of the
        lda     f:F_SHADOW              ; buffer, and the game's own send is
        cmp     #F_SHADOW_ON
        php
        lda     #0
        plp
        shorta
        bne     @noshadow
        stz     hOAMADDL                ; (skipped: the same vertical blank)
        stz     hOAMADDH
        stz     hMDMAEN
        stz     hDMA0::CTRL
        lda     #<hOAMDATA
        sta     hDMA0::HREG
        ldx     #.loword(FACE_OAM)
        stx     hDMA0::ADDR
        lda     #^FACE_OAM
        sta     hDMA0::ADDR_B
        ldx     #$0220
        stx     hDMA0::SIZE
        lda     #$01
        sta     hMDMAEN
        longa
        lda     #.loword(TfrSpritesDone - 1) ; return to its rts
        sta     1,s
        lda     #0
        shorta
@noshadow:
; the page clear zeroes plane 1 of the text's tiles (the letters), 20 lines
; of the vertical blank; plane 0 (the shadow's holes) is set again in the nmi
; after it
        lda     S_CLR
        beq     @tiles
        cmp     #2
        beq     :+
        inc     S_CLR
        bra     @tiles
:       stz     S_CLR
        stz     hVMAINC                 ; (step after the low byte)
        stz     hMDMAEN
        stz     hDMA0::CTRL
        lda     #<hVMDATAL
        sta     hDMA0::HREG
        ldx     #DLG_VRAM
        stx     hVMADDL
        ldx     #.loword(FillPlane0)
        stx     hDMA0::ADDR
        lda     #^FillPlane0
        sta     hDMA0::ADDR_B
        ldx     #DLG_VSIZE
        stx     hDMA0::SIZE
        lda     #$01
        sta     hMDMAEN
        lda     #$80
        sta     hVMAINC
@tiles: lda     f:F_REST
        beq     :+
        jmp     Restore
:       lda     F_LOAD
        beq     @done
        lda     f:F_SAVED
        beq     @save
        longa                           ; saved on another map: this map's
        lda     f:$7e0ad6               ; tiles are the ones to keep
        cmp     f:F_SAVEMAP
        beq     :+
        lda     #0
        shorta
@save:  jmp     Save                    ; (this nmi; the tiles the next one)
.a16
:       lda     #0
        shorta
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

; the map's sprite tiles into FACE_SAVE (vram reads: $2139/$213a)
Save:   lda     #$80
        sta     hVMAINC
        stz     hMDMAEN
        lda     #$81                    ; b -> a, two registers
        sta     hDMA0::CTRL
        lda     #$39
        sta     hDMA0::HREG
        lda     #^FACE_SAVE
        sta     hDMA0::ADDR_B
        longa
        lda     #.loword(FACE_SAVE)
        sta     hDMA0::ADDR
        lda     #384
        sta     hDMA0::SIZE
        lda     #FACE_VRAM
        sta     hVMADDL
        lda     hRVMDATAL            ; (the prefetch: the first word)
        lda     #FACE_VRAM
        sta     hVMADDL
        shorta
        lda     #$01
        sta     hMDMAEN
        longa
        lda     #.loword(FACE_SAVE) + 384
        sta     hDMA0::ADDR
        lda     #384
        sta     hDMA0::SIZE
        lda     #FACE_VRAM + $100
        sta     hVMADDL
        lda     hRVMDATAL
        lda     #FACE_VRAM + $100
        sta     hVMADDL
        lda     f:$7e0ad6
        sta     f:F_SAVEMAP
        lda     #0
        shorta
        lda     #$01
        sta     hMDMAEN
        lda     #1
        sta     f:F_SAVED
        rtl

; FACE_SAVE back into vram
Restore:
        lda     #0
        sta     f:F_REST
        sta     f:F_SAVED
        longa
        lda     f:$7e0ad6
        cmp     f:F_SAVEMAP
        beq     :+
        lda     #0
        shorta
        rtl                             ; another map: its own tiles
.a16
:       lda     #0
        shorta
        lda     #$80
        sta     hVMAINC
        stz     hMDMAEN
        lda     #$01
        sta     hDMA0::CTRL
        lda     #<hVMDATAL
        sta     hDMA0::HREG
        lda     #^FACE_SAVE
        sta     hDMA0::ADDR_B
        longa
        lda     #.loword(FACE_SAVE)
        sta     hDMA0::ADDR
        lda     #384
        sta     hDMA0::SIZE
        lda     #FACE_VRAM
        sta     hVMADDL
        shorta
        lda     #$01
        sta     hMDMAEN
        longa
        lda     #.loword(FACE_SAVE) + 384
        sta     hDMA0::ADDR
        lda     #384
        sta     hDMA0::SIZE
        lda     #FACE_VRAM + $100
        sta     hVMADDL
        lda     #0
        shorta
        lda     #$01
        sta     hMDMAEN
        rtl
.endproc

; plane 0 of the text's tiles: set in the words of planes 0/1 (8 a tile),
; the low bytes of the words of planes 2/3 stay clear
.pushseg
.segment "ex_text"
FillPlane0:
.repeat DLG_VSIZE / 16
        .res    8, $ff
        .res    8, $00
.endrep
.popseg

; ---------------------------------------------------------------------------

; [ every frame, main thread (WaitVBlank): the portrait and its sprites ]

.proc FaceFrame_ext
        php
        shorta
        longi
        jsr     FaceInit
        lda     $a5
        beq     :+
        lda     #1                      ; the page is cleared in the next nmi
        sta     S_CLR
:       lda     $a7
        beq     :+
        phx                             ; a block of letters goes to vram in
        jsr     ShadowBlock             ; the next nmi: its shadow with it
        plx
:       lda     F_TARGET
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
        lda     F_SHOWN                 ; (its rows show sprites from now:
        beq     @done                   ; the band is cleared of the game's
        jsr     HideBand                ; already, before its own sprites)
        bra     @done
@same:  jsr     HideBand
        lda     F_LOAD
        bne     @done                   ; its tiles are not in vram yet
        jsr     Sprites
        jsr     Shadow
        bra     @kept
@done:  ply
        plx
@out:   lda     #0                      ; the game's buffer (no portrait)
        sta     f:F_SHADOW
        sta     f:F_SHADOW + 1
        plp
        rtl
@kept:  ply
        plx
        plp
        rtl

; the finished buffer into FACE_OAM (F_SHADOW clear while copying: an nmi
; then sends the game's buffer, complete at this point of the loop)
Shadow: longa
        lda     #0
        sta     f:F_SHADOW
        phb
        ldx     #$0200
        ldy     #.loword(FACE_OAM)
        lda     #$021f
        mvn     #$7e, #^FACE_OAM
        plb
        lda     #F_SHADOW_ON
        sta     f:F_SHADOW
        lda     #0
        shorta
        rts
.endproc

; ---------------------------------------------------------------------------

; [ take the portrait off ]

.proc Hide
        longa                           ; the palette back, on the same map
        lda     f:$7e0ad6               ; only (another map loaded its own:
        cmp     f:F_PALMAP              ; the cabin's went over the deck's)
        bne     @nopal
        lda     F_SLOT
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
@nopal: lda     #0
        shorta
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
        lda     f:F_SAVED               ; the map's tiles back (a portrait
        sta     f:F_REST                ; shown right after cancels it)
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
        ldx     #15
        lda     #FACE_SEL_VALUE
:       sta     f:$7f0000 + FACE_SEL,x
        dex
        bpl     :-
        lda     #0
        sta     f:F_REST
        longa
        lda     f:$7e0ad6
        sta     f:F_PALMAP
        ldx     F_ROWX
        lda     #FACE_SEL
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

; ===========================================================================

; The letters' shadow. Advance's dialogue letters have a shadow: the letter
; one pixel right, one down and both, where the letter is not (105 of its
; 141 glyphs exactly, the others but for a pixel at the glyph's edge).
;
; The text's tiles are 4bpp with plane 0 set (colour 1, the window's blue);
; the game draws a letter by setting plane 1 too (colour 3, white), 16
; pixels of 12 rows at a time (DLG_BLOCK, sent by the nmi when $a7 is set).
; The shadow is colour 0 there: plane 0 cleared, which lets the black
; backdrop through (the window's rows show nothing else below bg1). For each
; block sent, 13 rows of plane 0 follow it (the letters' rows and one more),
; made from the block here; the rightmost column's letter pixels go on to
; the next block's first column (S_COUT). The page clear sets plane 0 again
; (FaceNmi_ext).

; [ main thread: the shadow of the block that waits to be sent ]

.a8
.i16
.proc ShadowBlock
        longa
        lda     $a9                     ; the block's vram address
        cmp     S_ADDR
        beq     @have                   ; the same block again (more letters)
        sec
        sbc     #$0040
        cmp     S_ADDR
        bne     :+
        lda     S_COUT                  ; the block after the last one
        bra     :++
:       lda     #0                      ; a new line
:       sta     S_CIN
        lda     $a9
        sta     S_ADDR
@have:  stz     S_COUT
        stz     S_PREV
        lda     S_CIN
        sta     S_BITS
        ldx     #0
@row:   lda     #0
        cpx     #12
        bcs     :+                      ; (the row below the letters)
        shorta
        lda     DLG_BLOCK,x             ; left byte
        xba
        lda     DLG_BLOCK+12,x          ; right byte
        longa
:       sta     S_L
        lsr                             ; one pixel right
        ror     S_COUT                  ; (its last column: for the next block)
        lsr     S_BITS
        bcc     :+
        ora     #$8000                  ; (the block before's last column)
:       sta     S_R1
        ora     S_PREV                  ; and the row above, as it is and right
        sta     S_TMP
        lda     S_L
        eor     #$ffff
        and     S_TMP                   ; where no letter is: the shadow
        eor     #$ffff                  ; plane 0: clear there
        shorta
        sta     SH_R,x
        xba
        sta     SH_L,x
        longa
        lda     S_L
        ora     S_R1
        sta     S_PREV
        inx
        cpx     #13
        bne     @row
        lsr     S_COUT                  ; 13 bits rotated in: row 0 to bit 0
        lsr     S_COUT
        lsr     S_COUT
        lda     #0
        shorta
        lda     #1
        sta     S_SEND
        rts
.endproc

; ---------------------------------------------------------------------------

; [ nmi, after the block's letters were sent (DlgNmiUndo_ext): its shadow ]

; a8; the block's tiles: upper left at S_ADDR, lower left + 16 words, upper
; right + 32, lower right + 48; the letters' rows are 2-7 and 0-5

.a8
.proc ShadowNmi
        lda     S_SEND
        jeq     @done
        stz     S_SEND
        stz     hVMAINC                 ; step after the low byte (plane 0)
        stz     hMDMAEN
        stz     hDMA0::CTRL
        lda     #<hVMDATAL
        sta     hDMA0::HREG
        stz     hDMA0::ADDR_B
        longa
        lda     S_ADDR
        clc
        adc     #2
        sta     hVMADDL
        lda     #SH_L
        sta     hDMA0::ADDR
        lda     #6
        sta     hDMA0::SIZE
        shorta
        lda     #$01
        sta     hMDMAEN
        longa
        lda     S_ADDR
        clc
        adc     #16
        sta     hVMADDL
        lda     #7
        sta     hDMA0::SIZE
        shorta
        lda     #$01
        sta     hMDMAEN
        longa
        lda     S_ADDR
        clc
        adc     #34
        sta     hVMADDL
        lda     #SH_R
        sta     hDMA0::ADDR
        lda     #6
        sta     hDMA0::SIZE
        shorta
        lda     #$01
        sta     hMDMAEN
        longa
        lda     S_ADDR
        clc
        adc     #48
        sta     hVMADDL
        lda     #7
        sta     hDMA0::SIZE
        lda     #0
        shorta
        lda     #$01
        sta     hMDMAEN
        lda     #$80
        sta     hVMAINC
@done:  rts
.endproc
