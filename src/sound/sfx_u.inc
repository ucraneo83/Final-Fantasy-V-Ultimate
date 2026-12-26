; Advance's sounds $B4 (Earthen Wall) and $BC (Hellfire) as scripts of the
; SNES's sound program (its commands: sound/ff5-spc.asm; a note is pitch x 15 +
; duration, $b4 on a tie; 96 ticks a second)
SfxU_ptr = $4800 + $010e

SfxU:
; a rumble that comes near, five seconds: a low tone shaken by the noise of
; the next channel ($e0)
SfxU_golem1:
        .byte   $d2,$30, $ea,$04, $e4,$00, $e0, $d3,$18,$98
        .byte   $00, $b4, $d3,$30,$08, $b6, $f2
SfxU_golem2:
        .byte   $d2,$20, $d3,$18,$78, $dd,$0d, $de, $0b
        .byte   $f0,$12, $dd,$14,$bf, $dd,$0c,$bf, $dd,$11,$bf, $f1
        .byte   $d3,$28,$08, $dd,$12,$bc, $dd,$0d,$bc, $f2
; a tone that dips and climbs, then goes from side to side, over rising noise
SfxU_ifrit1:
        .byte   $d2,$68, $ea,$04, $e4,$01, $d5,$08,$f8, $0b, $d5,$28,$0f, $b9
        .byte   $db,$ff,$c0, $b4,$b4,$b6, $d3,$14,$08, $ba, $f2
SfxU_ifrit2:
        .byte   $d2,$50, $dd,$0c,$de,$0a, $dd,$0f,$be, $dd,$11,$be, $dd,$13,$be
        .byte   $f0,$13, $dd,$15,$be, $dd,$16,$be, $f1, $d3,$14,$08, $ba, $f2
SfxU_end:
