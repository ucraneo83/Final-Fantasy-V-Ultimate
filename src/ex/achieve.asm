; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/achieve.asm                                                    |
; |                                                                         |
; | description: achievements (the old Steam edition's list, P6)            |
; +-------------------------------------------------------------------------+

; As FF3 Ultimate: the main menu's Achievements row (between Config and
; Save, Advance's Quicksave place) opens a list of the old Steam FINAL
; FANTASY V's achievements (app 382890, 2015, not the Pixel Remaster; less
; its store achievement: 95, the master achievement first; their texts are
; untracked, tools/gen_achievements.py). Unlocked ones are kept per save
; file in the extended save block (ACH_GOT: bit n = achievement n); nothing
; is shown when one unlocks. The field checks one achievement a frame (all
; 95 in about a second and a half), the list checks them all when it opens.
; Most are read from the saved data (event flags, jobs, levels, gil, the
; bestiary's kills); the battle records what the saved data cannot tell
; (ACH_BOSS): Advance's three superbosses, Neo Exdeath with no one dead,
; an escape from the final battle. The tablets and the twelve legendary
; weapons are remembered once seen (ACH_TAB, ACH_WPN): the game takes the
; tablets back, and a weapon can be sold.

.import CallC2, _c2b2bd, _c2c16a, _c2a16e, _c2a0f6, _c2a106, _c0e60e
.import _c0f5b2, _c0f5b9, _c0f58b, LoadMenuTilemap, _c2a06b, AchTitleScriptU
.export AchFieldFrame_ext, AchEval_ext, Achieve_ext

; jsr menu-bank routine r (CallC2), keeping every register
.macro c2call r
        pha
        php
        rep     #$20
        .byte   $a9                     ; lda #r (16 bits, whatever the
        .word   .loword(r)              ; assembler thinks of a)
        sta     $c7                     ; dp $0100
        plp
        pla
        jsl     CallC2
.endmacro

.a8
.i16

ACH_GOT         = SAVE_EX_ACH           ; 12 bytes: bit n = achievement n
ACH_TAB         = SAVE_EX_LIVE + $1c    ; tablets seen: bits 0-3
ACH_BOSS        = SAVE_EX_LIVE + $1d    ; battle: see ACH_B_*
ACH_WPN         = SAVE_EX_LIVE + $1e    ; legendary weapons seen: bits 0-11
ACH_B_ENUO      = $01
ACH_B_OMEGA2    = $02
ACH_B_NEOSHIN   = $04
ACH_B_LETTER    = $08                   ; Neo Exdeath, no one dead
ACH_B_ESCAPE    = $10                   ; walked away from the final battle
ACH_B_PEND      = $20                   ; on the last floor after the scene
                                        ; (cleared when the battle begins)

; work variables: spare bytes of the live page (not part of the saved data)
ACH_VAR         = SAVE_EX_LIVE + $340
ACH_TICK        = ACH_VAR + 0           ; field: the next to check
ACH_I           = ACH_VAR + 2
ACH_ADDR        = ACH_VAR + 4           ; record: address (word, then bank)
ACH_BANK        = ACH_VAR + 6
ACH_PARAM       = ACH_VAR + 8
ACH_T           = ACH_VAR + 10
ACH_J           = ACH_VAR + 12
ACH_NEED        = ACH_VAR + 14
ACH_PAGE        = ACH_VAR + 16          ; screen: first achievement shown
ACH_ROW         = ACH_VAR + 18          ; 0-8
ACH_CELL        = ACH_VAR + 20
ACH_KEY         = ACH_VAR + 22
ACH_MASK        = ACH_VAR + 24
ACH_TMPX        = ACH_VAR + 26          ; battle: the dying monster's slot * 2
ACH_SRAM0       = (^SAVE_EX_LIVE) << 16    ; the save block bank, offset 0

ACH_ROWS        = 5                     ; a page

