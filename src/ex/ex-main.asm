; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/ex-main.asm                                                    |
; |                                                                         |
; | description: FF5 Ultimate extension code and data (banks e0-ff)         |
; +-------------------------------------------------------------------------+

.p816

.include "macros.inc"
.include "hardware.inc"
.include "const.inc"

.export DlgNextLine_ext, DlgRenderNextLine_ext, DlgAdvance_ext
.export DlgLoadGlyph_ext

; ---------------------------------------------------------------------------

; english dialogue page: 4 lines of DLG_LINE bytes in wDlgBuf ($1b00),
; wDlgDakutenBuf at $1c00 (unused by english text, kept zero)
DLG_LINE = $3c
DLG_WIDTH = DLG_LINE * 4

; code of the letter being drawn (dakuten:code), set by the field renderer
wDlgCode := $1cf0

; field ram
FIELD_GLYPH_BUF := $1973        ; 4 columns x 12 rows, 1bpp

.segment "ex_code"

; ---------------------------------------------------------------------------

; [ next line start (dialogue loader) ]

; a16 in: buffer offset; out: offset of the next line (DLG_WIDTH at the end)

.a16
.i16
.proc DlgNextLine_ext
        cmp     #DLG_LINE
        bcs     :+
        lda     #DLG_LINE
        rtl
:       cmp     #DLG_LINE * 2
        bcs     :+
        lda     #DLG_LINE * 2
        rtl
:       cmp     #DLG_LINE * 3
        bcs     :+
        lda     #DLG_LINE * 3
        rtl
:       lda     #DLG_WIDTH
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ next line (dialogue renderer) ]

; a8 in: buffer offset (low byte); out: $ab = next line start; z set at the
; end of the page, else a = line number * 2 (index of the line's vram address)

.a8
.i16
.proc DlgRenderNextLine_ext
        ldx     #0
:       inx2                            ; x = (line + 1) * 2
        sec
        sbc     #DLG_LINE
        bcs     :-
        lda     f:NextLineTbl - 2,x
        sta     $ab
        stz     $ac
        cmp     #DLG_WIDTH
        beq     :+                      ; z set: page done
        txa                             ; z clear: a = (line + 1) * 2
:       rtl

NextLineTbl:
        .byte   DLG_LINE, 0, DLG_LINE * 2, 0, DLG_LINE * 3, 0, DLG_WIDTH, 0
.endproc

; ---------------------------------------------------------------------------

; [ advance the pen after a letter ]

; a8 in: pen position in the current 16-pixel block ($a8); out: a = $a8 =
; position + width of the letter in wDlgCode

.a8
.i16
.proc DlgAdvance_ext
        phx
        ldx     wDlgCode
        cpx     #$0100
        bcc     :+
        clc                             ; kanji (not used in english): 13
        adc     #13
        bra     @done
:       cpx     #$20
        bcc     @done                   ; control code: no width
        clc
        adc     f:DlgFontWidth - $20,x
@done:  sta     $a8
        plx
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ load a letter's graphics into the field glyph buffer ]

; a16 in: letter code ($20-$ff); out: a8, glyph in $1973-$198a, $198b-$19a2
; cleared (same as the japanese kana path)

.a16
.i16
.proc DlgLoadGlyph_ext
        sec
        sbc     #$20
        asl3
        sta     $0d
        asl
        clc
        adc     $0d
        tax
        shorta
        ldy     #0
:       lda     f:DlgFontGfx,x
        sta     FIELD_GLYPH_BUF,y
        lda     #0
        sta     FIELD_GLYPH_BUF + 24,y
        inx
        iny
        cpy     #24
        bne     :-
        rtl
.endproc

; ---------------------------------------------------------------------------

; english dialogue font (GBA dialogue font, made at build by tools/gba_font.py
; from the user's FF5 Advance ROM): codes $20-$ff, 24 bytes each
DlgFontGfx:
        .incbin "dlg_font.bin"

; advance width of each code ($20-$ff)
DlgFontWidth:
        .incbin "dlg_width.bin"

; ---------------------------------------------------------------------------
