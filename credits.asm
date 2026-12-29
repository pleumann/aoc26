; Scrolls the classic screen up by one pixel row and puts a new row in at the
; bottom. The attributes stay where they are. Takes about 5 ms at 28 MHz: when
; called right after a HALT, it stays ahead of the display all the way down.
;
; Entry:    HL  the 32 bytes of the new row
;
cr_scroll:      push    hl
                ld      de,$4000        ; row 0
                ld      b,191

cr_row:         push    bc
                ld      h,d             ; hl = the row below de
                ld      l,e
                inc     h
                ld      a,h
                and     7
                jr      nz,cr_copy
                ld      a,l             ; next character row
                add     a,32
                ld      l,a
                jr      c,cr_copy       ; carry: next third, h is right
                ld      a,h
                sub     8
                ld      h,a

cr_copy:        push    hl
                ld      bc,32
                ldir
                pop     de
                pop     bc
                djnz    cr_row

                pop     hl              ; de = row 191 now
                ld      bc,32
                ldir
                ret
