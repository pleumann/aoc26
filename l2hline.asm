; Draws a horizontal run of pixels in LAYER 2,1. Maps layer 2 over the ROM at
; address 0 (slot 0), like the routines in layer2.asm.
;
; Entry:    HL  x + 256 * y
;           DE  length (1..256, must not leave the row)
;           BC  color
;
l2_hline:       di
                ld      a,h
                rlca
                rlca
                rlca
                and     7
                add     a,18

                db      $ed,$92,$50     ; nextreg $50,a

                ld      a,h
                and     31
                ld      h,a

                ld      (hl),c
                dec     de
                ld      a,d
                or      e
                jr      z,l2_hline_done

                ld      b,d
                ld      c,e
                ld      d,h
                ld      e,l
                inc     de
                ldir

l2_hline_done:  db      $ed,$91,$50,$ff ; nextreg $50,$ff (ROM)

                ei
                ret
