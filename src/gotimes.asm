; ---------------------------------------------------------------------------
; Game over: the pit board. Each car's race time in finishing order (the rest
; after, by how far round they got, with no time), a dot by each (the last
; player's in their car's colour, the others gold), and the laps that player
; did. Run with the game over picture (SCR0) paged in at 0x8000; this code
; sits in that page's spare top, put there by hfail. A = the player's car.
; ---------------------------------------------------------------------------
GT_X     equ 181        ; times: left edge
GT_Y     equ 41         ; first row's top; rows every GT_DY
GT_DY    equ 11
GT_DOT   equ 232        ; the dots
GL_X     equ 214        ; LAP n/4
GL_Y     equ 29
G_SLASH  equ 10
G_COLON  equ 11
G_DOT    equ 12
G_MINE   equ 13
G_OTHER  equ 14

gotimes:
        ld (gtme),a
        ld ix,cars              ; order: finished cars by place, then the rest
        ld hl,gkey              ;  by laps and checkpoints
        ld b,NCARS
.k:     ld a,(ix+C_ORDER)
        or a
        jr z,1F
        cpl
        jr 2F
1:      ld a,(ix+C_LAP)
        add a,a
        add a,a
        add a,a
        add a,(ix+C_NEXTCP)
2:      ld (hl),a
        inc hl
        ld de,CARSIZE
        add ix,de
        djnz .k
        ld a,GT_Y
        ld (gy),a
        ld c,NCARS
.row:   push bc
        ld hl,gkey              ; the biggest key left
        ld de,0                 ; D = best key + 1, E = car
        ld b,0
.q:     ld a,(hl)
        inc a
        cp d
        jr c,1F
        jr z,1F
        ld d,a
        ld e,b
1:      inc hl
        inc b
        ld a,b
        cp NCARS
        jr nz,.q
        ld hl,gkey
        ld d,0
        add hl,de
        ld (hl),255             ; (taken)
        ld a,e
        call grow
        ld a,(gy)
        add a,GT_DY
        ld (gy),a
        pop bc
        dec c
        jr nz,.row
        ld a,(gtme)             ; LAP: the player's laps done, of LAPS
        call gix
        ld a,(ix+C_LAP)
        dec a
        jp p,1F
        xor a
1:      cp LAPS+1
        jr c,1F
        ld a,LAPS
1:      ld hl,gbuf
        ld (hl),a
        inc hl
        ld (hl),G_SLASH
        inc hl
        ld (hl),LAPS
        inc hl
        ld (hl),255
        ld hl,gbuf
        ld bc,GL_X*256+GL_Y
        jp gstr

; IX = car A
gix:    ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,cars
        add hl,de
        push hl
        pop ix
        ret

; one row: car A's time (if it finished) and its dot
grow:   ld (gcar),a
        call gix
        ld a,(ix+C_ORDER)
        or a
        jr z,.dot
        ld l,(ix+C_LAST)        ; frames, from the first crossing to the last
        ld h,(ix+C_LAST+1)
        ld e,(ix+C_FIRST)
        ld d,(ix+C_FIRST+1)
        or a
        sbc hl,de
        ld de,gbuf
        ld bc,3000              ; minutes
        call gcount
        cp 10
        jr c,1F
        ld a,9
1:      ld (de),a
        inc de
        ld a,G_COLON
        ld (de),a
        inc de
        ld bc,50                ; seconds
        call gcount
        call gtwo
        ld a,G_DOT
        ld (de),a
        inc de
        ld a,l                  ; thousandths: frames x 20
        add a,a
        call gtwo
        xor a
        ld (de),a
        inc de
        ld a,255
        ld (de),a
        ld hl,gbuf
        ld a,(gy)
        ld c,a
        ld b,GT_X
        call gstr
.dot:   ld a,(gtme)
        ld hl,gcar
        cp (hl)
        ld a,G_MINE
        jr z,1F
        ld a,G_OTHER
1:      ld hl,gbuf
        ld (hl),a
        inc hl
        ld (hl),255
        dec hl
        ld a,(gy)
        inc a
        ld c,a
        ld b,GT_DOT
        jp gstr

; A = how many BC go into HL; HL = what's left
gcount: xor a
1:      or a
        sbc hl,bc
        jr c,2F
        inc a
        jr 1B
2:      add hl,bc
        ret

; A (0-99) as two digits at DE
gtwo:   ld b,0
1:      sub 10
        jr c,2F
        inc b
        jr 1B
2:      add a,10
        ld c,a
        ld a,b
        ld (de),a
        inc de
        ld a,c
        ld (de),a
        inc de
        ret

; glyphs HL (255 ends) at x B, row C, one pixel gap between
gstr:   ld a,(hl)
        inc hl
        cp 255
        ret z
        push hl
        add a,a
        ld e,a
        ld d,0
        ld hl,gtab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(hl)               ; advance, bytes a row, height
        inc hl
        ld (gw),a
        ld a,(hl)
        inc hl
        ld (gwb),a
        ld d,(hl)
        inc hl
        push bc
.r:     push bc
        ld a,(gwb)
        ld e,a
.p:     ld a,(hl)               ; two pixels
        rrca
        rrca
        rrca
        rrca
        and 15
        call nz,gplot
        inc b
        ld a,(hl)
        inc hl
        and 15
        call nz,gplot
        inc b
        dec e
        jr nz,.p
        pop bc
        inc c
        dec d
        jr nz,.r
        pop bc
        ld a,(gw)
        add a,b
        ld b,a
        pop hl
        jr gstr

; pixel colour A at x B, row C
gplot:  push hl
        push bc
        ld h,c
        ld l,0
        srl h
        rr l
        ld c,a
        ld a,b
        srl a
        or l
        ld l,a
        set 7,h
        bit 0,b
        ld a,c
        jr nz,1F
        add a,a
        add a,a
        add a,a
        add a,a
        ld c,a
        ld a,(hl)
        and 0x0f
        jr 2F
1:      ld a,(hl)
        and 0xf0
2:      or c
        ld (hl),a
        pop bc
        pop hl
        ret

gtme:   db 0
gcar:   db 0
gy:     db 0
gw:     db 0
gwb:    db 0
gkey:   ds NCARS
gbuf:   ds 10
        include "gotfont.inc"
