; Layer 2 helpers for the dissolve in intro.pas. Pixels with bit 7 set are
; transparent (see palette there), clearing the bit makes them visible.

;
; Copy a block into layer 2. The page is mapped over the ROM at address 0.
;
; Entry:    HL  source
;           DE  offset in page (0..8191)
;           BC  page (18..23)
;
l2_store:       ld      a,c
                ld      bc,4096
                di
                db      $ed,$92,$50     ; nextreg $50,a
                ldir
                db      $ed,$91,$50,$ff ; nextreg $50,$ff (ROM)
                ei
                ret

;
; Show all pixels in random order. A 16 bit xorshift generator visits each
; number from 1 to 65535 once; those below 49152 are pixel addresses.
;
; Entry:    HL  numbers per frame (512 = 2.6 seconds)
;
l2_dissolve:    ld      (dis_step),hl

                ld      hl,0            ; the generator never returns 0
                di
                db      $ed,$91,$50,18  ; nextreg $50,18
                res     7,(hl)
                db      $ed,$91,$50,$ff ; nextreg $50,$ff (ROM)
                inc     hl

dis_frame:      ei
                halt
                di
                ld      de,(dis_step)

dis_next:       ld      a,h             ; hl = next random number
                rra
                ld      a,l
                rra
                xor     h
                ld      h,a
                ld      a,l
                rra
                ld      a,h
                rra
                xor     l
                ld      l,a
                xor     h
                ld      h,a

                cp      192
                jr      nc,dis_skip

                ld      b,h
                rlca
                rlca
                rlca
                and     7
                add     a,18            ; page = 18 + y div 32
                db      $ed,$92,$50     ; nextreg $50,a
                ld      a,h
                and     31
                ld      h,a
                res     7,(hl)
                ld      h,b

dis_skip:       ld      a,h             ; back at 1: all done
                or      a
                jr      nz,dis_more
                ld      a,l
                dec     a
                jr      z,dis_done

dis_more:       dec     de
                ld      a,d
                or      e
                jr      nz,dis_next

                db      $ed,$91,$50,$ff ; nextreg $50,$ff (ROM)
                jr      dis_frame

dis_done:       db      $ed,$91,$50,$ff ; nextreg $50,$ff (ROM)
                ei
                ret

dis_step:       dw      0
