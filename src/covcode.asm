; ---------------------------------------------------------------------------
; Bridge pieces back over cars that went under them (and overhead signs over
; every car). Runs from the spare top of the race screen being drawn (both
; screens hold a copy). Only the bytes the car's sprite actually drew are
; redone - its own span list says which - not the whole 9x16 box round it.
; coverbuf: count, then per piece: flag (0 bridge, 1 overhead), x (bytes),
; y, w (bytes), h, length; then w*h mask/pixel byte pairs.
; ---------------------------------------------------------------------------

; car IX: as drawn in this screen (span list, top-left address)
cvcar:  ld a,(ix+C_CRASH)       ; (not drawn: blown up, or waiting for the
        dec a                   ;  helicopter)
        cp 2
        ret c
        ld a,(backpage)
        cp SCR0
        jr nz,1F
        ld l,(ix+C_OSP0)
        ld h,(ix+C_OSP0+1)
        ld e,(ix+C_OLD0)
        ld d,(ix+C_OLD0+1)
        jr 2F
1:      ld l,(ix+C_OSP1)
        ld h,(ix+C_OSP1+1)
        ld e,(ix+C_OLD1)
        ld d,(ix+C_OLD1+1)
2:      ld (cvspan),hl
        ld (cvbase),de
        ld a,e                  ; its box: byte column, row (9 x 16)
        and 0x7f
        ld (cvbx),a
        ld a,e
        rla
        ld a,d
        rla
        ld (cvby),a
        ld hl,coverbuf
        ld a,(hl)
        inc hl
        ld (cvn),a
.piece: ld a,(cvmode)
        cp (hl)
        jr nz,.skip
        inc hl
        ld a,(hl)
        ld (cvpx),a
        inc hl
        ld a,(hl)
        ld (cvpy),a
        inc hl
        ld a,(hl)
        ld (cvpw),a
        inc hl
        ld a,(hl)
        ld (cvph),a
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (cvdata),hl
        add hl,de
        push hl                 ; next piece
        ld a,(cvpy)             ; anywhere near?
        ld b,a
        ld a,(cvby)
        add a,16
        cp b
        jr c,.far
        jr z,.far
        ld a,(cvph)
        add a,b
        ld b,a
        ld a,(cvby)
        cp b
        jr nc,.far
        ld a,(cvpx)
        ld b,a
        ld a,(cvbx)
        add a,9
        cp b
        jr c,.far
        jr z,.far
        ld a,(cvpw)
        add a,b
        ld b,a
        ld a,(cvbx)
        cp b
        jr nc,.far
        call cvspans
.far:   pop hl
        jr .count
.skip:  ld de,5
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        add hl,de
.count: ld a,(cvn)
        dec a
        ld (cvn),a
        jr nz,.piece
        ret

; the current piece over the car's sprite bytes, row by row
cvspans:
        ld a,(cvpw)             ; source bytes per piece row
        add a,a
        ld (cvpw2),a
        ld a,254                ; (no row yet)
        ld (cvlrow),a
        ld hl,(cvspan)
        ld a,(hl)
        inc hl
        or a
        ret z
        ld (cvrows),a
.row:   ld e,(hl)               ; this row's offset from the top-left
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)               ; bytes
        inc hl
        ld (cvcnt),a
        ld c,a
        ld b,0
        add hl,bc               ; (past the sprite bytes)
        ld (cvnext),hl
        ld hl,(cvbase)
        add hl,de
        ld (cvscr),hl           ; screen address of the row's first byte
        ld a,l                  ; its column and row
        and 0x7f
        ld (cvcol),a
        ld a,l
        rla
        ld a,h
        rla
        ld b,a                  ; B = screen row
        ld a,(cvpy)
        ld c,a
        ld a,b
        sub c
        jp c,.rowdone           ; above the piece
        ld c,a                  ; C = row in the piece
        ld a,(cvph)
        dec a
        cp c
        jp c,.rowdone           ; below it
        ; columns: from max(col, px) to min(col+cnt, px+pw)
        ld a,(cvpx)
        ld b,a
        ld a,(cvcol)
        cp b
        jr nc,1F
        ld a,b
1:      ld (cvc0),a
        ld a,(cvcol)
        ld hl,cvcnt
        add a,(hl)
        ld d,a                  ; D = col + cnt
        ld a,(cvpw)
        add a,b                 ; px + pw
        cp d
        jr c,1F
        ld a,d
1:      ld hl,cvc0
        sub (hl)
        jr c,.rowdone
        jr z,.rowdone
        ld (cvn2),a             ; bytes to redo
        ; source: data + (row * pw + c0 - px) * 2
        ld a,(cvlrow)           ; HL = row * pw * 2: the row before's plus
        inc a                   ;  one row, mostly (else multiplied out)
        cp c
        ld a,c
        ld (cvlrow),a
        jr nz,2F
        ld hl,(cvprod)
        ld a,(cvpw2)
        ld e,a
        ld d,0
        add hl,de
        jr 3F
2:      ld e,a
        ld a,(cvpw2)
        call cvmul
3:      ld (cvprod),hl
        ld a,(cvc0)
        ld b,a
        ld a,(cvpx)
        ld c,a
        ld a,b
        sub c
        add a,a
        ld e,a
        ld d,0
        add hl,de
        ld de,(cvdata)
        add hl,de
        ex de,hl                ; DE = source
        ld a,(cvcol)            ; screen: the row's address + (c0 - col)
        ld c,a
        ld a,b
        sub c
        ld hl,(cvscr)
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(cvn2)
        ld b,a
.col:   ld a,(de)               ; mask
        inc de
        and (hl)
        ld c,a
        ld a,(de)               ; pixels
        inc de
        or c
        ld (hl),a
        inc hl
        djnz .col
.rowdone:
        ld hl,(cvnext)
        ld a,(cvrows)
        dec a
        ld (cvrows),a
        jp nz,.row
        ret

; HL = A * E (unsigned, A up to 255, E up to 63)
cvmul:  ld hl,0
        ld d,0
        or a
        ret z
        ld b,8
.m:     add hl,hl
        rla
        jr nc,1F
        add hl,de
1:      djnz .m
        ret

