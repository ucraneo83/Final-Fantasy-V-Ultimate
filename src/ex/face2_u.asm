; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/face2_u.asm                                                    |
; |                                                                         |
; | description: speaker portraits (ex/face_u.asm), later parts             |
; +-------------------------------------------------------------------------+

; In a segment of its own behind the others: code added in face_u.asm would
; move everything after it, and with it the timing of the battles.

.segment "face_ex"

.a8
.i16

; ---------------------------------------------------------------------------

; [ nmi (FaceNmi_ext): the map's tiles go back, in the nmi after this one ]

; A page without a portrait after one with it: this nmi also sets the text's
; plane 0 again (20 lines of the vertical blank), and with the tiles' 768
; bytes on top the line's first block of letters, sent after them, came too
; late and was lost ("ogle: Kupo!!!", event 1141).

RestoreLater:
        lda     f:F_REST
        cmp     #1
        beq     :+
        jmp     FaceNmi_ext::Restore
:       inc
        sta     f:F_REST
        rtl

; ---------------------------------------------------------------------------

; [ nmi (FaceNmi_ext): plane 0 of the text's tiles again, after the page clear ]

; In two halves, lines 1-2 and then 3-4 of the window (10 lines of the vertical
; blank each): with all four the new page's first letters came at line 258 of
; 261 at best, and any more work pushed them out.

.a8
.i16
FillHalf:
        stz     hVMAINC                 ; (step after the low byte)
        stz     hMDMAEN
        stz     hDMA0::CTRL
        lda     #<hVMDATAL
        sta     hDMA0::HREG
        ldx     #DLG_VRAM
        lda     S_CLR
        cmp     #2
        beq     :+
        ldx     #DLG_VRAM + DLG_VSIZE / 2
        stz     S_CLR
        bra     :++
:       inc     S_CLR
:       stx     hVMADDL
        ldx     #.loword(FillPlane0)
        stx     hDMA0::ADDR
        lda     #^FillPlane0
        sta     hDMA0::ADDR_B
        ldx     #DLG_VSIZE / 2
        stx     hDMA0::SIZE
        lda     #$01
        sta     hMDMAEN
        lda     #$80
        sta     hVMAINC
        rts

; ---------------------------------------------------------------------------

; [ take the portrait off: its sprites before its palette ]

; A page is loaded late in the frame, and the nmi often comes in the middle of
; Hide and Show. It sent FACE_OAM, the old portrait's sprites, with the palette
; already another one: a frame of garbage at a change of speaker. So the
; finished copy is dropped and the sprites go first; F_SHOWN too, which keeps
; FaceRowsNmi off the rows Hide masks.

.proc HideFirst
        stz     F_SHOWN
        longa
        lda     #0
        sta     f:F_SHADOW
        shorta
        jsr     HideBand
        lda     hDMA7::HREG
        cmp     #<hTM
        bne     :+
        lda     $5e                     ; ShowLoad's hdma off
        and     #$7f
        sta     $5e
        lda     #<hMOSAIC               ; and its channel as the field set it
        sta     hDMA7::HREG
        ldx     #$6a18
        stx     hDMA7::ADDR
:       jmp     Hide
.endproc

; ---------------------------------------------------------------------------

; [ the end of Show: its tiles go to vram, and the screens of its rows ]

; Under water (the sunken tower of Walse; the maps with layer setting 6 of
; _c05bb8) the sprites are on the sub-screen only, for the water's tint, and
; the window on the main screen covered the portrait. In the portrait's three
; rows the main screen shows the sprites too: hdma channel 7, the mosaic's,
; the only one not in use there.

SCREEN_IN       = $07                   ; the setting's main screen, bg1-bg3

.proc ShowLoad
        lda     #1
        sta     F_LOAD
        lda     $1110
        and     #$3f
        cmp     #6
        bne     @done
        lda     $5e
        bmi     @done                   ; (a mosaic is going on)
        lda     F_BAND                  ; the lines above its rows, in two
        lsr                             ; entries (128 at the bottom)
        sta     f:F_TMTBL
        sta     f:F_TMTBL + 2
        lda     #SCREEN_IN
        sta     f:F_TMTBL + 1
        sta     f:F_TMTBL + 3
        sta     f:F_TMTBL + 7
        lda     #48
        sta     f:F_TMTBL + 4
        lda     #SCREEN_IN | $10
        sta     f:F_TMTBL + 5
        lda     #1
        sta     f:F_TMTBL + 6
        lda     #0
        sta     f:F_TMTBL + 8
        stz     hDMA7::CTRL
        lda     #<hTM
        sta     hDMA7::HREG
        ldx     #.loword(F_TMTBL)
        stx     hDMA7::ADDR
        lda     #^F_TMTBL
        sta     hDMA7::ADDR_B
        lda     $5e
        ora     #$80
        sta     $5e
@done:  rts
.endproc

; ---------------------------------------------------------------------------

; [ nmi, before the frame's hdma: the portrait's rows show sprites ]

; The game writes the sprites' mask setting of all the window's rows again
; whenever it sends tiles of the window ($a6): the yes/no window took the
; portrait away that way (event 137, "You guys ready?"). Called only with a
; window open: a few cycles more in every nmi moved the fights by some frames.
; out: x = $0971

.proc FaceRowsNmi
        lda     F_MAGIC
        cmp     #F_MAGIC_VALUE
        bne     @done
        lda     F_MAGIC2
        cmp     #F_MAGIC2_VALUE
        bne     @done
        lda     F_SHOWN
        beq     @done
        lda     $53
        beq     @done                   ; a world map
        longa
        ldx     F_ROWX
        lda     f:HDMA_OBJSEL,x
        cmp     #OBJSEL_IN
        bne     @kept
        lda     #FACE_SEL
        sta     f:HDMA_OBJSEL,x
        sta     f:HDMA_OBJSEL+3,x
        sta     f:HDMA_OBJSEL+6,x
@kept:  lda     #0
        shorta
@done:  ldx     $0971
        rts
.endproc

; ---------------------------------------------------------------------------

; [ the menu's nmi, last (GradNmi_ext): the frame's hdma on ]

; The first frame of the menu can come so late that the picture has begun
; (from the maps with the trench's tiles it always did). The hardware sets a
; channel up only at the picture's start: switched on after it, channel 1 went
; on where the map had left it and wrote what it found there into colour 0:
; a red border around the menu until it closed. So then the gradient waits for
; the next frame.

GradStart:
        lda     f:hHVBJOY
        asl                             ; carry: still in the vertical blank
        lda     f:$7e750e
        bcc     :+
        ora     #$02
:       sta     f:hHDMAEN
        rtl
