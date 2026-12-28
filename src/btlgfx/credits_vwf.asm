; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: btlgfx/credits_vwf.asm                                            |
; |                                                                         |
; | description: the ending's character scenes, full names drawn in the     |
; |              GBA menu font                                              |
; +-------------------------------------------------------------------------+

; The ending's character scenes (event battles $51-$54, flag $80 of $3eef)
; draw in the 8x8 font:
; a header on bg1 (name, "LV99", the job, HP, MP, EXP; CreditsHead) and the
; learned abilities scrolling up on bg3 (one item every 16 frames, _c1931a:
; 2 rows of $bcb1 sent to the next line of a 32-item ring). The 8x8 names
; are short ("Freelner", "Barehndd"); here the job and each ability get the
; full name (BtlGetName_ext) drawn proportionally:
; - an ability: 11 tiles from column 21 (as the 8x8 name), bg3 tiles 512+,
;   16 a ring slot (vram $5000-$57ff: past the 32x64 bg3 tilemap, unused in
;   these scenes); a magic level as "White L1" (the 8x8 "L" and digit);
; - the job: bg1 tiles $41-$4e (codes the 8x8 font leaves blank).
; Letters are colour 3, the shadow colour 1 (the 8x8 font's: white, black).
; The tiles go through the battle's queued vram copy ($d0d6, sent by the
; nmi's _c1fd9c), the cells into $bcb1 as the 8x8 text's.
; Ram: bank $7f $0100-$03ff (the battle VWF's shadow rows: no battle text
; in these scenes; never read or written there, test/probe.lua RAMUSE).

.segment "btl_ex"

.a8
.i16

CR_BODY         = $0100                 ; bank $7f: 8 rows x 16 bytes
CR_SHAD         = $0180                 ; 8 rows x 16 bytes
CR_TILE         = $0200                 ; up to 14 tiles x 32 bytes
CR_PEN          = $03c0
CR_N            = $03c2
CR_K            = $03c4
CR_ROW          = $03c6
CR_TMP          = $03c8
CR_LEN          = $03ca
CR_I            = $03cc
CR_MAXP         = $03ce
CR_ID           = $03d0
CR_SLOT         = $03d2
CR_ATTR         = $03d4
CR_STR          = $03e0                 ; codes, $00 at the end (31 at most)

CR_LIST_ROW     = $bcb1 + $40           ; the item's letter row (bank $7e)
CR_LIST_COL     = $15
CR_LIST_TILES   = 11                    ; columns 21-31
CR_LIST_VRAM    = $5000                 ; bg3 tile 512 (chr base $4000)
CR_JOB_TILE     = $41
CR_JOB_TILES    = 14
CR_JOB_VRAM     = $7000 + CR_JOB_TILE * 16 ; bg1 (4bpp, chr base $7000)

.include "credits_codes.inc"            ; CreditsCharSp, CreditsCharL

; ---------------------------------------------------------------------------

; The header's text (_d0e169, $80 bytes copied). There the job follows "LV99-",
; short enough in Japanese; the English names ran behind the figure (from
; pixel 104 or so): the job takes the empty line under the level.
CreditsHead:
        .byte   $01,$01,$01,$01,$06,$03,$08,$00                 ; name
        .byte   $01,$06,$03,$03,$2b,$03,$35,$08,$05             ; "LV", level
        .byte   $01,$06,$03,$08,$0a                             ; job
        .byte   $01,$06,$03,$da,$dc,$ff,$08,$12                 ; HP
        .byte   $01,$06,$03,$db,$dc,$ff,$08,$13                 ; MP
        .byte   $01,$06,$03,$d9,$d5,$dc,$ff,$08,$0b,$00         ; EXP
        .res    $80 - (* - CreditsHead), 0

; ---------------------------------------------------------------------------

; The fortune teller Mr. Clio's page (_c1e999): the five labels of the
; Japanese text (_d0defa), without its counters ("times", "monsters").
PsychicStats:
        .include "psychic_stats.inc"            ; (gba_names.py)

; ---------------------------------------------------------------------------

; [ an ability line is made (_c1931a, after its 8x8 text is drawn) ]

; replaces "lda $ff03 / and #$1f"
CreditsLine_ext:
        php
        phb
        shorta
        longi
        longa
        lda     $cdfa                   ; this item: $b535 + $cdfa - 1
        and     #$00ff
        dec
        tax
        shorta
        lda     $b535,x
        cmp     #$fe                    ; $fe end, $ff "Learned:"
        jcs     @out
        sta     f:$7f0000 + CR_ID
        ldx     #BTLNAME_CMD            ; < $80 command, else passive
        jsl     BtlGetName_ext          ; -> $7e1b00
        lda     $ff03                   ; ring slot (16 slots: never two on
        and     #$0f                    ; screen at once)
        sta     f:$7f0000 + CR_SLOT
        lda     CR_LIST_ROW + CR_LIST_COL * 2 + 1
        ora     #$02                    ; tile 512+
        sta     f:$7f0000 + CR_ATTR
        pea     $7f7f
        plb
        plb
        jsr     CrCopyName
        lda     CR_ID                   ; magic: " L" and the level
        cmp     #$2c
        bcc     @draw
        cmp     #$4c
        bcs     @draw
        sec
        sbc     #$2c
        longa
        and     #$00ff
        tax
        shorta
        lda     f:LvDigit,x
        pha
        ldx     CR_LEN
        lda     #CreditsCharSp
        sta     CR_STR,x
        lda     #CreditsCharL
        sta     CR_STR + 1,x
        pla
        sta     CR_STR + 2,x
        stz     CR_STR + 3,x
@draw:  longa
        lda     #CR_LIST_TILES * 8 - 1  ; (the shadow's column)
        sta     CR_MAXP
        jsr     CrRender
        lda     #CR_LIST_TILES
        sta     CR_N
        lda     #16
        jsr     CrTiles
        lda     CR_SLOT
        and     #$00ff
        asl7                            ; 16 tiles x 8 words
        clc
        adc     #CR_LIST_VRAM
        tay
        lda     #CR_LIST_TILES * 16
        jsr     CrQueue
        shorta
        plb                             ; bank $7e: the cells
        phb
        lda     f:$7f0000 + CR_SLOT
        asl4
        sta     f:$7f0000 + CR_TMP      ; the slot's first tile (low byte)
        ldx     #0
        ldy     #0
:       tya
        clc
        adc     f:$7f0000 + CR_TMP
        sta     CR_LIST_ROW + CR_LIST_COL * 2,x
        lda     f:$7f0000 + CR_ATTR
        sta     CR_LIST_ROW + CR_LIST_COL * 2 + 1,x
        inx2
        iny
        cpy     #CR_LIST_TILES
        bne     :-
@out:   plb
        longa
        lda     #0                      ; b = 0: the caller's 16-bit maths
        plp                             ; use it (asl6 below, newlines)
.a8
        lda     $ff03
        and     #$1f
        rtl

; magic levels, abilities $2c-$4b (as _c13211): spellblade, white, black,
; time 1-6, summon 1-5, red 1-3
LvDigit:
        .repeat 4
        .byte   $54, $55, $56, $57, $58, $59
        .endrep
        .byte   $54, $55, $56, $57, $58
        .byte   $54, $55, $56

; ---------------------------------------------------------------------------

; [ the job name of the header (_c13112, small text $07-$0a, $0a) ]

; replaces "phy / ldy #1 / lda [$70],y / ply"; out: a = the job (carry
; clear), or carry set: drawn here (the ending's scenes)
CreditsJob_ext:
        phy
        ldy     #$0001
        lda     [$70],y
        ply
        php
        longa
        pha
        lda     $3eef                   ; battle flags: $80 the ending's
        and     #$0080                  ; character scenes (battles $51-$54)
        bne     @credits
        pla
        plp
        clc
        rtl
@credits:
        pla
        shorta
        phy
        ldx     #BTLNAME_JOB
        jsl     BtlGetName_ext          ; -> $7e1b00
        phb
        pea     $7f7f
        plb
        plb
        jsr     CrCopyName
        longa
        lda     #CR_JOB_TILES * 8 - 1
        sta     CR_MAXP
        jsr     CrRender
        lda     CR_PEN                  ; cells: the letters and the shadow
        clc
        adc     #8
        lsr3
        cmp     #CR_JOB_TILES
        bcc     :+
        lda     #CR_JOB_TILES
:       sta     CR_N
        lda     #32
        jsr     CrTiles
        ldy     #CR_JOB_VRAM
        lda     CR_N
        asl5
        jsr     CrQueue
        plb
        ply
        shorta
        ldx     #0
:       txa
        clc
        adc     #CR_JOB_TILE
        sta     ($bc),y                 ; as _c12dee: letter, no dakuten,
        lda     #$ff                    ; the flags in both rows
        sta     ($ba),y
        iny
        lda     $be
        sta     ($bc),y
        sta     ($ba),y
        iny
        inx
        txa
        cmp     f:$7f0000 + CR_N
        bne     :-
        sta     $fef5                   ; characters drawn
        longa
        lda     #0                      ; b = 0 (newline's 16-bit maths)
        plp
.a8
        sec
        rtl

; ---------------------------------------------------------------------------

; [ $7e1b00 -> CR_STR (db = $7f, a8); CR_LEN ]
.a8
CrCopyName:
        ldx     #0
:       lda     f:$7e1b00,x
        sta     CR_STR,x
        beq     :+
        inx
        cpx     #24
        bne     :-
        stz     CR_STR,x
:       stx     CR_LEN
        rts

; ---------------------------------------------------------------------------

; [ CR_STR into CR_BODY / CR_SHAD, up to CR_MAXP pixels (db = $7f) ]
.a16
CrRender:
        ldx     #$00fe
:       stz     CR_BODY,x
        dex2
        bpl     :-
        stz     CR_PEN
        stz     CR_I
@char:  ldx     CR_I
        lda     CR_STR,x
        and     #$00ff
        beq     @done
        sta     CR_TMP
        asl4
        clc
        adc     CR_TMP
        tax                             ; font record (17 bytes)
        lda     f:VwfFont,x             ; advance
        and     #$00ff
        clc
        adc     CR_PEN
        cmp     CR_MAXP
        beq     :+
        bcs     @done                   ; no room: the name ends here
:       stz     CR_ROW
@row:   lda     CR_PEN
        lsr3
        clc
        adc     CR_ROW
        tay
        lda     f:VwfFont + 1,x         ; letter row
        jsr     CrShift
        ora     CR_BODY,y
        sta     CR_BODY,y
        lda     f:VwfFont + 9,x         ; shadow row
        jsr     CrShift
        ora     CR_SHAD,y
        sta     CR_SHAD,y
        inx
        lda     CR_ROW
        clc
        adc     #16
        sta     CR_ROW
        cmp     #128
        bne     @row
        txa
        sec
        sbc     #8
        tax
        lda     f:VwfFont,x
        and     #$00ff
        clc
        adc     CR_PEN
        sta     CR_PEN
        inc     CR_I
        bra     @char
@done:  rts

; a: row byte, CR_PEN & 7 = shift; out: the word to or in at the pen's byte
CrShift:
        and     #$00ff
        xba
        phx
        pha
        lda     CR_PEN
        and     #7
        tax
        pla
        cpx     #0
        beq     :+
@s:     lsr
        dex
        bne     @s
:       plx
        xba
        rts

; [ CR_N tiles into CR_TILE: a = 16 (2bpp) or 32 (4bpp, planes 2/3 clear) ]
; letter = 3, shadow = 1, nothing = 0
CrTiles:
        sta     CR_TMP
        stz     CR_K
        ldx     #0
@tile:  lda     CR_K
        cmp     CR_N
        beq     @done
        stz     CR_ROW
@row:   lda     CR_K
        clc
        adc     CR_ROW
        tay
        lda     CR_BODY,y
        and     #$00ff
        sta     CR_I
        lda     CR_SHAD,y
        ora     CR_I
        and     #$00ff                  ; plane 0: letter or shadow
        xba
        ora     CR_I                    ; plane 1: letter
        xba
        sta     CR_TILE,x
        inx2
        lda     CR_ROW
        clc
        adc     #16
        sta     CR_ROW
        cmp     #128
        bne     @row
        lda     CR_TMP
        cmp     #32
        bne     :+
        ldy     #8
@zero:  stz     CR_TILE,x
        inx2
        dey
        bne     @zero
:       inc     CR_K
        bra     @tile
@done:  rts

; [ queue CR_TILE to vram y, a bytes (the battle's queued copy, $d0d6) ]
CrQueue:
        pha
        shorta
:       lda     f:$7ed0d6               ; the one before: sent by the nmi
        bne     :-
        longa
        pla
        sta     f:$7ed0dc
        tya
        sta     f:$7ed0da
        lda     #CR_TILE
        sta     f:$7ed0d7
        shorta
        lda     #$7f
        sta     f:$7ed0d9
        lda     #1
        sta     f:$7ed0d6
        longa
        rts

.a8
