; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/effect_u.asm                                                   |
; |                                                                         |
; | description: advance's own battle effects (dark arts, new commands)     |
; +-------------------------------------------------------------------------+

; Advance kept the SNES's effects (records, scripts, thread variables) and
; added its own in the same format: scripts $106-$186, one new script command
; ($BC n: small routines), new start functions ($3A-$3F), and pictures made of
; sprites placed one by one instead of a grid of 16 x 16 tiles. Its data is
; converted at build (tools/gba_effects.py -> eff_data.inc, eff_tiles_n.bin);
; the routines are here. docs/status.md, "Advance's battle effects".
;
; - The records, the script pointers and the scripts are the SNES's and
;   Advance's in one table each (btlgfx-main.asm reads them there).
; - EffLoad_ext, after an effect's record is read: scripts past $105 take
;   their 16 colours from Advance's palettes, and those with new pictures
;   have a "sheet": the pictures and their tiles.
;   Silence's seal is one too: the only picture Advance changed.
; - EffDraw_ext draws a thread's picture when the effect has a sheet.
; - Tiles: $100-$17F (vram $7000-$77FF) are four units of 32. A sheet's tiles
;   come in sets of one or two units; the first ones may be loaded before the
;   effect starts, the others when a picture asks for them, through the
;   game's own queue ($d0d6: up to 2 KB a vertical blank), in time for the
;   sprites drawn with them. While the queue is busy or every unit is in use
;   the thread keeps its last picture.
; - EffStart_ext: the threads as Advance's start functions leave them
;   (tables), EffCast_ext the same for the caster's effect.
; - EffBC_ext: the script command $BC.
;
; Battle ram: $7E:7D09-$7D28, the entries of sprites 0-7 in the effects' oam
; copy, which nothing reads or writes; $31:7C00-$7C3F, each thread's last
; picture.




.export EffRun_ext, EffLoad_ext, EffStart_ext, EffCast_ext, EffBC_ext, EffDraw_ext, EffSize_ext
.import AttackPal
.export AttackPal_ext
.export AttackAnimPropU, EffPlay_ext, EffTint_ext, EffMeteor_ext, EffSlash_ext
.import _c1014c, _c19be3
.import _c19d93, _c1b69c, _c17b43, _c17a93

.import AttackAnimScriptPtrs
.import C1Rtl_u, _c1fd27, _c1c099, _c1bdbf, _c1e45b, _c10996, _c109b9
.import _c1e058, _c1e0bc, _c1fbd9, _c1c409, _c102f2, _c1fc96
.import _c1df09, _c11aa6, _c1ded1

EF_ON           = $7d09                 ; the effect has a sheet
EF_CLK          = $7d0a                 ; oam copies made (low byte)
EF_SHT          = $7d0b                 ; 2: the sheet (bank of EffSheets)
EF_USET         = $7d0d                 ; 4: the set in each unit, $ff none
EF_UAGE         = $7d11                 ; 4: EF_CLK when last drawn from
EF_FIRST        = $7d15                 ; scratch: where the set goes
EF_TMP          = $7d16                 ; 2
EF_SZ           = $7d18                 ; 14: the oam's high table for sprites 8-63
EF_PAL          = $7d26                 ; 2: its palettes (from EffPals)
EF_LAST         = $317c00               ; 2 x 32: each thread's last picture

; jsr to a routine of bank c1 (registers and flags pass both ways; it defines
; a nameless label: never branch to :+ across it)
.macro c1call target
        phk
        per     :+ - 1
        pea     .loword(C1Rtl_u) - 1
        jml     f:target
:
.endmacro

; ---------------------------------------------------------------------------

.segment "eff_code"

.a8
.i16

