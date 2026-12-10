; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/music.asm                                                      |
; |                                                                         |
; | description: the music player (Advance's Extra), P6                     |
; +-------------------------------------------------------------------------+

; Advance's Extra menu (title screen) has a music player; the SNES has no
; title menu, so here it is Config's last row, under Bestiary (cursor id 10,
; the second hidden controller row). It opens once a save file has cleared
; the game (any file's block, or the game being played); before that A buzzes.
; Advance's 68 titles in its order (tools/gba_music.py), nine a page in the
; Config window with the wider title window; up/down, left/right and L/R move,
; A plays the song, B goes back to Config and the song that was playing when
; the player opened starts again.

.import _c2e0c0, _c2a4f0, ExecSound_ext
.export Music_ext

MUS_VAR         = SAVE_EX_LIVE + $360   ; not saved data
MUS_PAGE        = MUS_VAR + 0
MUS_ROW         = MUS_VAR + 2
MUS_PLAY        = MUS_VAR + 4           ; entry playing ($ffff: none chosen)
MUS_PREV        = MUS_VAR + 6           ; the song playing at the start
MUS_KEY         = MUS_VAR + 8
MUS_I           = MUS_VAR + 10
MUS_CELL        = MUS_VAR + 12

MUS_ROWS        = 9

.a8
.i16

; [ Config's Music Player row: A (jml from the menu bank, a8 i16) ]

Music_ext:
        php
        longai
        jsr     MusUnlocked
        bcs     @open
        plp
        shorta
        c2call  _c2e0c0                 ; buzz: no cleared game yet
        jml     _c2a4f0
.a16
@open:  lda     #1                      ; Config's name/help: not now
        sta     f:CFG_EX
        lda     f:$7e1d05               ; the song playing
        and     #$00ff
        sta     f:MUS_PREV
        lda     #0
        sta     f:MUS_PAGE
        sta     f:MUS_ROW
        lda     #$ffff
        sta     f:MUS_PLAY
        lda     #.loword(LoadMenuTilemap)
        sta     $c7
        lda     #$5000                  ; the wider title window (bg3)
        sta     $e6
        lda     #.loword(AchTitleScriptU)
        jsl     CallC2
        jsr     MusDraw
@loop:  jsl     BestWaitC2
        longa
        lda     f:$00010a               ; buttons pressed (menu dp $0100)
        beq     @loop
        sta     f:MUS_KEY
        jsr     MusInput
        bcc     @loop
        shorta
        lda     #$f0                    ; hide the hand
        sta     f:$7e0201
        jsl     BestOamC2
        longa
        lda     f:MUS_PLAY              ; a song was chosen: the one before
        bmi     :+
        lda     f:MUS_PREV
        cmp     #$0080
        bcs     :+
        jsr     MusPlaySong
:       lda     #0
        sta     f:CFG_EX
        plp
        jml     BestReturnC2

; [ carry set: a save file (or the game played) cleared the game ]
.a16
MusUnlocked:
        lda     f:SAVE_EX_FLAGS
        and     #SAVE_EX_FLAG_CLEARED
        bne     @yes
        ldx     #0
@slot:  lda     f:SAVE_EX_COPY,x
        cmp     #SAVE_EX_MAGIC_VALUE
        bne     :+
        lda     f:SAVE_EX_COPY + 2,x
        and     #SAVE_EX_FLAG_CLEARED
        bne     @yes
:       txa
        clc
        adc     #SAVE_EX_SIZE
        tax
        cpx     #4 * SAVE_EX_SIZE
        bne     @slot
        clc
        rts
@yes:   sec
        rts

; [ play song a (a16) as the event command $b4 ]
MusPlaySong:
        shorta
        sta     f:$7e1d01
        lda     #$01                    ; play song
        sta     f:$7e1d00
        lda     #$08                    ; relative volume 100%
        sta     f:$7e1d02
        lda     #$0f                    ; full volume
        sta     f:$7e1d03
        jsl     ExecSound_ext
        longa
        rts

; [ input: carry set = leave ]
MusInput:
        lda     f:MUS_KEY
        bit     #BJOY_B
        beq     :+
        sec
        rts
:       bit     #BJOY_A
        beq     @up
        lda     f:MUS_PAGE
        clc
        adc     f:MUS_ROW
        sta     f:MUS_PLAY
        tax
        lda     f:MusicSongTbl,x
        and     #$00ff
        jsr     MusPlaySong
        jmp     @redraw
@up:    bit     #BJOY_UP
        beq     @down
        lda     f:MUS_ROW
        beq     :+
        dec
        sta     f:MUS_ROW
        jmp     @redraw
:       lda     f:MUS_PAGE
        sec
        sbc     #MUS_ROWS
        bcs     :+
        lda     #(MUSIC_COUNT - 1) / MUS_ROWS * MUS_ROWS
:       sta     f:MUS_PAGE
        lda     #MUS_ROWS - 1
        sta     f:MUS_ROW
        jmp     @clamp
@down:  bit     #BJOY_DN
        beq     @left
        lda     f:MUS_PAGE
        clc
        adc     f:MUS_ROW
        inc
        cmp     #MUSIC_COUNT
        bcc     :+
        lda     #0
        sta     f:MUS_PAGE
        sta     f:MUS_ROW
        jmp     @redraw
:       lda     f:MUS_ROW
        inc
        cmp     #MUS_ROWS
        bcc     :+
        lda     f:MUS_PAGE
        clc
        adc     #MUS_ROWS
        sta     f:MUS_PAGE
        lda     #0
:       sta     f:MUS_ROW
        jmp     @redraw
@left:  bit     #BJOY_LT | BJOY_L
        beq     @right
        lda     f:MUS_PAGE
        sec
        sbc     #MUS_ROWS
        bcs     :+
        lda     #(MUSIC_COUNT - 1) / MUS_ROWS * MUS_ROWS
:       sta     f:MUS_PAGE
        jmp     @clamp
@right: bit     #BJOY_RT | BJOY_R
        beq     @none
        lda     f:MUS_PAGE
        clc
        adc     #MUS_ROWS
        cmp     #MUSIC_COUNT
        bcc     :+
        lda     #0
:       sta     f:MUS_PAGE
@clamp: lda     f:MUS_PAGE
        clc
        adc     f:MUS_ROW
        cmp     #MUSIC_COUNT
        bcc     @redraw
        lda     #MUSIC_COUNT - 1
        sec
        sbc     f:MUS_PAGE
        sta     f:MUS_ROW
@redraw:
        jsr     MusDraw
@none:  clc
        rts

; [ draw the page ]
MusDraw:
        lda     #1                      ; digits and marks proportional
        sta     f:$7e0000 + V_PROSE
        jsr     BestClear
        ldx     #BEST_TXT + 3 * $40 + 16 * 2
        ldy     #.loword(MusicTxtTitle)
        jsr     BestLabel
        lda     #0
        sta     f:MUS_I
@row:   lda     f:MUS_PAGE
        clc
        adc     f:MUS_I
        cmp     #MUSIC_COUNT
        bcs     @now
        pha
        lda     f:MUS_I                 ; row base: $5000 + (6 + 2r) * $40
        asl
        clc
        adc     #6
        xba
        lsr2
        clc
        adc     #BEST_TXT
        sta     f:MUS_CELL
        clc
        adc     #6 * 2
        tax
        lda     1,s
        inc
        jsr     BestNum                 ; number: last cell at column 6
        pla
        asl
        tax
        lda     f:MusicTitlePtrs,x
        tay
        lda     f:MUS_CELL
        clc
        adc     #8 * 2
        tax
        jsr     BestLabel
        lda     f:MUS_I
        inc
        sta     f:MUS_I
        cmp     #MUS_ROWS
        bne     @row
@now:   lda     f:MUS_PLAY              ; rows 10-11: the song chosen
        bmi     @hand
        ldx     #BEST_TXT + (6 + 2 * 10) * $40 + 4 * 2
        ldy     #.loword(MusicTxtNow)
        jsr     BestLabel
        lda     f:MUS_PLAY
        asl
        tax
        lda     f:MusicTitlePtrs,x
        tay
        ldx     #BEST_TXT + (6 + 2 * 11) * $40 + 6 * 2
        jsr     BestLabel
@hand:  lda     f:MUS_ROW
        dec
        sta     f:B_ROW                 ; BestHand: row B_ROW + 1
        jsr     BestHand
        lda     #0
        sta     f:$7e0000 + V_PROSE
        jsl     BestTfrC2
        rts

.a8
