; -------------------------------------------------------------------------
; --- Layer 2 graphics primitives -----------------------------------------
; -------------------------------------------------------------------------

; TODO: This should be integrated into the RTL properly.

__win_handle:   dw      0

; Initialize and activate layer 2
l2_enable:        
                ld      de, $01d5
                ld      a,1
                exx
                ld      bc,$0201
                exx
                ld      c,7
                rst     $08
                db      $94
                exx
                ld   (__win_handle),hl
                exx
                ret

; The routines below map one 8K page of layer 2 over the ROM at address 0
; (slot 0). Slots 1..7 stay as they are, so this works with the stack or a
; program's own paging in slot 7. Interrupts must be off while the ROM is gone.

;
; Set a pixel in LAYER 2,1
;
; Entry:    HL  x       (0..255)
;           DE  y       (0..191)
;           BC  color   (0..255)
;
l2_set_pixel:   ld      a,e
                rlca
                rlca
                rlca
                and     7
                add     a,18            ; page = 18 + y div 32

                di
                db      $ed,$92,$50     ; nextreg $50,a

                ld      a,e
                and     31
                ld      h,a             ; hl = x + 256 * (y mod 32)
                ld      (hl),c

                db      $ed,$91,$50,$ff ; nextreg $50,$ff (ROM)

                ei
                ret

;
; Get a pixel in LAYER 2,1
;
; Entry:    HL  x       (0..255)
;           DE  y       (0..191)
; Exit:     HL  color   (0..255)
;
l2_get_pixel:   ld      a,e
                rlca
                rlca
                rlca
                and     7
                add     a,18            ; page = 18 + y div 32

                di
                db      $ed,$92,$50     ; nextreg $50,a

                ld      a,e
                and     31
                ld      h,a             ; hl = x + 256 * (y mod 32)
                ld      l,(hl)
                ld      h,0

                db      $ed,$91,$50,$ff ; nextreg $50,$ff (ROM)

                ei
                ret
