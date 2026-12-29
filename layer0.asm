; Selects LAYER 0 (the classic screen) in NextZXOS, in case a program that ran
; before left Layer 2 switched on. Counterpart of l2_enable in layer2.asm.
;
l0_enable:      ld      de,$01d5        ; IDE_MODE
                ld      a,1             ; change mode
                exx
                ld      bc,$0000        ; layer 0
                exx
                ld      c,7
                rst     $08
                db      $94             ; M_P3DOS
                ret