; the icons (tools/gen_achieve_icons.py): 24 x 24, four overlapping 16 x 16
; sprites each. A page's tiles go to one of two areas of the sprites' tiles,
; the one not shown; the party's sprites that were there are loaded again by
; the main menu. Sprites 1-20, sprite palettes 1-5 (a locked one's is grey).
ACH_LOAD        = $317be0               ; the nmi loads the tiles (not saved)
ACH_SRC         = $317be2               ; from the page's first icon
ACH_DST         = $317be4               ; vram address
ACH_LINE        = $317be6               ; tile rows left
ACH_AREA        = $317be8               ; first tile of the area shown
ACH_SHOWN       = $317bea               ; the page the tiles are of
ACH_ICON        = 9 * 32
ACH_ICON_X      = 38
ACH_ICON_Y      = 38
ACH_OAM         = $7e0204               ; sprite 1
ACH_CGRAM       = $7e7300 + 256 + 32    ; sprite palette 1 in the menu's buffer
ACH_CHESTS      = 270                   ; of the 336 chest flags (80%)

; monsters (FF5U ids) and bestiary entries
MON_NEO_EXDEATH = 334                   ; (escape: its battle's first slot)
MON_NEO_PART0   = $16b                  ; the four parts that die: the battle
MON_NEO_PART3   = $16e                  ; ends with the last of them
MON_EXDEATH     = 275                   ; the last battle's first form
MON_ENUO        = $18f                  ; monster ids (not name ids, 401, 397,
MON_OMEGA2      = $182                  ; 398, which these were: no kill ever
MON_NEO_SHINRYU = $185                  ; matched); the ones that die (traced)
BEST_NEO_EXDEATH = 313
BEST_SHINRYU    = 311
BEST_OMEGA      = 310

; kinds of test (AchTbl): carry set = unlocked
K_NONE          = 0                     ; the master: all the others
K_FLAG          = 1                     ; (word at addr) and param = param
K_LEVEL         = 2                     ; character addr (0-3; Krile is
                                        ; Galuf) at level param or above
K_GIL           = 3                     ; gil >= addr (24 bits)
K_GE16          = 4                     ; word at addr >= param
K_KILLS         = 5                     ; monsters defeated >= param
K_BEST          = 6                     ; bestiary entries >= param
K_MASTER        = 7                     ; job param mastered by all four
K_ALLJOBS       = 8                     ; every job mastered by all four
K_KRILE         = 9                     ; Krile in the party
K_MAP           = 10                    ; the party on map param
K_TABLETS       = 11
K_WEAPONS       = 12
K_CHESTS        = 13                    ; chest flags >= param
K_SUB           = 14                    ; the submarine
K_WALK          = 15                    ; walked away from the final battle

.macro ach_rec kind, addr, param
        .byte   kind
        .faraddr addr
        .word   param
.endmacro

; event flag n: 0-255 at $0a14, 256-511 at $0a34, Advance's $02xx at $0a0c
.macro ach_flag n
.if (n) < 256
        ach_rec K_FLAG, $7e0a14 + (n) / 8, 1 << ((n) & 7)
.elseif (n) < 512
        ach_rec K_FLAG, $7e0a34 + ((n) - 256) / 8, 1 << (((n) - 256) & 7)
.else
        ach_rec K_FLAG, $7e0a0c + ((n) - 512) / 8, 1 << (((n) - 512) & 7)
.endif
.endmacro

; job j available (the job menu's bits, bit 7 first)
.macro ach_job j
        ach_rec K_FLAG, $7e0840 + (j) / 8, $80 >> ((j) & 7)
.endmacro

.macro ach_level c, l
        ach_rec K_LEVEL, c, l
.endmacro

.macro ach_kind k, p
        ach_rec k, 0, p
.endmacro

.macro ach_killed e
        ach_rec K_GE16, SAVE_EX_KILLS + 2 * (e), 1
.endmacro

.macro ach_boss b
        ach_rec K_FLAG, ACH_BOSS, b
.endmacro

; jobs (FF5U numbers)
J_KNIGHT = 0
J_MONK = 1
J_THIEF = 2
J_DRAGOON = 3
J_NINJA = 4
J_SAMURAI = 5
J_BERSERKER = 6
J_RANGER = 7
J_MYSTIC = 8
J_WHITE = 9
J_BLACK = 10
J_TIME = 11
J_SUMMONER = 12
J_BLUE = 13
J_RED = 14
J_BEAST = 15
J_CHEMIST = 16
J_GEOMANCER = 17
J_BARD = 18
J_DANCER = 19
J_MIME = 20
J_NECRO = 22
J_ORACLE = 23
J_CANNON = 24
J_GLADIATOR = 25

; one record (6 bytes) per achievement, in the list's order (n: the
; line of achievements.txt, 0-based; their names are never committed)
AchTbl:
        ach_kind K_NONE, 0                      ; 0
        ach_flag 21                             ; 1: the pirate ship sets sail
        ach_job J_KNIGHT                        ; 2: wind crystal
        ach_flag 32                             ; 3: Faris
        ach_kind K_KILLS, 100                   ; 4
        ach_flag 36                             ; 5: Hiryu
        ach_level 0, 10                         ; 6
        ach_level 1, 10                         ; 7
        ach_level 2, 10                         ; 8
        ach_level 3, 10                         ; 9
        ach_job J_TIME                          ; 10: water crystal
        ach_kind K_BEST, 32                     ; 11: 32 bestiary entries
        ach_flag 45                             ; 12: Cid
        ach_rec K_GIL, 10000, 0                 ; 13
        ach_kind K_KILLS, 300                   ; 14
        ach_job J_NINJA                         ; 15: fire
        ach_flag 43                             ; 16: Sarisa
        ach_flag 74                             ; 17
        ach_job J_SAMURAI                       ; 18: earth
        ach_rec K_GIL, 50000, 0                 ; 19
        ach_flag 85                             ; 20
        ach_level 0, 25                         ; 21
        ach_level 1, 25                         ; 22
        ach_level 3, 25                         ; 23
        ach_level 2, 25                         ; 24
        ach_flag 69                             ; 25: Gilgamesh, Big Bridge
        ach_kind K_BEST, 96                     ; 26: 96 bestiary entries
        ach_kind K_KILLS, 1000                  ; 27
        ach_flag 93                             ; 28: the moogle
        ach_flag 100                            ; 29: Kelger
        ach_kind K_SUB, 0                       ; 30
        ach_kind K_KRILE, 0                     ; 31
        ach_flag 331                            ; 32: Gilgamesh at Exdeath's castle
        ach_flag 121                            ; 33: Exdeath
        ach_flag 336                            ; 34: Ghido
        ach_rec K_GIL, 200000, 0                ; 35
        ach_kind K_TABLETS, 0                   ; 36
        ach_kind K_BEST, 192                    ; 37: 192 bestiary entries
        ach_kind K_KILLS, 2000                  ; 38
        ach_kind K_MAP, 317                     ; 39: the dwarves
        ach_kind K_WEAPONS, 0                   ; 40
        ach_job J_MIME                          ; 41: Gogo
        ach_rec K_FLAG, $7e0a42, $02bc          ; 42
        ach_flag 376                            ; 43: Necrophobe
        ach_rec K_GIL, 500000, 0                ; 44
        ach_killed BEST_NEO_EXDEATH             ; 45
        ach_boss ACH_B_LETTER                   ; 46
        ach_flag 391                            ; 47
        ach_kind K_MASTER, J_MONK               ; 48
        ach_kind K_MASTER, J_THIEF              ; 49
        ach_level 0, 50                         ; 50
        ach_level 3, 50                         ; 51
        ach_level 2, 50                         ; 52
        ach_level 1, 50                         ; 53
        ach_kind K_MASTER, J_NINJA              ; 54
        ach_kind K_MASTER, J_BLUE               ; 55
        ach_kind K_MASTER, J_KNIGHT             ; 56
        ach_kind K_MASTER, J_WHITE              ; 57
        ach_kind K_MASTER, J_RANGER             ; 58
        ach_kind K_MASTER, J_BLACK              ; 59
        ach_kind K_MASTER, J_SUMMONER           ; 60
        ach_kind K_MASTER, J_GEOMANCER          ; 61
        ach_kind K_MASTER, J_BERSERKER          ; 62
        ach_kind K_MASTER, J_MYSTIC             ; 63
        ach_kind K_MASTER, J_BARD               ; 64
        ach_kind K_MASTER, J_TIME               ; 65
        ach_kind K_MASTER, J_RED                ; 66
        ach_kind K_MASTER, J_SAMURAI            ; 67
        ach_kind K_MASTER, J_BEAST              ; 68
        ach_kind K_MASTER, J_DRAGOON            ; 69
        ach_kind K_MASTER, J_DANCER             ; 70
        ach_kind K_MASTER, J_CHEMIST            ; 71
        ach_killed BEST_SHINRYU                 ; 72
        ach_killed BEST_OMEGA                   ; 73
        ach_kind K_MASTER, J_MIME               ; 74
        ach_kind K_MASTER, J_ORACLE             ; 75
        ach_kind K_MASTER, J_GLADIATOR          ; 76
        ach_kind K_MASTER, J_CANNON             ; 77
        ach_kind K_WALK, 0                      ; 78
        ach_level 0, 75                         ; 79
        ach_level 1, 75                         ; 80
        ach_level 2, 75                         ; 81
        ach_level 3, 75                         ; 82
        ach_boss ACH_B_ENUO                     ; 83
        ach_boss ACH_B_OMEGA2                   ; 84
        ach_level 0, 99                         ; 85
        ach_level 1, 99                         ; 86
        ach_level 2, 99                         ; 87
        ach_level 3, 99                         ; 88
        ach_boss ACH_B_NEOSHIN                  ; 89
        ach_kind K_MASTER, J_NECRO              ; 90
        ach_kind K_ALLJOBS, 0                   ; 91
        ach_flag 522                            ; 92: the Cloister's sixth stage
        ach_kind K_BEST, BEST_ENTRIES           ; 93: the whole bestiary
        ach_kind K_CHESTS, ACH_CHESTS           ; 94
.assert (* - AchTbl) / 6 = ACH_COUNT, error, "AchTbl"

AchKindTbl:
        .addr   AchNo, AchKFlag, AchKLevel, AchKGil, AchKGe16, AchKKills
        .addr   AchKBest, AchKMaster, AchKAllJobs, AchKKrile, AchKMap
        .addr   AchKTablets, AchKWeapons, AchKChests, AchKSub, AchKWalk

; the twelve legendary weapons (Sealed Castle Kuza, events 1585-1596):
; items 21, 11, 12, 31, 39, 47, 69, 78, 61, 55, 74, 81
; item id -> its bit in ACH_WPN
AchWpnBit:
.repeat 256, i
        .word   ((i) = 21) * $0001 | ((i) = 11) * $0002 | ((i) = 12) * $0004 | ((i) = 31) * $0008 | ((i) = 39) * $0010 | ((i) = 47) * $0020 | ((i) = 69) * $0040 | ((i) = 78) * $0080 | ((i) = 61) * $0100 | ((i) = 55) * $0200 | ((i) = 74) * $0400 | ((i) = 81) * $0800
.endrep

AchSlotJobOfs:
        .word   $00, $2c, $58, $84

AchBitTbl:
        .byte   $01, $02, $04, $08, $10, $20, $40, $80

; ---------------------------------------------------------------------------

; [ field: every frame (FieldLoop), one achievement ]

AchFieldFrame_ext:
        php
        longai
        pha
        phx
        phy
        lda     f:SAVE_EX_MAGIC
        cmp     #SAVE_EX_MAGIC_VALUE
        bne     @done
        lda     f:$7e0ad6               ; riding on a world map: not now (the
        and     #$03ff                  ; view from the air leaves no time: the
        cmp     #5                      ; counts dropped a frame), all on landing
        bcs     :+
        lda     f:$7e0adc
        and     #$00ff
        bne     @done
:       lda     f:ACH_TICK
        inc
        cmp     #ACH_COUNT
        bcc     :+
        lda     #0
:       sta     f:ACH_TICK
        tax
        jsr     AchCheck
@done:  ply
        plx
        pla
        plp
        rtl

; [ check them all (the list opens) ]

AchEval_ext:
        php
        longai
        pha
        phx
        phy
        lda     f:SAVE_EX_MAGIC
        cmp     #SAVE_EX_MAGIC_VALUE
        bne     @done
        ldx     #1
:       phx
        jsr     AchCheck
        plx
        inx
        cpx     #ACH_COUNT
        bne     :-
        ldx     #0                      ; the master last
        jsr     AchCheck
@done:  ply
        plx
        pla
        plp
        rtl

; ---------------------------------------------------------------------------

; [ check achievement x (a16 i16): its bit set when unlocked ]
.a16
AchCheck:
        txa
        sta     f:ACH_I
        jsr     AchGot
        bne     @done                   ; already unlocked
        lda     f:ACH_I
        bne     @rec
        jsr     AchAllOthers            ; the master
        bra     @test
@rec:   asl                             ; record: 6 bytes
        sta     f:ACH_T
        asl
        clc
        adc     f:ACH_T
        tax
        lda     f:AchTbl+1,x
        sta     f:ACH_ADDR
        lda     f:AchTbl+3,x
        and     #$00ff
        sta     f:ACH_BANK
        lda     f:AchTbl+4,x
        sta     f:ACH_PARAM
        lda     f:AchTbl,x
        and     #$00ff
        asl
        tax
        jsr     (.loword(AchKindTbl),x)
@test:  bcc     @done
        lda     f:ACH_I                 ; unlocked
        and     #7
        tax
        lda     f:AchBitTbl,x
        and     #$00ff
        sta     f:ACH_MASK
        lda     f:ACH_I
        lsr3
        tax
        shorta
        lda     f:ACH_MASK
        ora     f:ACH_GOT,x
        sta     f:ACH_GOT,x
        longa
@done:  rts

; [ a16 = achievement a's bit (z clear if unlocked) ]
AchGot:
        pha
        and     #7
        tax
        lda     f:AchBitTbl,x
        and     #$00ff
        sta     f:ACH_MASK
        pla
        lsr3
        tax
        lda     f:ACH_GOT,x
        and     f:ACH_MASK
        rts

; [ carry set if achievements 1-94 are all unlocked ]
AchAllOthers:
        lda     f:ACH_GOT
        ora     #$0001
        cmp     #$ffff
        bne     AchNo
        ldx     #2
:       lda     f:ACH_GOT,x
        cmp     #$ffff
        bne     AchNo
        inx2
        cpx     #10
        bne     :-
        lda     f:ACH_GOT+10
        ora     #$8000                  ; bit 95: no achievement
        cmp     #$ffff
        bne     AchNo
AchYes: sec
        rts
AchNo:  clc
        rts

; [ a16 = word at ACH_ADDR (bank $7e or $31) ]
AchReadP:
        lda     f:ACH_ADDR
        tax
AchReadX:
        lda     f:ACH_BANK
        cmp     #^SAVE_EX_LIVE
        beq     :+
        lda     f:$7e0000,x
        rts
:       lda     f:ACH_SRAM0,x
        rts

; ---------------------------------------------------------------------------

; tests (a16 i16): carry set if unlocked

AchKFlag:
        jsr     AchReadP
        and     f:ACH_PARAM
        cmp     f:ACH_PARAM
        beq     AchYes
        clc
        rts

AchKGe16:
        jsr     AchReadP
        cmp     f:ACH_PARAM
        rts

; the character ACH_ADDR (Krile as Galuf) at level ACH_PARAM or above
AchKLevel:
        ldx     #0
@loop:  lda     f:$7e0500,x             ; character id (bits 0-2)
        and     #7
        cmp     #4
        bne     :+
        lda     #2
:       cmp     f:ACH_ADDR
        bne     @next
        lda     f:$7e0502,x             ; level
        and     #$00ff
        cmp     f:ACH_PARAM
        bcs     AchYes
@next:  txa
        clc
        adc     #$50
        tax
        cpx     #4 * $50
        bne     @loop
        clc
        rts

AchKKrile:
        ldx     #0
:       lda     f:$7e0500,x
        and     #7
        cmp     #4
        beq     AchYes
        txa
        clc
        adc     #$50
        tax
        cpx     #4 * $50
        bne     :-
        clc
        rts

; gil (24 bits) >= ACH_ADDR
AchKGil:
        lda     f:$7e0949
        and     #$00ff
        cmp     f:ACH_BANK
        bne     :+
        lda     f:$7e0947
        cmp     f:ACH_ADDR
:       rts

; monsters defeated (the bestiary's kills)
AchKKills:
        lda     #0
        sta     f:ACH_T
        ldx     #(BEST_ENTRIES - 1) * 2
@loop:  lda     f:SAVE_EX_KILLS,x
        clc
        adc     f:ACH_T
        bcc     :+
        lda     #$ffff
:       sta     f:ACH_T
        dex2
        bpl     @loop
        lda     f:ACH_T
        cmp     f:ACH_PARAM
        rts

AchKBest:
        jsr     AchBestCount
        cmp     f:ACH_PARAM
        rts

; a16 = bestiary entries with kills
AchBestCount:
        lda     #0
        sta     f:ACH_T
        ldx     #(BEST_ENTRIES - 1) * 2
@loop:  lda     f:SAVE_EX_KILLS,x
        beq     :+
        lda     f:ACH_T
        inc
        sta     f:ACH_T
:       dex2
        bpl     @loop
        lda     f:ACH_T
        rts

AchKMaster:
        lda     f:ACH_PARAM
        jmp     AchMastered

; every job but the Freelancer (nothing to learn)
AchKAllJobs:
        lda     #0
@loop:  pha
        jsr     AchMastered
        pla
        bcc     @no
        inc
        cmp     #26
        bne     @loop
        sec
        rts
@no:    clc
        rts

; carry set if all four have job a at its highest level
AchMastered:
        sta     f:ACH_J
        tax
        lda     f:UltJobAbilityCount,x
        and     #$00ff
        sta     f:ACH_NEED
        ldy     #0
:       jsr     AchJobLevel
        cmp     f:ACH_NEED
        bcc     @no
        iny
        cpy     #4
        bne     :-
        sec
        rts
@no:    clc
        rts

; a16 = level of job ACH_J in party slot y (as the menu's JobDataAddr)
AchJobLevel:
        tya
        asl
        tax
        lda     f:ACH_J
        cmp     #22
        bcs     @new
        asl
        clc
        adc     f:AchSlotJobOfs,x
        tax
        lda     f:$7e0843,x
        bra     @lvl
@new:   sbc     #22                     ; carry set
        asl
        sta     f:ACH_T
        tya
        asl3
        clc
        adc     f:ACH_T
        tax
        lda     f:$7e0000 + .loword(ULT_JOBDATA),x
@lvl:   xba
        lsr4
        and     #$000f
        rts

; the party on map ACH_PARAM
AchKMap:
        lda     f:$7e0ad6
        and     #$03ff
        cmp     f:ACH_PARAM
        beq     :+
        clc
        rts
:       sec
        rts

; flag 15 set (event 798) and 193 clear (event 1415: the submarine)
AchKSub:
        lda     f:$7e0a14 + 15 / 8
        and     #$0080
        beq     :+
        lda     f:$7e0a14 + 193 / 8
        and     #$0002
        bne     :+
        sec
        rts
:       clc
        rts

; the four tablets: flags 131, 142, 145, 147 (events 1545-1548 clear them
; when the weapons are unsealed)
AchKTablets:
        shorta
        lda     f:$7e0a14 + 131 / 8
        and     #$08
        beq     :+
        lda     #$01
        jsr     AchTabSet
:       lda     f:$7e0a14 + 142 / 8
        and     #$40
        beq     :+
        lda     #$02
        jsr     AchTabSet
:       lda     f:$7e0a14 + 145 / 8
        and     #$02
        beq     :+
        lda     #$04
        jsr     AchTabSet
:       lda     f:$7e0a14 + 147 / 8
        and     #$08
        beq     :+
        lda     #$08
        jsr     AchTabSet
:       lda     f:ACH_TAB
        and     #$0f
        cmp     #$0f
        longa
        beq     :+
        lda     f:ACH_WPN               ; or all twelve weapons, which only the
        and     #$0fff                  ; four tablets unseal (a save made after
        cmp     #$0fff                  ; the game took them back)
        beq     :+
        clc
        rts
:       sec
        rts

.a8
AchTabSet:
        ora     f:ACH_TAB
        sta     f:ACH_TAB
        rts
.a16

; the legendary weapons in the inventory or in hand: seen
AchKWeapons:
        ldx     #0
@inv:   lda     f:$7e0640,x             ; item ids
        and     #$00ff
        jsr     AchWpnSeen
        inx
        cpx     #256
        bne     @inv
        ldx     #0
@hand:  phx
        lda     f:$7e0511,x             ; both hands (shield or weapon)
        pha
        and     #$00ff
        jsr     AchWpnSeen
        pla
        xba
        and     #$00ff
        jsr     AchWpnSeen
        lda     f:$7e0513,x
        pha
        and     #$00ff
        jsr     AchWpnSeen
        pla
        xba
        and     #$00ff
        jsr     AchWpnSeen
        pla
        clc
        adc     #$50
        tax
        cpx     #4 * $50
        bne     @hand
        lda     f:ACH_WPN
        and     #$0fff
        cmp     #$0fff
        beq     :+
        clc
        rts
:       sec
        rts

; item a: its ACH_WPN bit (keeps x)
AchWpnSeen:
        phx
        asl
        tax
        lda     f:AchWpnBit,x
        beq     :+
        ora     f:ACH_WPN
        sta     f:ACH_WPN
:       plx
        rts

; chests opened (flags of chests 0-335 at $09d4)
AchKChests:
        lda     #0
        sta     f:ACH_T
        ldx     #0
@byte:  lda     f:$7e09d4,x
        and     #$00ff
@bit:   lsr
        bcc     :+
        pha
        lda     f:ACH_T
        inc
        sta     f:ACH_T
        pla
:       cmp     #0
        bne     @bit
        inx
        cpx     #336 / 8
        bne     @byte
        lda     f:ACH_T
        cmp     f:ACH_PARAM
        rts

; ---------------------------------------------------------------------------

; [ battle: monster a16 died (BestKill_ext); keeps a and x ]
.a16
AchKill:
        pha
        cmp     #MON_ENUO
        bne     :+
        lda     #ACH_B_ENUO
        bra     @set
:       cmp     #MON_OMEGA2
        bne     :+
        lda     #ACH_B_OMEGA2
        bra     @set
:       cmp     #MON_NEO_SHINRYU
        bne     :+
        lda     #ACH_B_NEOSHIN
        bra     @set
:       cmp     #MON_NEO_PART0
        bcc     @done
        cmp     #MON_NEO_PART3 + 1
        bcs     @done
        phx                             ; x: the dying one's slot * 2
        phy
        txa
        sta     f:ACH_TMPX
        ldx     #7 * 2                  ; the other parts: all dead?
@part:  txa
        cmp     f:ACH_TMPX
        beq     @nextp
        lda     f:$7e4020,x             ; BattleMonsterID
        cmp     #MON_NEO_PART0
        bcc     @nextp
        cmp     #MON_NEO_PART3 + 1
        bcs     @nextp
        txa
        asl6                            ; slot * $80
        tay
        lda     $2200 + $1a,y           ; its status 1
        and     #$0080
        beq     @alive
@nextp: dex2
        bpl     @part
        ply
        ldx     #0                      ; party status 1 ($80: dead)
:       lda     f:$7e201a,x
        and     #$0080
        bne     @dead
        txa
        clc
        adc     #$0080
        tax
        cpx     #$0200
        bne     :-
        plx
        lda     #ACH_B_LETTER
        bra     @set
@alive: ply
        plx
        bra     @done
@dead:  plx
        bra     @done
@set:   shorta
        ora     f:ACH_BOSS
        sta     f:ACH_BOSS
        longa
@done:  pla
        rts

; [ K_WALK: "You escaped from the final battle" (its turn in the field's
;   round, one achievement a frame: about every 1.6 s, as the others) ]

; as the old Steam version (2015, the 2013 mobile game's port): the party
; leaves the final area after Exdeath's tree scene and gets back to the
; world map without fighting him (the battle itself cannot be fled). The
; last floor (map 509) with flag $19F (event 1827's last command: the scene
; seen) marks it; a world map (0-4) then gives the achievement. The final
; battle's start clears the mark (ClearSnap_ext: the ending shows world
; maps). Kept in the save block, so a save in the Rift keeps it.
AR_FLAG         = $19f
AR_LAST_FLOOR   = 509
.a16
AchWalkAway:
        lda     f:$7e0ad6               ; map
        and     #$03ff
        cmp     #AR_LAST_FLOOR
        bne     @away
        lda     f:$7e0a14 + AR_FLAG / 8
        and     #1 << (AR_FLAG & 7)
        beq     @done
        shorta
        lda     f:ACH_BOSS
        ora     #ACH_B_PEND
        sta     f:ACH_BOSS
        longa
        rts
@away:  cmp     #5
        bcs     @done                   ; not a world map
        shorta
        lda     f:ACH_BOSS
        bit     #ACH_B_PEND
        beq     :+
        and     #<~ACH_B_PEND
        ora     #ACH_B_ESCAPE
        sta     f:ACH_BOSS
:       longa
@done:  rts

AchKWalk:
        jsr     AchWalkAway
        lda     f:ACH_BOSS
        and     #ACH_B_ESCAPE
        beq     :+
        sec
        rts
:       clc
        rts

; [ the final battle begins (ClearSnap_ext): no walking away after it ]
.a8
AchFinalBattle:
        pha                             ; (a: the battle, kept for the caller)
        lda     f:ACH_BOSS
        and     #<~ACH_B_PEND
        sta     f:ACH_BOSS
        pla
        rts

; ---------------------------------------------------------------------------

; [ the list (jml from the main menu, a8 i16) ]

; In the Config screen's window (rows 12 px apart: bestiary.asm's cells), with
; a wider title window: "Achievements  n/95"; as FF6 Ultimate's, five a page
; (icon, name; grey until unlocked); the selected one's description below. Up/down move,
; left/right and L/R turn pages, B leaves.

.a8
Achieve_ext:
        php
        longai
        lda     #1                      ; Config's name/help: not now
        sta     f:CFG_EX
        jsr     AchOpen                 ; fade out, the Config screen's frame
        jsl     AchEval_ext
        lda     #0
        sta     f:ACH_PAGE
        sta     f:ACH_ROW
        lda     #$ffff                  ; no icons yet
        sta     f:ACH_SHOWN
        jsr     AchDraw
@loop:  jsl     BestWaitC2
        longa
        lda     f:$00010a               ; buttons pressed (menu dp $0100)
        beq     @loop
        sta     f:ACH_KEY
        jsr     AchInput
        bcc     @loop
        shorta
        lda     #$f0                    ; hide the hand
        sta     f:$7e0201
        jsl     BestOamC2
        longa
        plp
        shorta                          ; back to the main menu
        c2call  _c2b2bd
        lda     #$01
        jml     _c2a06b


; [ fade out, then the Config screen (state 9) as _c2a06b shows a screen,
;   with the achievements' wider title window; back here, not to the menu's
;   loop ]
.a16
AchOpen:
        shorta
        c2call  _c2b2bd                 ; fade out, nmi off
AchOpenFaded:                           ; (extra.asm: already faded out)
        shorta
        lda     #$09
        sta     $43                     ; menu state
        pea     $7e7e
        plb
        plb
        longa
        jsl     VwfInit_ext
        c2call  _c2c16a                 ; tilemaps, hdma, cursor data
        c2call  _c2a16e                 ; sprites
        lda     f:_c0e60e + 2 * 8       ; state 9's init
        sta     $c7
        jsl     CallC2
        longa
        lda     #.loword(LoadMenuTilemap)
        sta     $c7
        lda     #$5000                  ; the bg3 buffer
        sta     $e6
        lda     #.loword(AchTitleScriptU)
        jsl     CallC2
        pea     $0000
        plb
        plb
        shorta
        lda     #0
        sta     f:hCGADD
        longa
        lda     #0
        sta     f:hOAMADDL
        sta     f:hVMADDL
        ldx     #.loword(_c0f5b2)       ; sprites, palettes, vram
        c2call  _c2a0f6
        ldx     #.loword(_c0f5b9)
        c2call  _c2a0f6
        ldx     #.loword(_c0f58b)
        c2call  _c2a0f6
        shorta
        lda     #$04
        sta     $ca
        lda     #$00
        sta     f:$7e7511
        c2call  _c2a106                 ; wait for vblank
        lda     f:$7e750e
        sta     f:hHDMAEN
        lda     f:hRDNMI
        lda     #$81
        sta     f:hNMITIMEN
        lda     #$00
        sta     f:$7e7522
        sta     f:$7e7525
        lda     #$03                    ; fade in
        sta     f:$7e7513
        pea     $7e7e                   ; as the menu loop (_c2a2e9)
        plb
        plb
        longa
        rts

; [ input: carry set = leave ]
.a16
AchInput:
        lda     f:ACH_KEY
        bit     #BJOY_B
        beq     :+
        sec
        rts
:       bit     #BJOY_UP
        beq     @down
        lda     f:ACH_ROW
        beq     :+
        dec
        sta     f:ACH_ROW
        jmp     @redraw
:       lda     f:ACH_PAGE              ; to the previous page's last
        sec
        sbc     #ACH_ROWS
        bcs     :+
        lda     #(ACH_COUNT - 1) / ACH_ROWS * ACH_ROWS
:       sta     f:ACH_PAGE
        lda     #ACH_ROWS - 1
        sta     f:ACH_ROW
        jmp     @clamp
@down:  bit     #BJOY_DN
        beq     @left
        lda     f:ACH_PAGE
        clc
        adc     f:ACH_ROW
        inc
        cmp     #ACH_COUNT
        bcc     :+
        lda     #0                      ; past the last: the first
        sta     f:ACH_PAGE
        sta     f:ACH_ROW
        jmp     @redraw
:       lda     f:ACH_ROW
        inc
        cmp     #ACH_ROWS
        bcc     :+
        lda     f:ACH_PAGE
        clc
        adc     #ACH_ROWS
        sta     f:ACH_PAGE
        lda     #0
:       sta     f:ACH_ROW
        jmp     @redraw
@left:  bit     #BJOY_LT | BJOY_L
        beq     @right
        lda     f:ACH_PAGE
        sec
        sbc     #ACH_ROWS
        bcs     :+
        lda     #(ACH_COUNT - 1) / ACH_ROWS * ACH_ROWS
:       sta     f:ACH_PAGE
        jmp     @clamp
@right: bit     #BJOY_RT | BJOY_R
        beq     @none
        lda     f:ACH_PAGE
        clc
        adc     #ACH_ROWS
        cmp     #ACH_COUNT
        bcc     :+
        lda     #0
:       sta     f:ACH_PAGE
@clamp: lda     f:ACH_PAGE              ; the row on the page's last one
        clc
        adc     f:ACH_ROW
        cmp     #ACH_COUNT
        bcc     @redraw
        lda     #ACH_COUNT - 1
        sec
        sbc     f:ACH_PAGE
        sta     f:ACH_ROW
@redraw:
        jsr     AchDraw
@none:  clc
        rts

; [ draw the page ]
.a16
AchDraw:
        jsr     AchLoadIcons
        lda     #1                      ; digits and marks in the proportional
        sta     f:$7e0000 + V_PROSE     ; font (vwf_menu.asm)
        jsr     BestClear
        ; title window: "Achievements", unlocked / 95
        ldx     #BEST_TXT + 3 * $40 + 16 * 2
        ldy     #.loword(AchTxtTitle)
        jsr     BestLabel
        lda     #0
        sta     f:ACH_T
        tax
:       phx
        txa
        jsr     AchGot
        beq     :+
        lda     f:ACH_T
        inc
        sta     f:ACH_T
:       plx
        inx
        cpx     #ACH_COUNT
        bne     :--
        lda     f:ACH_T
        ldx     #BEST_TXT + 3 * $40 + 25 * 2
        jsr     BestNum
        ldx     #BEST_TXT + 3 * $40 + 26 * 2
        ldy     #.loword(AchTxtOf)
        jsr     BestLabel
        ; the names, every second row (grey if locked)
        lda     #0
        sta     f:ACH_J
@row:   lda     f:ACH_PAGE
        clc
        adc     f:ACH_J
        cmp     #ACH_COUNT
        bcs     @desc
        sta     f:ACH_I
        lda     f:ACH_J                 ; rows 1, 3...: $5000 + (8 + 4j) * $40
        asl2
        clc
        adc     #8
        xba
        lsr2
        clc
        adc     #BEST_TXT
        sta     f:ACH_CELL
        lda     f:ACH_I
        asl
        tax
        lda     f:AchNamePtrs,x
        tay
        lda     f:ACH_CELL
        clc
        adc     #8 * 2
        tax
        jsr     BestLabel
        lda     f:ACH_I
        jsr     AchGot
        bne     :+
        jsr     AchGreyRow              ; locked
:       lda     f:ACH_J
        inc
        sta     f:ACH_J
        cmp     #ACH_ROWS
        bne     @row
        ; rows 11-12: the selected one's description
@desc:  lda     f:ACH_PAGE
        clc
        adc     f:ACH_ROW
        asl
        tax
        lda     f:AchDescPtrs,x
        pha
        tay
        ldx     #BEST_TXT + (6 + 2 * 11) * $40 + 4 * 2
        jsr     BestLabel
        ply                             ; the second line: past the $00
        tyx
:       lda     f:AchDesc0 & $ff0000,x
        inx
        and     #$00ff
        bne     :-
        txy
        ldx     #BEST_TXT + (6 + 2 * 12) * $40 + 4 * 2
        jsr     BestLabel
        ; the hand
        lda     f:ACH_ROW
        asl
        sta     f:B_ROW                 ; BestHand: row B_ROW + 1
        jsr     AchShowIcons
        jsr     BestHand
        lda     #0
        sta     f:$7e0000 + V_PROSE
        jsl     BestTfrC2
        rts

; [ another page: its icons' tiles into the area not shown (a frame) ]
AchLoadIcons:
        lda     f:ACH_PAGE
        cmp     f:ACH_SHOWN
        beq     @done
        sta     f:ACH_SHOWN
        asl5                            ; 288 n = 32 n + 256 n
        sta     f:ACH_T
        asl3
        clc
        adc     f:ACH_T
        adc     #.loword(AchIconGfx)
        sta     f:ACH_SRC
        lda     f:ACH_AREA
        cmp     #$0080
        beq     :+
        lda     #$0080
        bra     :++
:       lda     #$00b0
:       sta     f:ACH_AREA
        asl4                            ; tile n: vram $2000 + 16 n
        clc
        adc     #$2000
        sta     f:ACH_DST
        lda     #3
        sta     f:ACH_LINE
        lda     #1
        sta     f:ACH_LOAD
        jsl     BestWaitC2
        longa
@done:  rts

; [ the nmi (GradNmi_ext): the tiles: 3 rows of 5 x 3 ]
.a8
AchTiles:
        lda     #$00
        sta     f:ACH_LOAD
        lda     #^AchIconGfx
        sta     f:hDMA1::ADDR_B
        longa
        lda     #$1801
        sta     f:hDMA1::CTRL
        lda     f:ACH_SRC
        tax
@line:  lda     f:ACH_DST
        sta     f:hVMADDL
        clc
        adc     #$0100                  ; the next row of tiles
        sta     f:ACH_DST
        ldy     #ACH_ROWS
@icon:  txa
        sta     f:hDMA1::ADDR
        lda     #3 * 32
        sta     f:hDMA1::SIZE
        shorta
        lda     #$02
        sta     f:hMDMAEN
        longa
        txa
        clc
        adc     #ACH_ICON
        tax
        dey
        bne     @icon
        txa
        sec
        sbc     #ACH_ROWS * ACH_ICON - 3 * 32
        tax
        lda     f:ACH_LINE
        dec
        sta     f:ACH_LINE
        bne     @line
        shorta
        rts

; [ the page's sprites and palettes: sent with its text ]
.a16
AchShowIcons:
        lda     #0
        sta     f:ACH_J
@icon:  lda     f:ACH_PAGE              ; the palette: 64 bytes an icon, the
        clc                             ; second half for a locked one
        adc     f:ACH_J
        sta     f:ACH_I
        jsr     AchGot
        beq     :+
        lda     #0
        bra     :++
:       lda     #32
:       sta     f:ACH_T
        lda     f:ACH_I
        asl6
        clc
        adc     f:ACH_T
        tay
        lda     f:ACH_J
        asl5
        tax
        lda     #16
        sta     f:ACH_T
@color: phx
        tyx
        lda     f:AchIconPal,x
        plx
        sta     f:ACH_CGRAM,x
        iny2
        inx2
        lda     f:ACH_T
        dec
        sta     f:ACH_T
        bne     @color
        lda     f:ACH_J                 ; y: 24 a row
        asl3
        sta     f:ACH_T
        asl
        clc
        adc     f:ACH_T
        adc     #ACH_ICON_Y
        xba
        ora     #ACH_ICON_X
        sta     f:ACH_T
        lda     f:ACH_J                 ; tile: 3 an icon; palette 1 on
        inc
        asl
        ora     #$0030                  ; in front of the windows
        xba
        ora     f:ACH_AREA
        clc
        adc     f:ACH_J
        adc     f:ACH_J
        adc     f:ACH_J
        pha
        lda     f:ACH_J
        asl4
        tax
        ldy     #0
@piece: phx                             ; the four 16 x 16
        tyx
        lda     f:AchPieceXY,x
        clc
        adc     f:ACH_T
        plx
        sta     f:ACH_OAM,x
        phx
        tyx
        lda     f:AchPieceTile,x
        clc
        adc     3,s
        plx
        sta     f:ACH_OAM + 2,x
        inx4
        iny2
        cpy     #8
        bne     @piece
        pla
        lda     f:ACH_J
        inc
        sta     f:ACH_J
        cmp     #ACH_ROWS
        jne     @icon
        shorta
        lda     #$02                    ; the palettes (the sprites: BestHand)
        tsb     $ca
        longa
        rts

AchPieceXY:
        .word   $0000, $0008, $0800, $0808
AchPieceTile:
        .word   $00, $01, $10, $11

.pushseg
.segment "ach_icons"
AchIconGfx:
        .incbin "achieve_icons.dat"     ; tools/gen_achieve_icons.py (build/gba)
AchIconPal = AchIconGfx + ACH_COUNT * ACH_ICON
.popseg

; [ grey (palette 1) the row at ACH_CELL, columns 3-28, and the row above ]
AchGreyRow:
        phb
        pea     $7e7e
        plb
        plb
        lda     f:ACH_CELL
        clc
        adc     #3 * 2
        tax
:       lda     a:$0000,x
        and     #$e3ff
        ora     #$0400
        sta     a:$0000,x
        txa                             ; the row above
        sec
        sbc     #$40
        tay
        lda     a:$0000,y
        and     #$e3ff
        ora     #$0400
        sta     a:$0000,y
        inx2
        txa
        sec
        sbc     f:ACH_CELL
        cmp     #29 * 2
        bne     :-
        plb
        rts

.a8
