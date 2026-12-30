; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: btlgfx/vwf_battle.asm                                             |
; |                                                                         |
; | description: battle menus in the GBA menu font, drawn proportionally    |
; +-------------------------------------------------------------------------+

; The battle windows are tilemap buffers in bank $7e, one 8x8 letter a cell,
; sent to the bg3 tilemap ($4800, 64 x 64) by transfer requests (_c14622,
; and the list's scroll line). Here every request goes through a shadow of
; the whole bg3 tilemap:
; - BV_SRC: the cells as the game sent them (8x8 codes, short names);
; - BV_CNV: the same rows with every run of letters drawn in the GBA menu
;   font (the field menus' font and full-name table) into tiles of a pool,
;   the letter codes $60-$ca of the 8x8 font (no battle window shows an 8x8
;   letter once all of them go through here). A run takes as many cells as
;   its characters, or the blanks after them for a full name.
; The battle nmi sends the new pool tiles first, then the converted rows.
; Runs are cached by text: the same name anywhere uses the same tiles.
; When the pool is short, the runs no converted row shows give their tiles
; back; if still short, rows not on screen (bg3 scroll hdma) are dropped and
; drawn again from BV_SRC when they show again (BvIdle_ext, every frame).
; Ram: bank $7f $0000-$54ff (unused by the battle, test/probe.lua RAMUSE).

.a8
.i16

BV_SRC          = $0000                 ; 128 rows x 64 bytes
BV_CNV          = $2000                 ; 128 rows x 64 bytes
BV_TILES        = $4000                 ; 104 tiles x 16 bytes
BV_RUN          = $4800                 ; 64 runs x 24 bytes
BV_TOWN         = $4e00                 ; 104: tile taken
BV_MARK         = $4e80                 ; 104: tile shown (sweep)
BV_BODY         = $5000                 ; 8 rows x BV_ROWB: letter pixels
BV_SHAD         = $5100                 ; 8 rows x BV_ROWB: shadow pixels
BV_STR          = $5200                 ; run codes (short)
BV_LONG         = $5240                 ; full name codes
BV_ROWST        = $5300                 ; 128: row state
BV_VIS          = $5380                 ; 128: row on screen
BV_VAR          = $5400
BV_ENDLINE      = 254                   ; sends end by this line: the battle nmi
                                        ; still needs ~3 lines before it turns
                                        ; the screen on (at 261 it ran to 265:
                                        ; the top black band grew 7 -> 9 lines)

BV_ROWB         = 18                    ; pixel bytes a row (144 px)
BV_POOL         = 104
BV_RUNS         = 64
BV_RUNSZ        = 24
BV_MAXT         = 16                    ; tiles (and characters) a run
BV_LONGN        = 18                    ; a full name's letters: below this
                                        ; ("Lilliputian Lyric", 60 px, has 17)
BV_JOIN         = 9                     ; a run joins words over a blank up to this
BV_MAP          = $4800                 ; bg3 tilemap (vram words)
BV_CHR          = $4000                 ; bg3 tiles (vram words)

ROW_DIRTY       = $01                   ; convert again from BV_SRC
ROW_PEND        = $02                   ; send to vram
ROW_TILES       = $04                   ; may show pool tiles

RUN_USED        = 0
RUN_NT          = 1
RUN_HASH        = 2
RUN_LEN         = 4
RUN_C0          = 5
RUN_TILE        = 6                     ; BV_MAXT pool indices

; variables (words)
V_HASH          = BV_VAR + 0
V_PEN           = BV_VAR + 2
V_LEN           = BV_VAR + 4
V_STRP          = BV_VAR + 6
V_NT            = BV_VAR + 8
V_RUN           = BV_VAR + 10
V_ROW           = BV_VAR + 12
V_ROWO          = BV_VAR + 14
V_I             = BV_VAR + 16
V_J             = BV_VAR + 18
V_N             = BV_VAR + 20
V_ALLOW         = BV_VAR + 22
V_ATTR          = BV_VAR + 24
V_TMP           = BV_VAR + 26
V_TMP2          = BV_VAR + 28
V_A             = BV_VAR + 30
V_NDIRTY        = BV_VAR + 32           ; tiles V_TLO-V_THI to send
V_TLO           = BV_VAR + 82
V_GAP           = BV_VAR + 86           ; pixels kept free before more text
V_BUSY          = BV_VAR + 88           ; main thread converting
V_QH            = BV_VAR + 90
V_QT            = BV_VAR + 92
BV_Q            = BV_VAR + $80          ; 4 requests x 8: vram, size, source
BV_QLINE        = $fa00                 ; bank $7e: their scroll lines (4 x 128,
                                        ; unused by the battle)
V_THI           = BV_VAR + 84
V_ANYPEND       = BV_VAR + 34
V_RAW           = BV_VAR + 36
V_RAWSIZE       = BV_VAR + 38
V_RAWVRAM       = BV_VAR + 40
V_RAWSRC        = BV_VAR + 42
V_HELD          = BV_VAR + 44
V_FREE          = BV_VAR + 46
V_LT            = BV_VAR + 48
V_SRCA          = BV_VAR + 50
V_VRAM          = BV_VAR + 52
V_SIZE          = BV_VAR + 54
V_R0            = BV_VAR + 56
V_NR            = BV_VAR + 58
V_ROWOFS        = BV_VAR + 60
V_BUDGET        = BV_VAR + 62
V_K             = BV_VAR + 64
V_Y             = BV_VAR + 66
V_HAS           = BV_VAR + 68
V_PTR           = BV_VAR + 70
V_CNT           = BV_VAR + 72
V_LIVE          = BV_VAR + 74           ; BV_MAGIC once a battle has reset
V_C0            = BV_VAR + 76
V_RI            = BV_VAR + 78
V_IDLEN         = BV_VAR + 80
V_MAYD          = BV_VAR + 94           ; a row may be ROW_DIRTY (BvIdle_ext scans)
V_PFIRST        = BV_VAR + 96           ; no ROW_PEND row below it (SendRows starts there)
V_CUTS          = BV_VAR + 98           ; CutName: monster slot * 2
V_PLAST         = BV_VAR + 100          ; no ROW_PEND row above it (SendRows stops there)

V_ICON          = BV_VAR + 102          ; the run's first pixels left free: its text
                                        ; follows an icon
BV_ICON_GAP     = 2
V_COL3          = BV_VAR + 104          ; the spell list's third column: V_ALLOW
V_COL3G         = BV_VAR + 106          ; and V_GAP as they were
BV_COL3         = 17                    ; its names' first cell (the icon at 16)
BV_COL3_CELLS   = 5                     ; before the MP box (cells 22-30, on bg2)

BV_MAGIC        = $5642

; ---------------------------------------------------------------------------

; [ battle start (before any window is drawn): reset ]

BvReset_ext:
        php
        phb
        longai
        pha
        phx
        phy
        pea     $7f7f
        plb
        plb
        jsr     Reset
        ply
        plx
        pla
        plb
        plp
        rtl

.a16
Reset:
        ldx     #$4000 - 2              ; both tilemaps
:       stz     a:BV_SRC,x
        dex2
        bpl     :-
        ldx     #BV_RUNS * BV_RUNSZ - 2
:       stz     BV_RUN,x
        dex2
        bpl     :-
        ldx     #$80 - 2
:       stz     BV_TOWN,x
        stz     BV_ROWST,x
        dex2
        bpl     :-
        stz     V_NDIRTY
        stz     V_MAYD
        lda     #128
        sta     V_PFIRST
        stz     V_PLAST
        stz     V_THI
        lda     #$ffff
        sta     V_TLO
        stz     V_ANYPEND
        stz     V_RAW
        stz     V_HELD
        stz     V_BUSY
        stz     V_QH
        stz     V_QT
        lda     #BV_POOL
        sta     V_FREE
        lda     #BV_MAGIC
        sta     V_LIVE
        rts

; [ first draw of the main window: draw and send it at once ]

; replaces _c13cff's send of $bcb1 to $4a80 (screen off)

BvInit_ext:
        php
        phb
        longai
        pha
        phx
        phy
        pea     $7f7f
        plb
        plb
        jsr     CheckLive
        lda     $7edbd3
        and     #$00ff
        bne     :+
        lda     #$bcb1
        sta     V_SRCA
        lda     #$4a80
        sta     V_VRAM
        lda     #$0280
        sta     V_SIZE
        jsr     ConvertRegion
        lda     #$7fff                  ; screen off: all of it
        sta     V_BUDGET
        jsr     SendTiles
        jsr     SendRows
:       ply
        plx
        pla
        plb
        plp
        rtl

; ---------------------------------------------------------------------------

; [ transfer request (_c14622): descriptor in $bc66 (size, vram, source) ]

BvRequest_ext:
        php
        phb
        longai
        pha
        phx
        phy
        pea     $7f7f
        plb
        plb
        jsr     CheckLive
        lda     $7ebc68
        sta     V_VRAM
        lda     $7ebc66
        sta     V_SIZE
        lda     $7ebc6a
        sta     V_SRCA
        jsr     Submit
        shorta
        lda     $7ebc65
        inc
        sta     $7ebc65
        longa
        ply
        plx
        pla
        plb
        plp
        rtl

; ---------------------------------------------------------------------------

; [ list scroll line ($cd77, 2 rows, to vram $cd75; replaces inc $cd74) ]

BvLine_ext:
        php
        phb
        longai
        pha
        phx
        phy
        pea     $7f7f
        plb
        plb
        jsr     CheckLive
        lda     $7ecd75
        sta     V_VRAM
        lda     #$cd77
        sta     V_SRCA
        lda     #$0080
        sta     V_SIZE
        jsr     Submit
        shorta
        lda     #1
        sta     $7ebc65
        longa
        ply
        plx
        pla
        plb
        plp
        rtl

; ---------------------------------------------------------------------------

; [ every frame (_c137ef): rows dropped while hidden, back on screen ]

BvIdle_ext:
        php
        phb
        longai
        pha
        phx
        phy
        pea     $7f7f
        plb
        plb
        lda     V_LIVE
        cmp     #BV_MAGIC
        bne     @done
        lda     V_QH                    ; requests the nmi queued
        cmp     V_QT
        beq     :+
        lda     #1
        sta     V_BUSY
        jsr     Drain
        shorta
        lda     #1
        sta     $7ebc65
        longa
:       lda     V_MAYD                  ; (128 rows scanned every frame cost
        and     #$00ff                  ; the battle a frame in five)
        beq     @done
        ldx     #0
@find:  lda     BV_ROWST,x
        and     #ROW_DIRTY
        bne     @some
        inx
        cpx     #128
        bne     @find
        stz     V_MAYD
        bra     @done
@some:  lda     #1
        sta     V_BUSY
        jsr     Visible
        stz     V_IDLEN
        ldx     #0
@row:   lda     BV_ROWST,x
        and     #ROW_DIRTY
        beq     @next
        lda     BV_VIS,x
        and     #$00ff
        beq     @next
        phx
        stx     V_ROW
        jsr     ConvertRow
        plx
        inc     V_IDLEN
@next:  inx
        cpx     #128
        bne     @row
        lda     V_IDLEN
        beq     :+
        shorta
        lda     #1
        sta     $7ebc65
        longa
:       jsr     Drain
@done:  ply
        plx
        pla
        plb
        plp
        rtl

; ---------------------------------------------------------------------------

; [ nmi: send pool tiles, then rows (replaces _c14a68) ]

BvNmiSend_ext:
        php
        phb
        longai
        pha
        phx
        phy
        pea     $7f7f
        plb
        plb
        lda     V_BUSY                  ; main thread converting: next frame
        jne     @done
        lda     $7edbd3
        and     #$00ff
        jne     @done
        jsr     Budget
        lda     V_RAW
        beq     @tiles
        lda     V_RAWSIZE
        cmp     V_BUDGET
        jcs     @done
        lda     V_BUDGET
        sec
        sbc     V_RAWSIZE
        sta     V_BUDGET
        lda     V_RAWVRAM
        sta     f:$002116
        lda     V_RAWSIZE
        tay
        ldx     V_RAWSRC
        shorta
        lda     #$7e
        jsr     Dma
        longa
        stz     V_RAW
@tiles: jsr     SendTiles
        lda     V_NDIRTY
        bne     @check                  ; rows wait for their tiles
        lda     V_ANYPEND
        beq     @check
        jsr     SendRows
@check: lda     V_RAW
        ora     V_NDIRTY
        ora     V_ANYPEND
        bne     @done
        shorta
        lda     #0
        sta     $7ebc65
        longa
@done:  ply
        plx
        pla
        plb
        plp
        rtl

; ---------------------------------------------------------------------------

; [ convert a request (V_VRAM, V_SIZE, V_SRCA), or queue it ]

; the main thread (updater, $a4 clear) converts with V_BUSY set, while the
; nmi sends nothing. The nmi's own requests (menus) are queued and converted
; by the main thread (BvIdle_ext every frame, or before it clears V_BUSY),
; so the battle nmi never runs late.

.a16
Submit:
        lda     $7e00a4
        and     #$00ff
        beq     @main
        bra     @queue                  ; nmi: the main thread converts it
@main:  lda     #1
        sta     V_BUSY
        jsr     Process
        jmp     Drain
@queue: lda     V_QT
        clc
        adc     #8
        and     #$001f
        cmp     V_QH
        bne     :+
        jmp     Process                 ; queue full: now (never seen)
:
        ldx     V_QT
        lda     V_VRAM
        sta     BV_Q,x
        lda     V_SIZE
        sta     BV_Q+2,x
        lda     V_SRCA
        sta     BV_Q+4,x
        cmp     #$cd77
        bne     @next
        txa                             ; scroll line: keep a copy
        asl4
        clc
        adc     #BV_QLINE
        sta     BV_Q+4,x
        tay
        phx
        phb
        pea     $7e7e
        plb
        plb
        ldx     #0
:       lda     $cd77,x
        sta     a:$0000,y
        iny2
        inx2
        cpx     #$0080
        bne     :-
        plb
        plx
@next:  txa
        clc
        adc     #8
        and     #$001f
        sta     V_QT
        rts

; [ convert the requests queued meanwhile, then clear V_BUSY ]

Drain:
@loop:  ldx     V_QH
        cpx     V_QT
        beq     @empty
        lda     BV_Q,x
        sta     V_VRAM
        lda     BV_Q+2,x
        sta     V_SIZE
        lda     BV_Q+4,x
        sta     V_SRCA
        jsr     Process
        lda     V_QH
        clc
        adc     #8
        and     #$001f
        sta     V_QH
        bra     @loop
@empty: stz     V_BUSY
        ldx     V_QH                    ; one queued just now
        cpx     V_QT
        beq     :+
        lda     #1
        sta     V_BUSY
        bra     @loop
:       rts

; [ convert into the shadow, or keep a request for other vram as it is ]

Process:
        lda     V_VRAM
        cmp     #BV_MAP
        bcc     @raw
        cmp     #BV_MAP + $1000
        bcs     @raw
        jmp     ConvertRegion
@raw:   sta     V_RAWVRAM               ; not bg3 text: sent as it is
        lda     V_SIZE
        sta     V_RAWSIZE
        lda     V_SRCA
        sta     V_RAWSRC
        lda     #1
        sta     V_RAW
        rts

; [ hold the battle nmi off while the main thread converts ]

; the nmi skips its work while $a4 is set (its own guard)

.a16
Hold:
        lda     $7e00a4
        and     #$00ff
        bne     :+
        shorta
        lda     #1
        sta     $7e00a4
        longa
        lda     #1
        sta     V_HELD
:       rts

CheckLive:
        lda     V_LIVE
        cmp     #BV_MAGIC
        beq     :+
        jsr     Reset
:       rts

Release:
        lda     V_HELD
        beq     :+
        stz     V_HELD
        shorta
        lda     #0
        sta     $7e00a4
        longa
:       rts

; ---------------------------------------------------------------------------

; [ dma to vram ]

; a8: source bank, x: source, y: size; vram address already set; out a16

.a8
Dma:
        sta     f:$004344                 ; hDMA4::ADDR_B
        lda     #$80
        sta     f:$002115                 ; hVMAINC
        longa
        txa
        sta     f:$004342                 ; hDMA4::ADDR
        tya
        sta     f:$004345                 ; hDMA4::SIZE
        lda     #$1801                  ; 2 registers, to $2118
        sta     f:$004340                 ; hDMA4::CTRL
        shorta
        lda     #$10
        sta     f:$00420b                 ; hMDMAEN
        longa
        rts

; ---------------------------------------------------------------------------

; [ send the dirty pool tiles (V_TLO-V_THI) that fit V_BUDGET bytes ]

; pool tiles 0-100 are codes $60-$c4 (one dma), 101-103 $c6 $c8 $ca

.a16
SendTiles:
@loop:  lda     V_NDIRTY
        jeq     @done
        lda     V_TLO
        cmp     V_THI
        beq     :+
        jcs     @none
:       cmp     #101
        bcc     @run
        lda     V_BUDGET                ; one of the last three
        cmp     #16 + 32
        jcc     @done
        sbc     #16 + 32
        sta     V_BUDGET
        lda     #1
        bra     @send
@run:   lda     V_THI                   ; tiles lo .. min(hi, 100)
        cmp     #101
        bcc     :+
        lda     #100
:       sec
        sbc     V_TLO
        inc
        sta     V_CNT
        lda     V_BUDGET                ; minus a dma's time
        sec
        sbc     #32
        bcc     @done
        lsr4
        beq     @done
        cmp     V_CNT
        bcs     :+
        sta     V_CNT
:       lda     V_CNT
        asl4
        clc
        adc     #32
        sta     V_TMP
        lda     V_BUDGET
        sec
        sbc     V_TMP
        sta     V_BUDGET
        lda     V_CNT
@send:  sta     V_CNT
        ldx     V_TLO
        lda     f:BvPoolCode,x
        and     #$00ff
        asl3
        clc
        adc     #BV_CHR
        sta     f:$002116
        lda     V_CNT
        asl4
        tay
        lda     V_TLO
        asl4
        clc
        adc     #BV_TILES
        tax
        shorta
        lda     #$7f
        jsr     Dma
        longa
        lda     V_TLO
        clc
        adc     V_CNT
        sta     V_TLO
        brl     @loop
@none:  stz     V_NDIRTY
        stz     V_THI
        lda     #$ffff
        sta     V_TLO
@done:  rts

; ---------------------------------------------------------------------------

; [ V_BUDGET: bytes that still fit in this vblank ]

; (the battle nmi gets here late)

.a16
Budget:
        shorta
        lda     f:$002137               ; latch the counters
        lda     f:$00213d
        xba
        lda     f:$00213d
        and     #$01
        xba
        longa
        cmp     #225
        bcc     :+
        cmp     #BV_ENDLINE
        bcc     :++
:       lda     #BV_ENDLINE             ; not in vblank: nothing
:       eor     #$ffff
        sec
        adc     #BV_ENDLINE             ; lines left
        asl7                            ; 128 bytes a line (dma 170 less the
        sta     V_BUDGET                ; setup of each transfer)
        rts

; ---------------------------------------------------------------------------

; [ send the pending rows that fit V_BUDGET bytes ]

.a16
SendRows:
        ldx     V_PFIRST                ; (a scan from row 0 cost up to 19
        cpx     #128                    ; lines of the nmi: the screen came
        jcs     @all                    ; on late, a top band of 9 lines)
@loop:  lda     BV_ROWST,x
        and     #ROW_PEND
        jeq     @next
        stx     V_K                     ; first row
        stz     V_CNT
; the scan up to here took its time (40 rows: 4 lines), which the budget
; of the nmi's start did not count: with the nmi in late (line 245) the
; rows were sent past the end, a top band of 10 lines. measured again
        jsr     Budget
@take:  lda     BV_ROWST,x
        and     #ROW_PEND
        beq     @send
        lda     V_BUDGET
        cmp     #64 + 32
        bcc     @send
        sbc     #64
        sta     V_BUDGET
        shorta
        lda     BV_ROWST,x
        and     #<~ROW_PEND
        sta     BV_ROWST,x
        longa
        inc     V_CNT
        inx
        cpx     #128
        bne     @take
@send:  lda     V_CNT
        beq     @left                   ; out of time
        lda     V_BUDGET
        sec
        sbc     #32
        sta     V_BUDGET
        phx
        lda     V_K
        asl5
        clc
        adc     #BV_MAP
        sta     f:$002116
        lda     V_CNT
        asl6
        tay
        lda     V_K
        asl6
        clc
        adc     #BV_CNV
        tax
        shorta
        lda     #$7f
        jsr     Dma
        longa
        plx
        cpx     V_PLAST
        beq     :+
        bcs     @all
:       brl     @loop
@next:  inx
        cpx     V_PLAST                 ; nothing pending past V_PLAST: a scan
        beq     :+                      ; on to row 127 cost up to 12 lines
        bcs     @all                    ; after the last row was sent
:       jmp     @loop
@all:   stz     V_ANYPEND
        stz     V_PLAST
        lda     #128
        sta     V_PFIRST
        rts
@left:  stx     V_PFIRST                ; out of time at this pending row
        rts

; ---------------------------------------------------------------------------

; [ convert a region: V_SRCA (bank $7e), V_VRAM, V_SIZE (whole rows) ]

.a16
ConvertRegion:
        lda     V_VRAM
        sec
        sbc     #BV_MAP
        lsr5
        sta     V_R0
        lda     V_SIZE
        lsr6
        jeq     @done
        sta     V_NR
; copy the rows; a row that changed (or was dropped) is to be converted
        lda     V_R0
        sta     V_ROW
        lda     V_SRCA
        sta     V_PTR
@copy:  lda     V_ROW
        cmp     #128
        jcs     @conv
        asl6
        tay                             ; row offset
        stz     V_HAS
        ldx     V_PTR
        lda     #32
        sta     V_CNT
@cell:  lda     $7e0000,x
        cmp     a:BV_SRC,y
        beq     @same
        sta     V_TMP                   ; changed: a letter or blank before
        jsr     IsTextW                 ; or after means the row is drawn
        bcs     @text                   ; again; else (digits, gauges) the
        lda     a:BV_SRC,y              ; cell goes into BV_CNV as it is
        jsr     IsTextW
        bcs     @text
        lda     V_TMP
        sta     a:BV_SRC,y
        sta     BV_CNV,y
        bra     @same
@text:  lda     V_TMP
        sta     a:BV_SRC,y
        inc     V_HAS
@same:  inx2
        iny2
        dec     V_CNT
        bne     @cell
        stx     V_PTR
        ldx     V_ROW
        shorta
        lda     V_HAS
        beq     :+
        lda     BV_ROWST,x
        ora     #ROW_DIRTY
        sta     BV_ROWST,x
        lda     #1
        sta     V_MAYD
:       lda     BV_ROWST,x
        ora     #ROW_PEND
        sta     BV_ROWST,x
        longa
        lda     #1
        sta     V_ANYPEND
        cpx     V_PFIRST
        bcs     @pf1
        stx     V_PFIRST
@pf1:   cpx     V_PLAST
        bcc     @pl1
        stx     V_PLAST
@pl1:   inc     V_ROW
        lda     V_ROW
        sec
        sbc     V_R0
        cmp     V_NR
        jne     @copy
; convert them
@conv:  lda     V_R0
        sta     V_RI
:       ldx     V_RI
        cpx     #128
        bcs     @done
        lda     BV_ROWST,x
        and     #ROW_DIRTY
        beq     :+
        stx     V_ROW
        jsr     ConvertRow
:       inc     V_RI
        lda     V_RI
        sec
        sbc     V_R0
        cmp     V_NR
        bne     :--
@done:  rts

; ---------------------------------------------------------------------------

; [ convert row V_ROW from BV_SRC into BV_CNV ]

.a16
ConvertRow:
        ldx     V_ROW
        shorta
        lda     BV_ROWST,x
        and     #<~ROW_DIRTY
        ora     #ROW_PEND | ROW_TILES
        sta     BV_ROWST,x
        longa
        lda     #1
        sta     V_ANYPEND
        cpx     V_PFIRST
        bcs     @pf2
        stx     V_PFIRST
@pf2:   cpx     V_PLAST
        bcc     @pl2
        stx     V_PLAST
@pl2:
        lda     V_ROW
        asl6
        sta     V_ROWO
; the row, pool letters blank (the runs draw them)
        tax
        lda     #32
        sta     V_CNT
@copy:  lda     a:BV_SRC,x
        bit     #$0300
        bne     @keep
        jsr     IsPool
        bcc     @keep
        lda     a:BV_SRC,x
        ora     #$00ff
        bra     @st
@keep:  lda     a:BV_SRC,x
@st:    sta     BV_CNV,x
        inx2
        dec     V_CNT
        bne     @copy
; runs
        stz     V_I
@scan:  lda     V_I
        cmp     #32
        bcc     :+
        rts
:       asl
        clc
        adc     V_ROWO
        tax
        lda     a:BV_SRC,x
        jsr     IsLetterW
        bcs     @run
        inc     V_I
        bra     @scan
@run:   lda     a:BV_SRC,x
        and     #$ff00
        sta     V_ATTR
        stz     V_N
        stz     V_HAS
        lda     V_I
        sta     V_J
@collect:
        lda     V_J
        cmp     #32
        jcs     @end
        lda     V_N
        cmp     #BV_MAXT
        jcs     @end
        lda     V_J
        asl
        clc
        adc     V_ROWO
        tax
        lda     a:BV_SRC,x
        and     #$ff00
        cmp     V_ATTR
        jne     @end
        lda     a:BV_SRC,x
        jsr     IsLetterW
        bcc     @digit
        lda     a:BV_SRC,x
        jsr     IsPool
        bcc     :+
        inc     V_HAS
:       lda     a:BV_SRC,x
        ldy     V_N
        shorta
        sta     BV_STR,y
        longa
        inc     V_N
        inc     V_J
        bra     @collect
; a digit between two letters is part of a short name ("Levl5Deth", whose
; full name then fits); digits after a blank (counts, hp) stay 8x8 cells
@digit: lda     a:BV_SRC,x
        and     #$00ff
        cmp     #$0053
        bcc     @space
        cmp     #$005d
        bcs     @space
        lda     V_N
        beq     @space
        lda     V_J
        inc
        cmp     #32
        bcs     @space
        lda     a:BV_SRC+2,x
        and     #$ff00
        cmp     V_ATTR
        bne     @space
        lda     a:BV_SRC+2,x
        jsr     IsLetterW
        bcc     @space
        lda     a:BV_SRC,x
        ldy     V_N
        shorta
        sta     BV_STR,y
        longa
        inc     V_N
        inc     V_J
        brl     @collect
@space: lda     a:BV_SRC,x                ; one blank between letters
        and     #$00ff
        cmp     #$00ff
        jne     @end
        lda     V_J
        inc
        cmp     #32
        jcs     @end
        lda     V_N
        inc
        cmp     #BV_MAXT
        jcs     @end
        lda     a:BV_SRC+2,x
        and     #$ff00
        cmp     V_ATTR
        jne     @end
        lda     a:BV_SRC+2,x
        jsr     IsLetterW
        jcc     @end
; join across the blank only within one name: the next word must fit with
; this one in BV_JOIN cells (list columns are a name and one blank, so two
; names side by side were one run, and past BV_MAXT the rest stayed apart)
        phx
        lda     V_N
        inc
        pha                             ; cells with the blank (1,s)
:       inx2
        lda     V_J
        clc
        adc     1,s
        sec
        sbc     V_N
        cmp     #32
        bcs     :+                      ; end of the row
        lda     a:BV_SRC,x
        and     #$ff00
        cmp     V_ATTR
        bne     :+
        lda     a:BV_SRC,x
        jsr     IsLetterW
        bcc     :+
        lda     1,s
        inc
        sta     1,s
        bra     :-
:       pla
        plx
        cmp     #BV_JOIN + 1
        jcs     @end
        ldy     V_N
        shorta
        lda     #$ff
        sta     BV_STR,y
        longa
        inc     V_N
        inc     V_J
        brl     @collect
@end:   lda     V_HAS
        bne     :+
        lda     V_J                     ; no pool letter: stays 8x8
        sta     V_I
        jmp     @scan
; blanks after the run (one kept before the next text)
:       lda     V_J
        sta     V_K
@blank: lda     V_K
        cmp     #32
        bcs     @blanks
        asl
        clc
        adc     V_ROWO
        tax
        lda     a:BV_SRC,x
        and     #$00ff
        cmp     #$00ff
        bne     @blanks
        inc     V_K
        bra     @blank
@blanks:
        stz     V_GAP
        lda     V_K
        sec
        sbc     V_J
        beq     :+
        ldx     V_K
        cpx     #32
        bcs     :+
        ldx     #3                      ; text after the blanks (a count)
        stx     V_GAP
:       clc
        adc     V_N
        cmp     #BV_MAXT
        bcc     :+
        lda     #BV_MAXT
:       sta     V_ALLOW
        lda     #BV_STR
        sta     V_STRP
        stz     V_ICON                  ; a name after its icon ($e3-$f4)
        lda     V_J
        sec
        sbc     V_N
        beq     :+
        dec
        asl
        clc
        adc     V_ROWO
        tax
        lda     a:BV_SRC,x
        and     #$00ff
        cmp     #$00e3
        bcc     :+
        cmp     #$00f5
        bcs     :+
        lda     #BV_ICON_GAP
        sta     V_ICON
:
; the spell list's third column: the MP box covers the cells after the name's
; five, which are blank here (bg3). A full name that fits the five, with less
; of the icon's gap and its last spacing column under the box, is drawn so
; ("Thundara", "Thundaga" lost their last letter); a longer one as before
        stz     V_COL3
        lda     V_ICON
        beq     @nc3
        lda     V_J
        sec
        sbc     V_N
        cmp     #BV_COL3
        bne     @nc3
        lda     V_ALLOW
        cmp     #BV_COL3_CELLS + 1
        bcc     @nc3
        sta     V_COL3
        lda     V_GAP
        sta     V_COL3G
        lda     #BV_COL3_CELLS
        sta     V_ALLOW
        lda     #$ffff                  ; (- 1: a pixel more)
        sta     V_GAP
@nc3:   lda     V_N
        sta     V_LEN
        jsr     Measure
        jsr     LongName
        lda     V_COL3
        beq     @c3
        sta     V_ALLOW
        lda     V_COL3G
        sta     V_GAP
        lda     V_STRP
        cmp     #BV_LONG
        beq     @c3
        lda     #BV_ICON_GAP            ; not in five cells: as any other name
        sta     V_ICON
        lda     V_N
        sta     V_LEN
        jsr     Measure
        jsr     LongName
@c3:
        jsr     CutName
        lda     V_ICON                  ; the tiles are found again by the text:
        xba                             ; drawn at another distance from an icon
        eor     V_HASH                  ; it is another run
        sta     V_HASH
        lda     V_PEN
        clc
        adc     #7
        lsr3
        cmp     V_ALLOW
        bcc     :+
        lda     V_ALLOW
:       sta     V_NT
        jsr     PlaceRun
        lda     V_J
        sta     V_I
        jmp     @scan

; ---------------------------------------------------------------------------

; [ is cell a (a16) a letter of the proportional font? ]

.a16
IsLetterW:
        bit     #$0300
        bne     @no
        and     #$00ff
        cmp     #$005d                  ; m h p, then the letter codes
        bcc     @no
        cmp     #$00ff
        beq     @no
        cmp     #$00c9                  ; ! (a mark before names)
        beq     @no
        cmp     #$00cd                  ; % / :
        bcc     :+
        cmp     #$00d0
        bcc     @no
:       phx
        sta     V_LT
        asl4
        clc
        adc     V_LT
        tax
        lda     f:VwfFont,x
        plx
        and     #$00ff
        beq     @no
        sec
        rts
@no:    clc
        rts

; [ is cell a (a16) a letter or a blank? (carry) ]

IsTextW:
        pha
        and     #$03ff
        cmp     #$00ff
        beq     :+
        pla
        jmp     IsLetterW
:       pla
        sec
        rts

; [ is code a (a16, low byte) a pool tile? ]

IsPool:
        phx
        and     #$00ff
        tax
        lda     f:BvCodeIdx,x
        plx
        and     #$00ff
        beq     :+
        sec
        rts
:       clc
        rts

; ---------------------------------------------------------------------------

; [ hash and pixel width of V_LEN codes at V_STRP ]

.a16
Measure:
        lda     V_LEN
        sta     V_HASH
        lda     V_ICON
        sta     V_PEN
        ldy     #0
@loop:  cpy     V_LEN
        beq     @done
        lda     V_HASH                  ; hash = hash * 33 + code
        asl5
        clc
        adc     V_HASH
        sta     V_HASH
        tya
        clc
        adc     V_STRP
        tax
        lda     a:$0000,x
        and     #$00ff
        sta     V_TMP
        clc
        adc     V_HASH
        sta     V_HASH
        lda     V_TMP
        asl4
        clc
        adc     V_TMP
        tax
        lda     f:VwfFont,x
        and     #$00ff
        clc
        adc     V_PEN
        sta     V_PEN
        iny
        bra     @loop
@done:  rts

; ---------------------------------------------------------------------------

; [ full name for a shortened one (VwfLongTbl, as the field menus) ]

; keeps the full name (V_STRP = BV_LONG) if it fits V_ALLOW tiles

.a16
LongName:
        stz     V_TMP                   ; lo
        lda     f:VwfLongCount
        sta     V_TMP2                  ; hi
@bs:    lda     V_TMP
        cmp     V_TMP2
        bcs     @found
        clc
        adc     V_TMP2
        lsr
        sta     V_A                     ; mid
        jsr     EntryOfs
        lda     f:VwfLongTbl,x
        cmp     V_HASH
        bcs     :+
        lda     V_A
        inc
        sta     V_TMP
        bra     @bs
:       lda     V_A
        sta     V_TMP2
        bra     @bs
@found: lda     V_TMP
        sta     V_A
@cand:  lda     V_A
        cmp     f:VwfLongCount
        bcs     @none
        jsr     EntryOfs
        lda     f:VwfLongTbl,x
        cmp     V_HASH
        bne     @none
        lda     f:VwfLongTbl+2,x        ; short name: same as the run?
        tax
        ldy     #0
@cmp:   cpy     V_LEN
        beq     @end
        lda     f:VwfLongTbl & $ff0000,x
        and     #$00ff
        sta     V_LT
        lda     BV_STR,y
        and     #$00ff
        cmp     V_LT
        bne     @next
        inx
        iny
        bra     @cmp
@end:   lda     f:VwfLongTbl & $ff0000,x
        and     #$00ff
        beq     @match
@next:  inc     V_A
        bra     @cand
@none:  rts

@match: lda     V_A
        jsr     EntryOfs
        lda     f:VwfLongTbl+4,x
        tax
        ldy     #0
:       lda     f:VwfLongTbl & $ff0000,x
        and     #$00ff
        beq     :+
        shorta
        sta     BV_LONG,y
        longa
        inx
        iny
        cpy     #BV_LONGN
        bne     :-
        jmp     @next                   ; longer than a run: the next entry
:       lda     V_HASH
        pha
        lda     V_PEN
        pha
        lda     V_LEN
        pha
        sty     V_LEN
        lda     #BV_LONG
        sta     V_STRP
        jsr     Measure
        lda     V_ALLOW
        asl3
        sec
        sbc     V_GAP
        cmp     V_PEN
        bcs     @fits
        sta     V_TMP2                  ; not with the whole gap after the
        lda     V_PEN                   ; icon: with what is left of it?
        sec
        sbc     V_ICON
        cmp     V_TMP2
        beq     :+
        bcs     @wide
:       eor     #$ffff
        sec
        adc     V_TMP2
        sta     V_ICON
        lda     V_TMP2
        sta     V_PEN
@fits:  pla
        pla
        pla
        rts
@wide:  pla
        sta     V_LEN
        pla
        sta     V_PEN
        pla
        sta     V_HASH
        lda     #BV_STR
        sta     V_STRP
        jmp     @next                   ; the next entry of this short name
                                        ; (a middle form: "Sasuke Katana")

; [ a name cut by the window over it ]

; the command window covers the monster names after 5 cells, and the cells
; left were the start of the 8-letter short name ("OmegM" of "OmegMk.II",
; "GilTu" of "GilTurtl"). a run with no blank after it that starts a
; monster's short name and stops before its end shows the full name
; instead, as many letters as fit its cells ("Omega M", "Gil Tur")

.a16
CutName:
        lda     V_STRP
        cmp     #BV_STR
        bne     @no                     ; a full name was found
        lda     V_N
        cmp     V_ALLOW
        bne     @no                     ; blanks follow: not cut
        cmp     #3
        bcc     @no
        cmp     #8
        bcs     @no
        lda     V_J
        cmp     #32
        bcs     @no                     ; the row's end
        stz     V_CUTS
@slot:  ldx     V_CUTS
        lda     f:$7e4038,x             ; the slot's name id
        cmp     #$0200
        bcs     @next
        asl3
        tax
        ldy     #0
@cmp:   lda     f:MonsterName,x
        and     #$00ff
        sta     V_LT
        cpy     V_N
        beq     @more
        lda     BV_STR,y
        and     #$00ff
        cmp     V_LT
        bne     @next
        inx
        iny
        bra     @cmp
@more:  lda     V_LT                    ; the name goes on past the run?
        cmp     #$00ff
        bne     @take
@next:  lda     V_CUTS
        inc2
        sta     V_CUTS
        cmp     #16
        bcc     @slot
@no:    rts

@take:  ldx     V_CUTS                  ; the whole short name
        lda     f:$7e4038,x
        asl3
        tax
        ldy     #0
:       lda     f:MonsterName,x
        shorta
        sta     BV_STR,y
        longa
        inx
        iny
        cpy     #8
        bne     :-
:       dey                             ; without the blanks at its end
        lda     BV_STR,y
        and     #$00ff
        cmp     #$00ff
        beq     :-
        iny
        sty     V_LEN
        lda     V_ALLOW
        pha
        lda     #BV_MAXT
        sta     V_ALLOW
        stz     V_GAP
        jsr     Measure
        jsr     LongName                ; its full name (up to a run's size)
        pla
        sta     V_ALLOW
@trim:  lda     V_ALLOW                 ; the letters that fit the cells
        asl3
        cmp     V_PEN
        bcs     @no
        dec     V_LEN
        jsr     Measure
        bra     @trim

; x = entry a * 6
EntryOfs:
        asl
        sta     V_LT
        asl
        clc
        adc     V_LT
        tax
        rts

; ---------------------------------------------------------------------------

; [ place the run at cell V_I: its tiles (cached or new) into BV_CNV ]

.a16
PlaceRun:
; same text drawn before: its tiles
        lda     V_STRP
        tax
        lda     a:$0000,x
        and     #$00ff
        sta     V_C0                    ; first code
        ldx     #0
@find:  lda     BV_RUN + RUN_USED,x
        and     #$00ff
        beq     @nf
        lda     BV_RUN + RUN_HASH,x
        cmp     V_HASH
        bne     @nf
        lda     BV_RUN + RUN_NT,x
        and     #$00ff
        cmp     V_NT
        bne     @nf
        lda     BV_RUN + RUN_LEN,x
        and     #$00ff
        cmp     V_LEN
        bne     @nf
        lda     BV_RUN + RUN_C0,x
        and     #$00ff
        cmp     V_C0
        bne     @nf
        stx     V_RUN
        jmp     WriteCells
@nf:    txa
        clc
        adc     #BV_RUNSZ
        tax
        cpx     #BV_RUNS * BV_RUNSZ
        bne     @find
; new run
        jsr     AllocRun
        bcs     :+
        jsr     Sweep
        jsr     AllocRun
        bcs     :+
        jsr     Evict
        jsr     Sweep
        jsr     AllocRun
        bcs     :+
        lda     #$ffff                  ; no room: blank cells
        sta     V_RUN
        jmp     WriteCells
:       jsr     Render
        jmp     WriteCells

; ---------------------------------------------------------------------------

; [ write the run's cells (V_RUN = $ffff: blanks) ]

.a16
WriteCells:
        lda     V_I
        asl
        clc
        adc     V_ROWO
        tay                             ; cell offset
        stz     V_K
@loop:  lda     V_K
        cmp     V_NT
        bcs     @rest
        lda     V_RUN
        cmp     #$ffff
        beq     @rest
        clc
        adc     V_K
        tax
        lda     BV_RUN + RUN_TILE,x
        and     #$00ff
        tax
        lda     f:BvPoolCode,x
        and     #$00ff
        ora     V_ATTR
        sta     BV_CNV,y
        iny2
        inc     V_K
        bra     @loop
; the run's other cells blank
@rest:  lda     V_I
        clc
        adc     V_K
        cmp     V_J
        bcs     @done
        cmp     #32
        bcs     @done
        lda     V_ATTR
        ora     #$00ff
        sta     BV_CNV,y
        iny2
        inc     V_K
        bra     @rest
@done:  rts

; ---------------------------------------------------------------------------

; [ allocate a run of V_NT tiles; carry set: V_RUN ]

.a16
AllocRun:
        lda     V_FREE
        cmp     V_NT
        bcc     @fail
        ldx     #0
@rec:   lda     BV_RUN + RUN_USED,x
        and     #$00ff
        beq     @have
        txa
        clc
        adc     #BV_RUNSZ
        tax
        cpx     #BV_RUNS * BV_RUNSZ
        bne     @rec
@fail:  clc
        rts
@have:  stx     V_RUN
        lda     V_HASH
        sta     BV_RUN + RUN_HASH,x
        shorta
        lda     #1
        sta     BV_RUN + RUN_USED,x
        lda     V_NT
        sta     BV_RUN + RUN_NT,x
        lda     V_LEN
        sta     BV_RUN + RUN_LEN,x
        lda     V_C0
        sta     BV_RUN + RUN_C0,x
        longa
        lda     V_FREE
        sec
        sbc     V_NT
        sta     V_FREE
; free tiles, first ones first
        stz     V_K
        ldy     #0
@tile:  lda     V_K
        cmp     V_NT
        beq     @done
:       cpy     #BV_POOL
        bcs     @done                   ; (counts out of step: never)
        lda     BV_TOWN,y
        and     #$00ff
        beq     :+
        iny
        bra     :-
:       lda     V_RUN
        clc
        adc     V_K
        tax
        shorta
        lda     #1
        sta     BV_TOWN,y
        tya
        sta     BV_RUN + RUN_TILE,x
        longa
        iny
        inc     V_K
        bra     @tile
@done:  sec
        rts

; ---------------------------------------------------------------------------

; [ free run x ]

.a16
FreeRun:
        phx
        phy
        lda     BV_RUN + RUN_NT,x
        and     #$00ff
        sta     V_CNT
        clc
        adc     V_FREE
        sta     V_FREE
        shorta
        stz     BV_RUN + RUN_USED,x
        longa
        txy
@loop:  lda     V_CNT
        beq     @done
        lda     BV_RUN + RUN_TILE,y
        and     #$00ff
        tax
        shorta
        stz     BV_TOWN,x
        longa
        iny
        dec     V_CNT
        bra     @loop
@done:  ply
        plx
        rts

; ---------------------------------------------------------------------------

; [ free the runs no converted row shows ]

.a16
Sweep:
        ldx     #BV_POOL
:       stz     BV_MARK,x
        dex2
        bpl     :-
        ldx     #0
@row:   lda     BV_ROWST,x
        and     #ROW_DIRTY | ROW_TILES
        cmp     #ROW_TILES
        bne     @nextrow
        phx
        txa
        asl6
        tay
        lda     #32
        sta     V_CNT
@cell:  lda     BV_CNV,y
        bit     #$0300
        bne     :+
        and     #$00ff
        tax
        lda     f:BvCodeIdx,x
        and     #$00ff
        beq     :+
        tax
        shorta
        lda     #1
        sta     BV_MARK - 1,x
        longa
:       iny2
        dec     V_CNT
        bne     @cell
        plx
@nextrow:
        inx
        cpx     #128
        bne     @row
        ldx     #0
@run:   lda     BV_RUN + RUN_USED,x
        and     #$00ff
        beq     :+
        lda     BV_RUN + RUN_TILE,x
        and     #$00ff
        tay
        lda     BV_MARK,y
        and     #$00ff
        bne     :+
        jsr     FreeRun
:       txa
        clc
        adc     #BV_RUNSZ
        tax
        cpx     #BV_RUNS * BV_RUNSZ
        bne     @run
        rts

; ---------------------------------------------------------------------------

; [ drop the rows not on screen (drawn again when they show) ]

.a16
Evict:
        jsr     Visible
        ldx     #0
@loop:  cpx     V_ROW
        beq     @next
        lda     BV_ROWST,x
        and     #ROW_DIRTY | ROW_TILES
        cmp     #ROW_TILES
        bne     @next
        lda     BV_VIS,x
        and     #$00ff
        bne     @next
        shorta
        lda     BV_ROWST,x
        and     #<~ROW_TILES
        ora     #ROW_DIRTY | ROW_PEND   ; sent with its text blank, so it
        sta     BV_ROWST,x              ; never shows tiles drawn since
        lda     #1
        sta     V_MAYD
        longa
        lda     #1
        sta     V_ANYPEND
        cpx     V_PFIRST
        bcs     @pf3
        stx     V_PFIRST
@pf3:   cpx     V_PLAST
        bcc     @pl3
        stx     V_PLAST
@pl3:   phx
        txa
        asl6
        tax
        lda     #32
        sta     V_CNT
@cell:  lda     BV_CNV,x
        bit     #$0300
        bne     :+
        jsr     IsPool
        bcc     :+
        lda     BV_CNV,x
        ora     #$00ff
        sta     BV_CNV,x
:       inx2
        dec     V_CNT
        bne     @cell
        plx
@next:  inx
        cpx     #128
        bne     @loop
        rts

; ---------------------------------------------------------------------------

; [ which rows show: bg3 scroll hdma (table $7ea930, indirect, bank $7e) ]

.a16
Visible:
        ldx     #128 - 2
:       stz     BV_VIS,x
        dex2
        bpl     :-
        lda     $7edbd3                 ; no scroll hdma: all of them
        and     #$00ff
        beq     :+
        ldx     #128 - 2
        lda     #$0101
@all:   sta     BV_VIS,x
        dex2
        bpl     @all
        rts
:       stz     V_Y
        lda     #$a930
        sta     V_PTR
@entry: ldx     V_PTR
        lda     $7e0000,x
        and     #$00ff
        jeq     @done
        sta     V_TMP                   ; count (bit 7: one value a line)
        and     #$007f
        bne     :+
        lda     #$0080
:       sta     V_CNT
        lda     $7e0001,x
        sta     V_A                     ; values
        inx3
        stx     V_PTR
@line:  ldx     V_A
        lda     $7e0002,x               ; vofs
        clc
        adc     V_Y
        lsr3
        and     #$003f                  ; map row
        sta     V_TMP2
        and     #$0020
        asl
        sta     V_K
        lda     V_TMP2
        and     #$001f
        ora     V_K
        sta     V_K
        lda     $7e0000,x               ; hofs: left or right screen
        and     #$0100
        lsr3
        ora     V_K
        sta     V_K                     ; screen row
        tax
        shorta
        lda     #1
        sta     BV_VIS,x
        longa
        ldx     V_A
        lda     $7e0000,x
        and     #$00ff
        beq     :+
        lda     V_K                     ; not on a screen edge: both
        eor     #$0020
        tax
        shorta
        lda     #1
        sta     BV_VIS,x
        longa
:       lda     V_TMP
        and     #$0080
        beq     :+
        lda     V_A
        clc
        adc     #4
        sta     V_A
:       inc     V_Y
        lda     V_Y
        cmp     #224
        bcs     @done
        dec     V_CNT
        bne     @line
        brl     @entry
@done:  rts

; ---------------------------------------------------------------------------

; [ render the run into its tiles ]

.a16
Render:
        ldx     #BV_ROWB * 8 - 2
:       stz     BV_BODY,x
        stz     BV_SHAD,x
        dex2
        bpl     :-
        lda     V_ICON
        sta     V_PEN
        ldy     #0
@char:  cpy     V_LEN
        beq     @tiles
        phy
        tya
        clc
        adc     V_STRP
        tax
        lda     a:$0000,x
        and     #$00ff
        sta     V_TMP
        asl4
        clc
        adc     V_TMP
        tax                             ; font record
        stz     V_ROWOFS
@row:   lda     V_PEN
        lsr3
        clc
        adc     V_ROWOFS
        tay
        lda     f:VwfFont+1,x           ; letter row
        jsr     ShiftRow
        ora     BV_BODY,y
        sta     BV_BODY,y
        lda     f:VwfFont+9,x           ; shadow row
        jsr     ShiftRow
        ora     BV_SHAD,y
        sta     BV_SHAD,y
        inx
        lda     V_ROWOFS
        clc
        adc     #BV_ROWB
        sta     V_ROWOFS
        cmp     #BV_ROWB * 8
        bne     @row
        txa
        sec
        sbc     #8
        tax
        lda     f:VwfFont,x             ; advance
        and     #$00ff
        clc
        adc     V_PEN
        cmp     #BV_MAXT * 8
        bcc     :+
        lda     #BV_MAXT * 8
:       sta     V_PEN
        ply
        iny
        bra     @char

; tiles: letter = 3, shadow = 2, background = 1
@tiles: stz     V_K
@tile:  lda     V_K
        cmp     V_NT
        beq     @done
        lda     V_RUN
        clc
        adc     V_K
        tax
        lda     BV_RUN + RUN_TILE,x
        and     #$00ff
        pha
        cmp     V_TLO                   ; to send
        bcs     :+
        sta     V_TLO
:       cmp     V_THI
        bcc     :+
        sta     V_THI
:       lda     #1
        sta     V_NDIRTY
        pla
        asl4
        tax                             ; tile data
        stz     V_ROWOFS
@trow:  lda     V_K
        clc
        adc     V_ROWOFS
        tay
        lda     BV_BODY,y
        and     #$00ff
        sta     V_TMP
        lda     BV_SHAD,y
        and     #$00ff
        sta     V_TMP2
        ora     V_TMP
        xba                             ; plane 1: letter or shadow
        sta     V_A
        lda     V_TMP
        eor     #$00ff
        and     V_TMP2                  ; shadow without letter
        eor     #$00ff                  ; plane 0: not that
        and     #$00ff
        ora     V_A
        sta     BV_TILES,x
        inx2
        lda     V_ROWOFS
        clc
        adc     #BV_ROWB
        sta     V_ROWOFS
        cmp     #BV_ROWB * 8
        bne     @trow
        inc     V_K
        brl     @tile
@done:  rts

; [ shift a pixel row to the pen ]

; a: row byte, V_PEN & 7 = shift; out: word to or in at the pen's byte

ShiftRow:
        and     #$00ff
        xba
        phx
        pha
        lda     V_PEN
        and     #7
        tax
        pla
        cpx     #0
        beq     :+
@shift: lsr
        dex
        bne     @shift
:       plx
        xba
        rts

; ---------------------------------------------------------------------------

; pool index -> bg3 tile: the 8x8 font's letter codes
BvPoolCode:
        .repeat $65, i
        .byte   $60 + i
        .endrep
        .byte   $c6, $c8, $ca

; tile -> pool index + 1 (0: not a pool tile)
BvCodeIdx:
        .repeat $60
        .byte   0
        .endrep
        .repeat $65, i
        .byte   1 + i
        .endrep
        .byte   0, 102, 0, 103, 0, 104  ; $c5-$ca
        .repeat $35
        .byte   0
        .endrep
