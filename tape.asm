; Plays a block the way the 48K ROM saves it (same pulse lengths) and shows the
; border stripes the ROM shows while loading. Needs 3.5 MHz and uncontended
; memory. Interrupts are off meanwhile.
;
; Half waves in T states: pilot 2168, sync 667 + 735, zero 855, one 1710.

; Sends one half wave: waits, then flips border color and speaker.
;
; Entry:    B   delay, takes 13 * B + 48 T states with CALL and RET
;           C   last value sent to port $FE
;
tape_edge:      djnz    tape_edge
                ld      a,c
                xor     $17             ; speaker, red/cyan or blue/yellow
                ld      c,a
                out     ($fe),a
                ret

; Sends pilot tone and sync.
;
; Entry:    HL  number of half waves (8063 = header, 3223 = data)
;
tape_pilot:     di
                ld      c,$02           ; red/cyan

tape_pilot1:    ld      b,160
                call    tape_edge
                dec     hl
                ld      a,h
                or      l
                jr      nz,tape_pilot1

                ld      b,47
                call    tape_edge
                ld      b,52
                call    tape_edge
                ei
                ret

; Sends flag byte, data and checksum.
;
; Entry:    HL  data
;           DE  length
;           BC  where to store each byte once it is through (0 = nowhere)
; Exit:     HL  1 = done, 0 = SPACE was pressed
;
tape_data:      di
                push    ix
                push    bc
                pop     ix

                ld      a,b             ; flag: 0 = header, 255 = data
                or      c
                jr      z,tape_flag
                ld      a,255
tape_flag:      ld      (tape_sum),a
                ld      c,$01           ; blue/yellow
                push    hl
                push    de
                ld      l,a
                call    tape_byte
                pop     de
                pop     hl

tape_data1:     ld      a,(hl)
                inc     hl
                push    hl
                push    de
                ld      l,a
                ld      a,(tape_sum)
                xor     l
                ld      (tape_sum),a

                ld      a,ixh
                or      a
                jr      z,tape_data2
                push    hl
                call    tape_byte
                pop     hl
                ld      (ix+0),l
                inc     ix
                jr      tape_data3
tape_data2:     call    tape_byte

tape_data3:     pop     de
                pop     hl

                ld      a,$7f           ; SPACE?
                in      a,($fe)
                rra
                jr      nc,tape_break

                dec     de
                ld      a,d
                or      e
                jr      nz,tape_data1

                ld      a,(tape_sum)
                ld      l,a
                call    tape_byte
                ld      hl,1
                jr      tape_exit

tape_break:     ld      hl,0
tape_exit:      pop     ix
                ei
                ret

; Sends the byte in L, highest bit first. Changes A, B, D, H, L.
;
tape_byte:      ld      h,8
tape_bit:       ld      d,61            ; 0
                sla     l
                jr      nc,tape_bit1
                ld      d,127           ; 1
tape_bit1:      ld      b,d
                call    tape_edge
                ld      b,d
                call    tape_edge
                dec     h
                jr      nz,tape_bit
                ret

tape_sum:       db      0