; [ an effect's record was read: x = its offset, $f586-$f587 the script ]

EffLoad_ext:
        stz     EF_ON
        lda     $f587
        beq     @snes
        lda     $f586
        cmp     #$06
        bcs     @new
@no:    rtl
; Silence (script $0C): its seal, which on the SNES has a kanji; the colours
; are the SNES's
@snes:  lda     $f586
        cmp     #$0c
        bne     @no
        phx
        phy
        phb
        longa
        lda     #.loword(EffSheet_00c)
        bra     @sheet
        .a8
@new:   phx
        phy
        phb
; palettes: the effects' two sprite palettes
        lda     f:AttackAnimPropU+1,x
        and     #$7f
        longa
        asl5
        asl
        sta     EF_PAL
        jsr     LoadPals
; its sheet
        lda     $f586
        sec
        sbc     #$0106
        asl
        tax
        lda     f:EffSheetOf,x
        jeq     @out
@sheet: sta     EF_SHT
        shorta0
        lda     #$ff
        sta     EF_USET
        sta     EF_USET+1
        sta     EF_USET+2
        sta     EF_USET+3
        stz     EF_CLK
        ldx     #$000d
        lda     #$aa
@sz:    sta     EF_SZ,x
        dex
        bpl     @sz
        longa
        ldx     #$003e
        lda     #$0000
@last:  sta     f:EF_LAST,x
        dex2
        bpl     @last
        shorta0
; the sets to have from the start
        ldx     EF_SHT
        lda     f:EffBank0,x            ; how many
        beq     @on
        sta     EF_TMP
        stz     EF_TMP+1                ; the set
        stz     EF_FIRST                ; the unit
@pre:   lda     EF_TMP+1
        jsr     SetInfo                 ; x: its record
        ldy     EF_FIRST
        phx
        lda     f:EffSets+3,x           ; units
        sta     $72
        clr_a
        lda     EF_FIRST
        tax
@mark:  lda     EF_TMP+1
        sta     EF_USET,x
        stz     EF_UAGE,x
        inx
        dec     $72
        bne     @mark
        plx
        jsr     SetSource               ; $70 size, y vram, a:x source
        c1call  _c1fd27
        lda     EF_TMP+1
        jsr     SetInfo
        lda     f:EffSets+3,x
        clc
        adc     EF_FIRST
        sta     EF_FIRST
        inc     EF_TMP+1
        dec     EF_TMP
        bne     @pre
@on:    inc     EF_ON
@out:   shorta0
        plb
        ply
        plx
        rtl

; ---------------------------------------------------------------------------

; [ x = record of the sheet's set a ]

SetInfo:
        longa
        and     #$00ff
        pha                             ; (no variables: nmi and main call it)
        asl
        adc     1,s
        asl                             ; x 6
        plx
        ldx     EF_SHT
        clc
        adc     f:EffBank0+2,x          ; the sheet's sets (offset in EffSets)
        tax
        shorta0
        rts

; [ $70 = size, y = vram address of unit EF_FIRST, a:x = tiles; x = record ]

SetSource:
        longa
        lda     EF_FIRST
        and     #$00ff
        xba
        asl                             ; x $200
        adc     #$7000
        tay
        lda     f:EffSets+4,x
        sta     $70
        lda     f:EffSets,x
        pha
        shorta0
        lda     f:EffSets+2,x
        plx
        rts

; ---------------------------------------------------------------------------

; [ tiles of set $94: carry clear = there or on their way, $94 = the first ]
; (nmi) keeps y

EffTiles:
        ldx     #$0000
@find:  lda     EF_USET,x
        cmp     $94
        beq     @here
        inx
        cpx     #$0004
        bne     @find
        bra     @fetch
@here:  txa
        sta     EF_FIRST
@age:   lda     EF_CLK
        sta     EF_UAGE,x
        inx
        cpx     #$0004
        beq     :+
        lda     EF_USET,x
        cmp     $94
        beq     @age
:       lda     EF_FIRST
        asl5
        sta     $94
        clc
        rts
; not there: into the units longest out of use, if nothing else is queued
@fetch: lda     $d0d6
        jne     @wait
        phy
        lda     $94
        jsr     SetInfo
        lda     f:EffSets+3,x
        cmp     #$02
        beq     @two
; one unit (the last ones first: the sets of two need neighbours)
        ldy     #$0003
        lda     #$01
        sta     $9c                     ; (at least 2 copies old)
        lda     #$ff
        sta     EF_FIRST
@u1:    lda     EF_CLK
        sec
        sbc     EF_UAGE,y
        jsr     UnitOld
        cmp     $9c
        bcc     :+
        beq     :+
        sta     $9c
        tya
        sta     EF_FIRST
:       dey
        bpl     @u1
        bra     @got
; two in a row
@two:   ldy     #$0000
        lda     #$01
        sta     $9c
        lda     #$ff
        sta     EF_FIRST
@u2:    lda     EF_CLK
        sec
        sbc     EF_UAGE,y
        jsr     UnitOld
        sta     $9d
        iny
        lda     EF_CLK
        sec
        sbc     EF_UAGE,y
        jsr     UnitOld
        cmp     $9d
        bcc     :+
        lda     $9d
:       cmp     $9c
        bcc     :+
        beq     :+
        sta     $9c
        tya
        dec
        sta     EF_FIRST
:       cpy     #$0003
        bne     @u2
@got:   lda     EF_FIRST
        bmi     @full
        phx
        clr_a
        lda     f:EffSets+3,x
        sta     $9d
        lda     EF_FIRST
        tax
@put:   lda     EF_USET,x               ; the set that was here is gone, all of it
        cmp     #$ff
        beq     @take
        ldy     #$0003
@gone:  cmp     EF_USET,y
        bne     :+
        pha
        lda     #$ff
        sta     EF_USET,y
        pla
:       dey
        bpl     @gone
@take:  lda     $94
        sta     EF_USET,x
        lda     EF_CLK
        sta     EF_UAGE,x
        inx
        dec     $9d
        bne     @put
        plx
        lda     f:EffSets+2,x
        sta     $d0d9
        longa
        lda     f:EffSets,x
        sta     $d0d7
        lda     f:EffSets+4,x
        sta     $d0dc
        lda     EF_FIRST
        and     #$00ff
        xba
        asl
        adc     #$7000
        sta     $d0da
        shorta0
        inc     $d0d6
        ply                             ; they are sent before the sprites are
        lda     EF_FIRST
        asl5
        sta     $94
        clc
        rts
@full:  ply
@wait:  sec
        rts

; [ a = copies since unit y was used (an empty unit: long ago) ]

UnitOld:
        pha
        lda     EF_USET,y
        cmp     #$ff
        beq     :+
        pla
        rts
:       pla
        lda     #$fe
        rts

; ---------------------------------------------------------------------------

; [ draw thread y's picture (nmi; as _c165d7, whose variables it uses) ]

EffDraw_ext:
        lda     $d1e3,y
        longa
        and     #$00ff
        clc
        adc     $d1da,y
        jsr     FindFrame               ; x = the picture, 0: none
        bcs     @none
        cpx     #$0000
        beq     @none                   ; (an empty one)
        shorta0
        lda     f:EffFrames,x           ; its set of tiles
        sta     $94
        phx
        jsr     EffTiles
        plx
        bcc     @have
; not yet: the last picture again
        longa
        phx
        tya
        lsr3
        tax
        lda     f:EF_LAST,x
        plx
        tax
        shorta0
        cpx     #$0000
        beq     @end
        lda     f:EffFrames,x
        sta     $94
        phx
        ldx     #$0000
@old:   lda     EF_USET,x
        cmp     $94
        beq     @keep
        inx
        cpx     #$0004
        bne     @old
        plx
@end:   rtl
@none:  shorta0
        rtl
@keep:  txa                             ; (its age grows: the new set may need it)
        asl5
        sta     $94
        plx
        bra     @draw
@have:  longa
        phx
        txa
        sta     $9c
        tya
        lsr3
        tax
        lda     $9c
        sta     f:EF_LAST,x
        plx
        shorta0
@draw:  lda     f:EffFrames+1,x         ; sprites
        sta     $8c
; the thread's centre less half its script's frame: $8e, $90
        lda     $d1e6,y
        asl3
        sta     $9c
        stz     $9d
        lda     $d1dd,y
        jsr     SignA
        sec
        sbc     $9c
        clc
        adc     $d1e1,y
        sta     $90
        shorta
        lda     $d1e5,y
        asl3
        sta     $9c
        lda     $d1e7,y
        and     #$80
        sta     $96                     ; mirrored
        lda     $d1dc,y
        jsr     SignA
        sec
        sbc     $9c
        sta     $8e
        shorta0
        lda     $96
        beq     :+
        longa
        clr_a                           ; mirrored: every x from the centre
        sec
        sbc     $8e
        sta     $8e
        shorta0
:       longa
        lda     $8e
        clc
        adc     $d1df,y
        sta     $8e
        shorta0
        lda     $d1e7,y
        and     #$40
        beq     :+
        lda     #$02
:       eor     #$35                    ; (a sprite's own $02: the second palette)
        sta     $95
        lda     $d1e7,y
        and     #$20
        beq     :+
        lda     $95
        and     #$ef
        sta     $95
:       lda     #$c8                    ; the last line (Advance's 160: not below the windows)
        sta     $9e
        lda     $db6b
        beq     :+
        lda     #$90
        sta     $9e
        lda     $dbd3
        beq     :+
        lda     #$b0
        sta     $9e
:       stz     $9f
        inx2
; each sprite: x, y (words), tile, attributes (vh: flips, $02 the second
; palette, $01 16 x 16)
        phx
        ldx     EF_SHT
        lda     #$3c
        cpy     #$0000                  ; the thread: the first one has some
        beq     :+                      ; sprites of its own (the pool)
        sec
        sbc     f:EffBank0+4,x
:       sta     EF_FIRST
; Silence: a seal (16 sprites) the pool has no room for is left out, not cut
; (three fit; with a fourth target the first one's goes)
; Every effect pays for this test, and Pestilence fills its frames to the last
; cycles: 6 cycles more here made it 6 frames longer. The time was saved above
; (y was kept and read back, b cleared for nothing)
        cpx     #.loword(EffSheet_00c)
        bne     @pool
        lda     $92
        clc
        adc     $8c
        dec                             ; its last sprite
        cmp     EF_FIRST
        bcc     @pool
        plx
        rtl
@pool:  plx
@next:  lda     $92
        cmp     EF_FIRST
        jcs     @done
        lda     f:EffFrames+5,x
        sta     $98
        and     #$01
        asl3
        clc
        adc     #$08                    ; 8 or 16 wide
        sta     $9c
        stz     $9d
        longa
        lda     f:EffFrames+2,x         ; y
        clc
        adc     $90
        sta     $9a
        cmp     $9e
        bcc     @yok
        adc     $9c                     ; (carry set)
        beq     @skip
        bmi     @skip
        dec
        cmp     $9c
        bcs     @skip
@yok:   lda     $96
        and     #$00ff
        beq     :+
        clr_a                           ; mirrored
        sec
        sbc     f:EffFrames,x
        sec
        sbc     $9c
        bra     :++
:       lda     f:EffFrames,x           ; x
:       clc
        adc     $8e
        sta     EF_TMP
        lda     $f6
        and     #$00ff
        beq     :+
        lda     #$0100                  ; the battle mirrored
        sec
        sbc     $9c
        sec
        sbc     EF_TMP
        sta     EF_TMP
:       lda     EF_TMP
        cmp     #$0100
        bcc     @xok
        clc
        adc     $9c
        beq     @skip
        bmi     @skip
        dec
        cmp     $9c
        bcc     @xok
@skip:  shorta0
        jmp     @adv
@xok:   shorta0
; the high table: size and x bit 8
        phx
        lda     $92
        and     #$03
        sta     $9c
        lda     $98
        and     #$01
        asl
        sta     $9d
        lda     EF_TMP+1
        and     #$01
        ora     $9d
        asl2
        ora     $9c
        tax
        lda     f:HiBits,x
        sta     $9d
        clr_a
        lda     $9c
        tax
        lda     f:HiMask,x
        sta     $9c
        lda     $92
        lsr2
        tax
        lda     EF_SZ-2,x
        and     $9c
        ora     $9d
        sta     EF_SZ-2,x
        plx
; the sprite
        longa
        lda     $92
        and     #$00ff
        asl2
        tay
        shorta0
        lda     f:EffFrames+4,x
        clc
        adc     $94
        sta     $9c
        lda     $98
        and     #$c2
        eor     $95
        sta     $9d
        lda     $96
        lsr
        eor     $9d
        eor     $f7
        sta     $9d
        lda     $ef
        beq     @direct
        lda     EF_TMP
        sta     $7d09,y
        lda     $9a
        sta     $7d0a,y
        lda     $9c
        sta     $7d0b,y
        lda     $9d
        sta     $7d0c,y
        bra     @put
@direct:
        lda     EF_TMP
        sta     $0200,y
        lda     $9a
        sta     $0201,y
        lda     $9c
        sta     $0202,y
        lda     $9d
        sta     $0203,y
@put:   inc     $92
@adv:   longa
        txa
        clc
        adc     #$0006
        tax
        shorta0
        dec     $8c
        jne     @next
@done:  rtl

HiMask: .byte   $fc,$f3,$cf,$3f
HiBits: .byte   $00,$00,$00,$00, $01,$04,$10,$40, $02,$08,$20,$80, $03,$0c,$30,$c0

; [ a (signed byte) as a word; leaves longa ]

SignA:
        longa
        and     #$00ff
        cmp     #$0080
        bcc     :+
        ora     #$ff00
:       rts
.a8

; [ x = picture a (longa) in the sheet's ranges; carry set: not in the sheet ]

FindFrame:
        .a16
        sta     $9c
        lda     EF_SHT
        tax
        lda     f:EffBank0,x
        xba
        and     #$00ff                  ; ranges
        sta     $9e
@range: lda     $9c
        sec
        sbc     f:EffBank0+6,x          ; first
        bcc     @other
        cmp     f:EffBank0+8,x          ; how many
        bcs     @other
        asl
        adc     f:EffBank0+10,x         ; their pointers
        tax
        lda     f:EffFrames,x
        tax
        clc
        rts
@other: txa
        clc
        adc     #$0006
        tax
        dec     $9e
        bne     @range
        sec
        rts
        .a8

; ---------------------------------------------------------------------------

; [ the effects' oam copy was sent: the high table with it ]

EffSize_ext:
        inc     EF_CLK
        lda     EF_ON
        beq     @no
        ldx     #$000c
@loop:  lda     EF_SZ,x
        sta     $0402,x
        dex
        bpl     @loop
@no:    rtl

; ---------------------------------------------------------------------------

; [ the effect's two sprite palettes ]

.a16
LoadPals:
        ldx     EF_PAL
        ldy     #$0000
@pal:   lda     f:EffPals,x
        sta     $7e09+$0140,y
        inx2
        iny2
        cpy     #$0040
        bne     @pal
        rts
.a8

; [ start function $11 (Meteor's) loads the damage numbers' colours, which
;   Advance's effects would show: theirs again (the numbers load them too) ]

EffMeteor_ext:
        c1call  _c1014c
        lda     $f587
        beq     @no
        lda     $f586
        cmp     #$06
        bcc     @no
        longa
        jsr     LoadPals
        shorta0
@no:    rtl

; [ Slash's effect: its own, or Finisher's blow when that is what the queue
;   plays ($FC $0B, the blow's number in the second byte) ]

EffSlash_ext:
        ldx     #$010d
        ldy     #$0002
        lda     ($e7),y
        cmp     #$0b
        bne     @end
        ldy     #$0004
        lda     ($e7),y
        longa
        and     #$00ff
        clc
        adc     #$01af
        tax
        shorta0
@end:   rtl

; [ the comets' tint (start function $11): Advance's $14F and $150 darker ]

EffTint_ext:
        lda     #$ef
        sta     $7e
        lda     $f587
        beq     :+
        lda     $f586
        cmp     #$4f
        beq     @dark
        cmp     #$50
        bne     :+
@dark:  lda     #$bf
        sta     $7e
:       clr_a
        rtl

; [ the queue's command $FC $0B: effect $1AF + n, or the ones that follow
;   each other for a command, as Advance's routines (its table 0x079B..) ]

EffPlay_ext:
        c1call  _c19d93                 ; (the numbers before are done)
        ldy     #$0000                  ; whom it is aimed at, kept
        lda     ($eb),y
        pha
        ldy     #$0004
        lda     ($eb),y
        pha
        dey
        lda     ($eb),y
        pha
        lda     ($e7),y                 ; n
        jsr     @run
        ldy     #$0003
        pla
        sta     ($eb),y
        iny
        pla
        sta     ($eb),y
        ldy     #$0000
        pla
        sta     ($eb),y
        rtl

@run:   cmp     #<($1d3 - $1af)
        jcc     @one
        cmp     #<($1de - $1af)
        bcc     @future
        cmp     #<($1fb - $1af)
        beq     @future
        cmp     #<($1e4 - $1af)
        jcc     @one
        cmp     #<($1e7 - $1af)
        bcs     @blow
; Combine: the gun at one target (Advance 0x05A600), then the shot at all
        ldy     #$0003
        pha
        lda     #$80
        sta     ($eb),y
        pla
        jsr     @play
        lda     $03,s
        ldy     #$0003
        sta     ($eb),y
        iny
        lda     ($e7),y                 ; which shot
        longa
        and     #$00ff
        asl
        tax
        lda     f:EffShots,x
        tax
        shorta0
        jmp     @num
; a prediction (Advance 0x058968): against the party, whomever it hits; one
; picture (the first character's), but the judgment one for each
@future:
        pha
        ldy     #$0000
        lda     #$a0
        sta     ($eb),y
        ldy     #$0004
        clr_a
        sta     ($eb),y
        dey
        lda     $01,s
        cmp     #<($1d8 - $1af)
        beq     @each
        lda     #$80
        sta     ($eb),y
        pla
        jmp     @play
@each:  lda     #$f0
        sta     ($eb),y
        pla
        jsr     @play
        lda     #<($1d9 - $1af)         ; and what heals them
        jmp     @play
@blow:  cmp     #<($1f6 - $1af)
        jcc     @one
        cmp     #<($1fa - $1af)
        jcs     @one
; Finisher (Advance 0x05AA48): the light, a third of a second, then the way of
; the SNES's Slash: the attacker runs across, strikes (EffSlash_ext) and jumps
; back; and the colours again
        jsr     @play
        lda     #20
@wait:  pha
        c1call  _c102f2                 ; wait one frame
        pla
        dec
        bne     @wait
        ldy     #$0003                  ; as Slash ($13: its sounds and pose),
        lda     ($e7),y                 ; the blow's number after it
        sec
        sbc     #6
        iny
        sta     ($e7),y
        dey
        lda     #$13
        sta     ($e7),y
        c1call  _c19be3
        lda     #<($1fa - $1af)
        jmp     @play
@one:   cmp     #<($1f5 - $1af)         ; Predict: the stars, the wheel
        jne     @play
        jsr     @play
        lda     #<($1be - $1af)
@play:  longa
        and     #$00ff
        clc
        adc     #$01af
        tax
        shorta0
@num:   stz     $db6a
        c1call  _c1b69c
        rts

; [ start functions $3A-$3F: the threads as Advance starts them ]

EffCast_ext:                            ; (the caster's effect: no copies)
        lda     $d1bc
        and     #$3f
        cmp     #$3f
        beq     EffStart_ext
        rtl

EffStart_ext:
        lda     $f587
        beq     @no
        longa
        lda     $f586
        sec
        sbc     #$0106
        asl
        tax
        lda     f:EffInitOf,x
        beq     @noa
        pha
        shorta0
        plx
        lda     f:EffInits,x            ; $01 copy the target's thread, $02 32,
        inx                             ; $04 a set of threads for each target
        bit     #$04
        bne     @sets
        lsr
        pha
        bcc     @nocopy
        phx
        c1call  _c1c099
        plx
@nocopy:
        pla
        lsr
        bcc     @off8
        phx
        c1call  _c1bdbf
        plx
        ldy     #$01f0
        bra     @off
; ... but not when start function $3F runs the same script (Open Fire's $1E8,
; $1E9: the engine's threads as they are), $08: also then
@sets:  pha
        bit     #$08
        bne     @yes
        lda     $d1bc
        and     #$3f
        cmp     #$3f
        bne     @yes
        pla
        rtl
@yes:   pla
        jsr     TargetSets
        jmp     @next
@noa:   shorta0
@no:    rtl
@off8:  ldy     #$01f0                  ; (all 32: some run with one set)
@off:   clr_a
:       sta     $d3e7,y
        longa
        tya
        sec
        sbc     #$0010
        tay
        shorta0
        cpy     #$fff0
        bne     :-
; entries: thread, script, duration, delay, offset, mode (x, y)
@next:  lda     f:EffInits,x
        cmp     #$ff
        bne     :+
        rtl
:       longa
        and     #$00ff
        asl4
        tay
        lda     f:EffInits+1,x
        phx
        asl
        tax
        lda     f:AttackAnimScriptPtrs,x
        sta     $d3da,y
        plx
        shorta0
        lda     f:EffInits+3,x
        sta     $d3dd,y
        lda     f:EffInits+4,x
        sta     $d3de,y
        lda     f:EffInits+5,x
        sta     $d3df,y
        lda     f:EffInits+6,x          ; ($80: there but not started)
        and     #$80
        eor     #$80
        asl
        rol
        sta     $d3e7,y
        clr_a
        sta     $d1d8,y
        sta     $d1e3,y
        sta     $d5e1,y
        lda     f:EffInits+6,x
        and     #$7f
        sta     $7e
        longa
        txa
        clc
        adc     #$0007
        tax
        shorta0
        lda     $7e
        beq     @next
        longa
        lsr     $7e                     ; (reads $7f: only bit 0 counts)
        bcs     @abs
; $02: x, y from the target; the x changes side with the attacker's
        lda     $db50
        and     #$0040
        beq     @left
        lda     f:EffInits,x
        clc
        adc     $d1df,y
        bra     @x
@left:  lda     $d1df,y
        sec
        sbc     f:EffInits,x
@x:     sta     $d1df,y
        lda     f:EffInits+2,x
        clc
        adc     $d1e1,y
        bra     @y
@abs:   lda     f:EffInits,x
        sta     $d1df,y
        lda     f:EffInits+2,x
@y:     sta     $d1e1,y
        inx4
        shorta0
        jmp     @next

; [ start functions $3B, $3C: the engine has made a thread (0-7) for each
;   target; a set is those, in threads 0, 8, 16 or 24 on, with their script,
;   delay and place changed. The rest of the 32 are off.
;   a = the flags, x = the list: set, script, duration, delay +, x +, y +;
;   $ff ends it ]

TargetSets:
        and     #$02
        beq     @single
        phx
        c1call  _c1bdbf                 ; (threads 0-7 four times)
        plx
        bra     @mark
@single:
        phx                             ; one set: no others
        ldx     #$0080
@clr:   stz     $d3e7,x
        longa
        txa
        clc
        adc     #$0010
        tax
        shorta0
        cpx     #$0200
        bne     @clr
        plx
@mark:  stz     $7c                     ; the sets seen
@next:  lda     f:EffInits,x
        inx
        cmp     #$ff
        jeq     @rest
        pha
        phx
        lsr3
        tax
        lda     f:@bitf,x
        ora     $7c
        sta     $7c
        plx
        pla
        longa
        and     #$00ff
        asl4
        tay                             ; its first thread
        lda     f:EffInits,x
        phx
        asl
        tax
        lda     f:AttackAnimScriptPtrs,x
        plx
        sta     $7e
        shorta0
        lda     #$08
        sta     $7d
@one:   longa
        lda     $7e
        sta     $d3da,y
        shorta0
        lda     f:EffInits+2,x
        sta     $d3dd,y
        lda     $d3de,y
        clc
        adc     f:EffInits+3,x
        beq     :+
        bpl     :++
:       lda     #$01
:       sta     $d3de,y
        lda     f:EffInits+4,x
        jsr     SignA
        clc
        adc     $d1df,y
        sta     $d1df,y
        shorta0
        lda     f:EffInits+5,x
        jsr     SignA
        .a16
        clc
        adc     $d1e1,y
        sta     $d1e1,y
        tya
        clc
        adc     #$0010
        tay
        shorta0
        dec     $7d
        bne     @one
        longa
        txa
        clc
        adc     #$0006
        tax
        shorta0
        jmp     @next
; the sets it does not have
@rest:  phx
        ldx     #$0000
        ldy     #$0000
@set:   lda     $7c
        and     f:@bitf,x
        bne     @has
        lda     #$08
        sta     $7d
@off:   clr_a
        sta     $d3e7,y
        longa
        tya
        clc
        adc     #$0010
        tay
        shorta0
        dec     $7d
        bne     @off
        bra     @nset
@has:   longa
        tya
        clc
        adc     #$0080
        tay
        shorta0
@nset:  inx
        cpx     #$0004
        bne     @set
        plx
; a thread of its own after them ($1E2): the first target's, for the rest of
; its variables
        lda     f:EffInits,x
        cmp     #$ff
        beq     @end
        phx
        longa
        and     #$00ff
        asl4
        tay
        shorta0
        ldx     #$0000
@from:  lda     $d3e7,x
        bne     @copy
        longa
        txa
        clc
        adc     #$0010
        tax
        shorta0
        cpx     #$0080
        bne     @from
        bra     @no
@copy:  lda     #$10
        sta     $7d
@byte:  lda     $d1d8,x
        sta     $d1d8,y
        lda     $d3d8,x
        sta     $d3d8,y
        lda     $d5d8,x
        sta     $d5d8,y
        lda     $d7d8,x
        sta     $d7d8,y
        inx
        iny
        dec     $7d
        bne     @byte
@no:    plx
@end:   rts
@bitf:  .byte   1,2,4,8

; ---------------------------------------------------------------------------

; [ the loop of the effects with 32 threads: the SNES's (_c1e92c) moves 16 a
;   frame and Advance all of them, so its effects would take twice as long
;   (they are drawn as there, 16 a frame) ]

EffRun_ext:
@loop:  lda     #$02
        sta     $db38
        ldx     #$0000
        lda     #$20
        c1call  _c1c409
        lda     $74
        pha
        c1call  _c102f2                 ; wait one frame
        pla
        cmp     #$20
        bne     @loop
        rtl

; ---------------------------------------------------------------------------

; [ script command $BC n: x = the thread, y = the script's offset ]

EffBC_ext:
        iny
        lda     [$70],y
        cmp     #$3c
        bcs     @no
        longa
        and     #$00ff
        asl
        phx
        tax
        lda     f:@tbl,x
        sta     $7e
        plx
        shorta0
        pea     .loword(@ret) - 1
        jmp     ($007e)
@ret:
@no:    rtl
@tbl:   .addr   Bc00,Bc00,Bc00,Bc03,Bc04,Bc05,Bc06,Bc07 ; $00
        .addr   Bc08,Bc09,Bc0a,Bc0b,Bc0c,Bc0d,Bc0e,Bc0f
        .addr   Bc10,Bc11,Bc12,Bc13,Bc14,Bc15,Bc00,Bc17 ; $10
        .addr   Bc18,Bc19,Bc1a,Bc1b,Bc1c,Bc1d,Bc1e,Bc1f
        .addr   Bc20,Bc21,Bc00,Bc00,Bc24,Bc25,Bc26,Bc27 ; $20
        .addr   Bc28,Bc29,Bc2a,Bc2b,Bc2c,Bc2d,Bc2e,Bc2f
        .addr   Bc30,Bc31,Bc32,Bc33,Bc00,Bc35,Bc36,Bc00 ; $30
        .addr   Bc38,Bc39,Bc3a,Bc3b

Bc00:   rts

; [ $84 = the thread's number, $78 = its offset ]

ThreadNo:
        stx     $78
        longa
        txa
        lsr4
        sta     $84
        shorta0
        rts

; [ the script's last picture and this command again ]

Again:  dey3
        rts

; [ timer $d5e1 past a: the next of a + 1 ... pictures (in xba: how many) ]

.macro cycle time, frames
        lda     $d5e1,x
        inc     $d5e1,x
        cmp     #time + 1
        bcc     :+
        stz     $d5e1,x
        inc     $d7de,x
        lda     $d7de,x
        cmp     #frames
        bcc     :+
        stz     $d7de,x
:
.endmacro

; [ x of thread x += n when the attacker is a monster, -= n when it is not ]

.macro sideways n
        .local  @party, @set
        lda     $db50
        and     #$40
        longa
        bne     @party
        lda     $d1df,x
        clc
        adc     #n
        bra     @set
@party: lda     $d1df,x
        sec
        sbc     #n
@set:   sta     $d1df,x
        shorta0
.endmacro

.macro addy n
        longa
        lda     $d1e1,x
        clc
        adc     #.loword(n)
        sta     $d1e1,x
        shorta0
.endmacro

; [ the offsets from angle and radius ]

Round:  phy
        c1call  _c1e45b                 ; $86, $87
        ldx     $78
        ply
        rts

; [ the angle on by the thread's speed ]

Turn:   phy
        ldx     $84
        lda     $cefb,x
        c1call  _c10996
        ldx     $78
        ply
        rts

; the ghost flies in (Doomsday... $FA): $03 its way, $04 each step
Bc03:   lda     #$08
        jsr     Swing2
        lda     #$04
        bra     SwingSide
Swing2: pha
        jsr     ThreadNo
        pla
        phx
        ldx     $84
        sta     $cdfb,x
        sta     $ce3b,x
        lda     #$10
        sta     $ce7b,x
        lda     #$9b
        sta     $cebb,x
        plx
        rts

SwingSide:
        sta     $7e
        lda     $db50
        and     #$40
        bne     :+
        lda     $7e
        eor     #$ff
        inc
        sta     $7e
:       lda     $7e
        phx
        ldx     $84
        sta     $cefb,x
        plx
        jsr     Round
        lda     $86
        sta     $d1dc,x
        lda     $87
        sta     $d1dd,x
        stz     $d1e3,x
        rts

Bc04:   jsr     ThreadNo
        jsr     Round
        lda     $86
        sta     $d1dc,x
        lda     $87
        sta     $d1dd,x
        jsr     Turn
        cycle   1, 3
        sideways 2
        addy    1
        rts

Bc05:   cycle   1, 3
        rts

Bc06:   lda     $d7de,x                 ; 0, 1, 2 -> 0, 2, 4
        cmp     #$03
        bcs     :+
        asl
        sta     $d5e1,x
:       rts

Bc07:   sideways 1
        addy    -1
        inc     $d5e1,x
        lda     $d5e1,x
        cmp     #$09
        bcc     :+
        stz     $d5e1,x
:       phx
        clr_a
        lda     $d5e1,x
        tax
        lda     f:@pics,x
        plx
        sta     $d7de,x
        rts
@pics:  .byte   0,0,3,1,1,3,2,2,3

; $F9: threads 1 and 2, the cloud's two halves, sway up the screen
Bc08:   longa
        dec     $d1e1+$10
        dec     $d1e1+$20
        lda     $d5e1,x
        and     #$00ff
        bne     @back
        lda     $d1df+$10
        clc
        adc     #$0003
        sta     $d1df+$10
        lda     $d1df+$20
        clc
        adc     #$0003
        sta     $d1df+$20
        lda     $d1df+$10
        cmp     #$0091 + 8
        bcc     @y
        shorta0
        lda     #$01
        sta     $d5e1,x
        bra     @y
@back:  .a16
        lda     $d1df+$10
        sec
        sbc     #$0003
        sta     $d1df+$10
        lda     $d1df+$20
        sec
        sbc     #$0003
        sta     $d1df+$20
        lda     $d1df+$10
        cmp     #$0046 + 8
        bcs     @y
        shorta0
        stz     $d5e1,x
@y:     longa
        lda     $d1e1+$10
        cmp     #$0028 + 40
        shorta0
        bcc     @top
        jmp     Again
@top:   stz     $d3e7+$10
        stz     $d1d8+$10
        stz     $d3e7+$20
        stz     $d1d8+$20
        rts

; back n bytes of the script
Bc09:   iny
        sty     $7e
        lda     [$70],y
        sta     $80
        tya
        sec
        sbc     $80
        tay
        rts

; $F9: then twelve flashes of dark light (threads 3-14)
Bc0a:   phx
        phy
        ldx     #$0000
        ldy     #$0030
@loop:  lda     #$01
        sta     $d3e7,y
        lda     f:@tbl+2,x
        sta     $d3de,y
        clr_a
        xba
        lda     f:@tbl,x
        longa
        and     #$00ff
        sta     $d1df,y
        lda     f:@tbl+1,x
        and     #$00ff
        sta     $d1e1,y
        tya
        clc
        adc     #$0010
        tay
        shorta0
        inx3
        cpx     #3 * 12
        bne     @loop
        ply
        plx
        rts
@tbl:   .byte   90+8,60+40,5, 110+8,40+40,17, 30+8,30+40,31, 130+8,96+40,42
        .byte   70+8,78+40,54, 30+8,100+40,68, 40+8,90+40,9, 60+8,50+40,24
        .byte   100+8,70+40,37, 50+8,40+40,48, 110+8,30+40,61, 60+8,40+40,74

; $F6: the pool's bubbles (threads 1-7), each at four places in turn
Bc0b:   lda     $d5e1,x
        inc     $d5e1,x
        cmp     #$04
        bcs     @done
        sta     $7e
        pha
        phx
        longa
        txa
        lsr2                            ; (thread - 1) x 4
        sec
        sbc     #$0004
        shorta
        clc
        adc     $7e
        asl
        tax
        lda     f:@tbl,x
        sta     $80
        lda     f:@tbl+1,x
        plx
        sta     $d1e1,x
        stz     $d1e2,x
        lda     $80
        sta     $d1df,x
        stz     $d1e0,x
        pla
        beq     @done
        tya
        sec
        sbc     #$09
        tay
@done:  rts
@tbl:
        .byte   70+8,90+40, 48+8,78+40, 48+8,70+40, 68+8,58+40
        .byte   103+8,74+40, 64+8,120+40, 96+8,80+40, 120+8,80+40
        .byte   88+8,100+40, 108+8,108+40, 116+8,90+40, 98+8,60+40
        .byte   78+8,44+40, 90+8,110+40, 102+8,76+40, 112+8,70+40
        .byte   110+8,64+40, 78+8,58+40, 58+8,40+40, 86+8,68+40
        .byte   58+8,98+40, 38+8,96+40, 114+8,50+40, 148+8,68+40
        .byte   88+8,74+40, 90+8,40+40, 130+8,90+40, 78+8,90+40

; $F4: a puff at three places in turn
Bc0c:   lda     $d5e1,x
        inc     $d5e1,x
        cmp     #$03
        bcs     @done
        sta     $7e
        pha
        phx
        longa
        txa
        lsr4
        sta     $80
        asl
        adc     $80                     ; thread x 3
        shorta
        clc
        adc     $7e
        asl
        tax
        lda     f:@tbl,x
        sta     $80
        lda     f:@tbl+1,x
        plx
        sta     $d1e1,x
        stz     $d1e2,x
        lda     $80
        sta     $d1df,x
        stz     $d1e0,x
        pla
        beq     @done
        tya
        sec
        sbc     #$07
        tay
@done:  rts
@tbl:   .byte   46+8,80+40, 70+8,80+40, 86+8,40+40, 108+8,34+40, 98+8,110+40, 144+8,88+40
        .byte   90+8,100+40, 130+8,88+40, 134+8,74+40, 36+8,48+40, 108+8,100+40, 110+8,106+40
        .byte   80+8,58+40, 80+8,58+40, 98+8,66+40, 58+8,38+40, 148+8,50+40, 126+8,40+40
        .byte   102+8,74+40, 138+8,68+40, 150+8,96+40
        .byte   102+8,74+40, 138+8,68+40, 150+8,96+40

; $F3: the orb lets its four sparks go
Bc0d:   lda     #1
        sta     $d3de+$10
        sta     $d3dd+$10
        sta     $d3dd+$20
        sta     $d3dd+$30
        sta     $d3dd+$40
        lda     #10
        sta     $d3de+$20
        lda     #15
        sta     $d3de+$30
        lda     #20
        sta     $d3de+$40
        rts

Bc0e:   cycle   4, 8
        lda     $d5e1+$70
        inc     $d5e1+$70
        cmp     #$2d
        bcs     :+
        jmp     Again
:       rts

; $F3: back to the caster (a straight way, _c1e058)
Bc0f:   lda     $db50
        and     #$40
        longa
        bne     :+
        lda     $d5dc,x
        sec
        sbc     #38
        bra     @set
:       lda     $d5dc,x
        clc
        adc     #38
@set:   sta     $d5dc,x
        shorta0
        c1call  _c1e058
        rts

Bc10:   lda     $d3e6,x
        clc
        adc     #$08
        sta     $d3e6,x
        longa
        lda     $d3e4,x
        sec
        sbc     #$0008
        sta     $d3e4,x
        bmi     @there
        shorta0
        dey3
        c1call  _c1e0bc
        cycle   4, 8
        rts
@there: shorta0
        rts

; $F3: a spark goes half round the orb ($11 its way, $12 each step), the odd
; threads one way and the even ones the other
Bc11:   jsr     ThreadNo
        lda     #$08
        sta     $7e
        lda     $db50
        and     #$40
        beq     @left
        lda     #$c0
        sta     $80
        lda     $84
        lsr
        bra     @dir
@left:  lda     #$40
        sta     $80
        lda     $84
        eor     #$01
        lsr
@dir:   bcs     :+
        lda     #$f8
        sta     $7e
:       lda     $80
        cmp     #$c0
        longa
        beq     :+
        lda     $d5dc,x
        sec
        sbc     #$0013
        bra     @x
:       lda     $d5dc,x
        clc
        adc     #$0013
@x:     sta     $d1df,x
        shorta0
        phx
        ldx     $84
        lda     $7e
        sta     $cefb,x
        lda     $80
        sta     $ce7b,x
        stz     $cebb,x
        lda     #$13
        sta     $cdfb,x
        sta     $ce3b,x
        plx
        jsr     Round
        lda     $86
        sta     $d1dc,x
        lda     $87
        sta     $d1dd,x
        stz     $d1e3,x
        phy
        c1call  _c1fc96                 ; a picture of three
        ldx     $78
        ply
@mod:   cmp     #$03
        bcc     :+
        sbc     #$03
        bra     @mod
:       sta     $d7de,x
        rts

Bc12:   jsr     ThreadNo
        jsr     Round
        jsr     Turn
        phx
        ldx     $84
        lda     $cefb,x
        bmi     @back
        lda     $cebb,x
        plx
        cmp     #$81
        bcs     @half
        bra     @on
@back:  lda     $cebb,x
        plx
        cmp     #$80
        bcc     @half
@on:    lda     $86
        sta     $d1dc,x
        lda     $87
        sta     $d1dd,x
        dey3
@half:  cycle   4, 3
        rts

; $F5: the orb of ice comes round
Bc13:   lda     #$0e
        jsr     Swing2
        lda     $db50
        and     #$40
        longa
        bne     :+
        lda     $d1df,x
        sec
        sbc     #$0058
        bra     @set
:       lda     $d1df,x
        clc
        adc     #$00b4
@set:   sta     $d1df,x
        lda     $d1e1,x
        sec
        sbc     #$003c
        sta     $d1e1,x
        shorta0
        lda     #$06
        jmp     SwingSide

Bc14:   jsr     ThreadNo
        jsr     Round
        lda     $87
        sta     $d1dd,x
        jsr     Turn
        cycle   3, 3
        sideways 3
        addy    1
        rts

; $FC: the lights' next place
Bc15:   lda     $d5e1,x
        cmp     #$03
        bcs     @done
        inc     $d5e1,x
        sta     $7e
        asl2
        adc     $7e
        sta     $7e                     ; x 5
        phx
        longa
        txa
        lsr4
        shorta
        clc
        adc     $7e
        asl
        tax
        lda     f:@tbl,x
        sta     $7e
        lda     f:@tbl+1,x
        plx
        sta     $d1e1,x
        stz     $d1e2,x
        lda     $7e
        sta     $d1df,x
        stz     $d1e0,x
@done:  rts
@tbl:   .byte   140+8,100+40, 106+8,92+40, 84+8,104+40, 128+8,82+40, 68+8,78+40
        .byte   56+8,74+40, 88+8,86+40, 116+8,103+40, 96+8,87+40, 130+8,82+40
        .byte   136+8,92+40, 88+8,86+40, 146+8,82+40, 78+8,101+40, 108+8,81+40

; dark arts: the sparks that fly from the caster ($1A, until 32 pixels away)
Bc19:   longa
        lda     $d1df,x
        clc
        adc     #$000c
        sta     $d1df,x
        lda     $d1e1,x
        clc
        adc     #$0010
        sta     $d1e1,x
        shorta0
        rts

Bc1a:   jsr     ThreadNo
        jsr     Round
        phy
        ldx     $84
        lda     $cefb,x
        c1call  _c109b9
        ldx     $84
        lda     $ce3b,x
        ldx     $78
        ply
        cmp     #$20
        bcs     @there
        inc     $d5e1,x
        lda     $d5e1,x
        cmp     #$06
        bcc     :+
        stz     $d5e1,x
        inc     $d1e3,x
        lda     $d1e3,x
        cmp     #$03
        bcc     :+
        stz     $d1e3,x
:       lda     $86
        sta     $d1dc,x
        lda     $87
        sec
        sbc     #$08
        sta     $d1dd,x
        jmp     Again
@there: stz     $d1e3,x
        rts

; [ the thread's offsets from its angle and radius; the first picture ]

SetOff: jsr     Round
        lda     $86
        sta     $d1dc,x
        lda     $87
        sta     $d1dd,x
        rts

; [ angle a (its sine's a + $40), radius $7e, speed $7f ]

SetArc: phx
        ldx     $84
        sta     $ce7b,x
        clc
        adc     #$40
        sta     $cebb,x
        lda     $7e
        sta     $cdfb,x
        sta     $ce3b,x
        lda     $7f
        sta     $cefb,x
        plx
        rts

; [ the radius on by a ]

Widen:  phy
        ldx     $84
        c1call  _c109b9
        ldx     $78
        ply
        rts

; Predict ($1BE): a light goes out from the wheel's middle ($17 its way: one
; of the four quarters, $18 each step until 68 pixels away)
Bc17:   jsr     ThreadNo
        c1call  _c1fc96
        sta     $7c
        lda     $84
        cmp     #$05
        bcs     :+                      ; threads 1-4: a quarter each
        dec
        asl6
        sta     $7d
        lda     $7c
        and     #$3f
        clc
        adc     $7d
        sta     $7c
:       c1call  _c1fc96
        and     #$01
        clc
        adc     #$04
        sta     $7f
        lda     #$01
        sta     $7e
        lda     $7c
        jsr     SetArc
        jsr     SetOff
        stz     $d1e3,x
        rts

Bc18:   jsr     ThreadNo
        jsr     Round
        phx
        ldx     $84
        lda     $cdfb,x
        cmp     #$44
        bcs     @there
        lda     $cefb,x
        plx
        jsr     Widen
        lda     $86
        sta     $d1dc,x
        lda     $87
        sta     $d1dd,x
        dey3
        bra     @pic
@there: plx
@pic:   lda     #$04
        sta     $7e
        lda     $d7de,x
        cmp     #$02
        bcc     :+
        dec     $7e
:       inc     $d5e1,x
        lda     $d5e1,x
        cmp     $7e
        bcc     @done
        stz     $d5e1,x
        inc     $d7de,x
        lda     $d7de,x
        cmp     #$04
        bcc     @done
        stz     $d7de,x
@done:  rts

; the cannon, where the caster is
Bc24:   longa
        lda     $d5d8,x
        clc
        adc     #$0006
        sta     $d1df,x
        lda     $d5da,x
        clc
        adc     #$0028
        sta     $d1e1,x
        shorta0
        rts

; Predict ($1F5): three stars a third of a circle apart ($25-$27) go round
; ($28-$2A each step) and come together ($2B-$2D)
Bc25:   lda     #$40
        bra     Star
Bc26:   lda     #$95
        bra     Star
Bc27:   lda     #$ea
Star:   pha
        jsr     ThreadNo
        lda     #$19
        sta     $7e
        lda     #$0e
        sta     $7f
        pla
        jsr     SetArc
        jsr     SetOff
        stz     $d1e3,x
        rts

Bc28:
Bc29:
Bc2a:   jsr     ThreadNo
StarStep:
        lda     $d5e1,x                 ; every 8 steps the next of 4 pictures
        inc
        sta     $d5e1,x
        cmp     #$08
        bcc     :+
        stz     $d5e1,x
        inc     $d7de,x
        lda     $d7de,x
        and     #$03
        sta     $d7de,x
        phx
        asl2
        sta     $7e
        lda     $84                     ; threads 0-2
        clc
        adc     $7e
        tax
        lda     f:@pics,x
        plx
        sta     $d1e3,x
:       jsr     SetOff
        jmp     Turn
@pics:  .byte   3,6,10,0, 4,7,11,0, 5,8,12,0, 4,7,11,0

Bc2b:
Bc2c:
Bc2d:   jsr     ThreadNo
        jsr     StarStep
        lda     #$ff
        jsr     Widen
        phx
        ldx     $84
        lda     $ce3b,x
        plx
        cmp     #$02
        bcc     :+
        dey3
:       rts

; Predict ($1F5): dust drawn in ($2E its place, $2F each step), again until
; the stars have come together ($30)
Bc2e:   jsr     ThreadNo
        c1call  _c1fc96
        sta     $7c
        lda     $84
        cmp     #$07
        bcs     :+                      ; threads 3-6: a quarter each
        asl6
        sec
        sbc     #$c0
        sta     $7d
        lda     $7c
        and     #$3f
        clc
        adc     $7d
        sta     $7c
:       c1call  _c1fc96
        and     #$07
        clc
        adc     #$25
        sta     $7e
        c1call  _c1fc96
        and     #$03
        eor     #$ff                    ; -(n) - 4
        sec
        sbc     #$03
        sta     $7f
        lda     $7c
        jsr     SetArc
        jsr     SetOff
        stz     $d1e3,x
        stz     $d7de,x
        c1call  _c1fc96
        and     #$01
        bne     :+
        rts
:       lda     #$02
        sta     $d7de,x
        rts

Bc2f:   jsr     ThreadNo
        jsr     Round
        phx
        ldx     $84
        lda     $cdfb,x
        cmp     #$09
        bcc     @there
        lda     $cefb,x
        plx
        jsr     Widen
        lda     $86
        sta     $d1dc,x
        lda     $87
        sta     $d1dd,x
        jmp     Again
@there: plx
        rts

Bc30:   lda     $ce3b
        cmp     #$0c
        bcc     @end
        lda     $ce3b+1
        cmp     #$0c
        bcc     @end
        lda     $ce3b+2
        cmp     #$0c
        bcc     @end
        tya
        sec
        sbc     #$07
        tay
@end:   rts

; Combine ($1FC): four lights round the target ($31), 32 steps each ($32),
; two of their pictures behind it
Bc31:   jsr     ThreadNo
        lda     $84                     ; threads 1, 9, 17, 25: 1, 3, 5, 7
        lsr2
        ora     #$01
        asl5
        phx
        ldx     $84
        sta     $ce7b,x
        clc
        adc     #$40
        sta     $cebb,x
        lda     #$18
        sta     $cdfb,x
        lda     #$08
        sta     $ce3b,x
        lda     #$20
        sta     $cefb,x
        plx
        jmp     SetOff

Bc32:   jsr     ThreadNo
        jsr     Round
        phy
        ldx     $84
        lda     #$04
        c1call  _c10996
        ldx     $84
        lda     $cebb,x
        sta     $7e
        dec     $cefb,x                 ; steps left
        lda     $cefb,x
        ldx     $78
        ply
        cmp     #$00
        beq     @end
        lda     $7e
        lsr3
        and     #$01
        sta     $7e
        lda     $87
        bpl     :+
        lda     $7e
        ora     #$02
        sta     $7e
:       lda     $7e
        sta     $d1e3,x
        lda     $86
        sta     $d1dc,x
        lda     $87
        sta     $d1dd,x
        jmp     Again
@end:   stz     $d1e3,x
        rts

; prediction 0 ($1D3): the lights rise ($1B) until the last thread ends them
; ($1C); its rays twice, at two places ($1D)
Bc1b:   longa
        lda     $d1e1,x
        cmp     #40
        bmi     :+
        dec
        sta     $d1e1,x
        dey3
:       shorta0
        inc     $d5e1,x
        lda     $d5e1,x
        cmp     #$04
        bcc     @done
        stz     $d5e1,x
        inc     $d1e3,x
        lda     $d1e3,x
        cmp     #$04
        bcc     @done
        stz     $d1e3,x
@done:  rts

Bc1c:   phy
        phx
        ldx     #$0000
@loop:  longa
        lda     $d3da,x                 ; its script
        sta     $7c
        shorta0
        lda     $72
        sta     $7e
        lda     $d3df,x
        tay
@find:  lda     [$7c],y
        cmp     #$ff
        beq     @end
        iny
        bra     @find
@end:   tya
        sta     $d3df,x
        longa
        txa
        clc
        adc     #$0010
        tax
        shorta0
        cpx     #$0050
        bne     @loop
        plx
        ply
        rts

Bc1d:   lda     $d5e1,x
        bne     @done
        inc     $d5e1,x
        tya
        sec
        sbc     #$10
        tay
        cpx     #$0060
        beq     @six
        cpx     #$0070
        bne     @done
        longa
        lda     $d1df,x
        clc
        adc     #20
        sta     $d1df,x
        lda     $d1e1,x
        sec
        sbc     #10
        bra     @set
@six:   longa
        lda     $d1df,x
        sec
        sbc     #25
        sta     $d1df,x
        lda     $d1e1,x
        sec
        sbc     #5
@set:   sta     $d1e1,x
        shorta0
        lda     #$19
        sta     $d3de,x
@done:  rts

; prediction 8 ($1DB): the wind crosses the screen ($1E, $1F) with leaves
; ($20, $21), up and down as it goes
Bc1e:   jsr     ThreadNo
        phx
        ldx     $84
        stz     $ce7b,x
        stz     $cebb,x
        lda     #$0f
        sta     $cdfb,x
        sta     $ce3b,x
        lda     #$04
        sta     $cefb,x
        plx
        jsr     SetOff
        stz     $d1e3,x
        rts

Bc1f:   jsr     Drift
        inc     $d5e1,x
        lda     $d5e1,x
        cmp     #$03
        bcc     :+
        stz     $d5e1,x
        lda     $d1e3,x
        eor     #$01
        and     #$01
        sta     $d1e3,x
:       rts

Drift:  jsr     ThreadNo
        jsr     Round
        jsr     Turn
        lda     $87
        sta     $d1dd,x
        longa
        lda     $d1df,x
        clc
        adc     #3
        sta     $d1df,x
        cmp     #$010e + 8
        bcs     :+
        dey3
:       shorta0
        rts

Bc20:   jsr     ThreadNo
        phx                             ; one note or two (as its start
        ldx     $84                     ; function gives them)
        lda     f:@notes,x
        plx
        sta     $d7de,x
        stz     $7c
        lda     $84
        cmp     #$02
        bcc     @first
        c1call  _c1fc96
        sta     $7c
@first: c1call  _c1fc96
@mod:   cmp     #$03
        bcc     @rest
        sbc     #$03
        bra     @mod
@rest:  adc     #$08                    ; + 3 x thread + 8
        adc     $84
        adc     $84
        adc     $84
        sta     $7e
        c1call  _c1fc96
        and     #$07
        clc
        adc     #$04
        sta     $7f
        lda     $7c
        clc
        adc     #$40
        jsr     SetArc
        phx
        ldx     $84
        lda     $7c
        sta     $cebb,x
        plx
        jsr     SetOff
        stz     $d1e3,x
        c1call  _c1fc96
        and     #$07
        sta     $d1dc,x
        rts

@notes: .byte   12,12,13,13,13,12,12,12

Bc21:   jmp     Drift

; the shake (command $81) off and on, the wave (command $84)
Bc38:   lda     #$00
        bra     Shake
Bc39:   lda     #$06
Shake:  sta     $7e
        jsr     ThreadNo
        lda     $84
        and     #$07
        c1call  _c17b43
        rts

Bc3a:   iny
        lda     [$70],y
        sta     $7e
        jsr     ThreadNo
        lda     $84
        and     #$07
        c1call  _c17a93
        rts

Bc33:   longa
        lda     $d1df,x
        clc
        adc     #$0018
        sta     $d1df,x
        shorta0
        addy    $18
        rts

; x, y: a place on the screen (the converter made it the SNES's)
Bc35:   iny
        lda     [$70],y
        sta     $d1df,x
        stz     $d1e0,x
        iny
        lda     [$70],y
        sta     $d1e1,x
        stz     $d1e2,x
        rts

; the monsters in the shade palette ($EE), but still before the sprites of
; lower priority: the pool runs under them (not Advance's: the converter puts
; it in place of $EE there)
Bc3b:   iny
        phx
        ldx     #$0000
@loop:  stx     $80
        txa
        c1call  _c1df09
        bcc     @next
        phx
        lda     #$2c
        c1call  _c11aa6
        plx
@next:  inx
        cpx     #$0008
        bne     @loop
        lda     $d3e2
        ora     #$80
        sta     $d3e2
        lda     [$70],y
        lsr3
        and     #$0f
        ldx     #$0000
        c1call  _c1ded1
        inc     $db56
        plx
        rts

; a sound
Bc36:   iny
        lda     [$70],y
        c1call  _c1fbd9
        rts

; ---------------------------------------------------------------------------

; [ load attack palette a (8 colours) at $7e09,y and $7e19,y ] (_c1aa1d)
; $80-$88 are Advance's, for its new weapons
.a8
.i16
AttackPal_ext:
        phx
        longa
        and     #$00ff
        asl4
        tax
        shorta0
        lda     #$10
        sta     $70
        cpx     #$0800
        bcs     @new
:       lda     f:AttackPal,x
        sta     $7e09,y
        sta     $7e19,y
        inx
        iny
        dec     $70
        bne     :-
        plx
        rtl
@new:   lda     f:AttackPalU - $0800,x
        sta     $7e09,y
        sta     $7e19,y
        inx
        iny
        dec     $70
        bne     @new
        plx
        rtl

AttackPalU:
        .include "weapon_pal_u.inc"

; ---------------------------------------------------------------------------

.include "eff_data.inc"
