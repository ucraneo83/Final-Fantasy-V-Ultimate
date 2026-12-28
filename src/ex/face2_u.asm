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
        jmp     Hide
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
