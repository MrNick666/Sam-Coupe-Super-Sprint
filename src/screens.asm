; ---------------------------------------------------------------------------
; Between races: results and upgrades. This is an overlay: assembled to run in
; gatebuf/workbuf (free between races) and copied there from the disk image
; by 'between' just before it's needed.
; ---------------------------------------------------------------------------
        call results            ; (entry: the start of the overlay)
        ld hl,sfxnone           ; (the crowd quietens)
        di
        call sfxstart
        ei
        call upgshop
        jp blackpal

; ---------------------------------------------------------------------------
; the race is over: places, points, and the screen
results:
        call blackpal
        ; places: finished cars in order, then the rest by how far round
        ; they got (laps, checkpoints)
        ld ix,cars
        ld hl,rkey
        ld b,NCARS
.k:     ld a,(ix+C_ORDER)
        or a
        jr z,1F
        cpl                     ; 254 for the winner, 253...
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
        ld hl,rplace
        ld c,NCARS
.p:     push hl
        ld hl,rkey              ; the car with the biggest key left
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
        ld hl,rkey
        ld a,e
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld (hl),255             ; (used: key 255 + 1 = 0, never best)
        pop hl
        ld (hl),e
        inc hl
        dec c
        jr nz,.p
        ; points for each place
        ld iy,rpts              ; per place: place, avg time, avg pts, best time, best pts
        ld b,0
.pt:    push bc
        ld a,b
        ld hl,rplace
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,b
        ld (rplc),a
        ld a,(hl)
        ld (rcar),a
        call carix
        ld a,(rplc)             ; place points
        add a,a
        ld hl,placepts
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld e,(hl)
        inc hl
        ld d,(hl)
        ld (iy+0),e
        ld (iy+1),d
        ld (rtotal),de
        ld hl,0xffff            ; no lap done: no times
        ld (iy+2),l
        ld (iy+3),h
        ld (iy+6),l
        ld (iy+7),h
        ld hl,0
        ld (iy+4),l
        ld (iy+5),h
        ld (iy+8),l
        ld (iy+9),h
        ld a,(ix+C_LAP)         ; laps done
        dec a
        jp m,.notime
        jr z,.notime
        cp LAPS+1
        jr c,1F
        ld a,LAPS
1:      ld c,a
        ld l,(ix+C_LAST)        ; average: (last - first) / laps
        ld h,(ix+C_LAST+1)
        ld e,(ix+C_FIRST)
        ld d,(ix+C_FIRST+1)
        or a
        sbc hl,de
        call div8               ; HL / C
        call tenths
        ld (iy+2),l
        ld (iy+3),h
        call lappts
        ld (iy+4),l
        ld (iy+5),h
        call addtot
        ld l,(ix+C_BEST)
        ld h,(ix+C_BEST+1)
        call tenths
        ld (iy+6),l
        ld (iy+7),h
        call lappts
        ld (iy+8),l
        ld (iy+9),h
        call addtot
.notime:
        ld a,(rcar)             ; onto the car's score (not the drone's)
        cp 3
        jr nc,1F
        ld e,a
        add a,a
        add a,e
        ld e,a
        ld d,0
        ld hl,pstat
        add hl,de
        push hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,(rtotal)
        add hl,de
        jr nc,2F
        ld hl,0xffff
2:      ex de,hl
        pop hl
        ld (hl),e
        inc hl
        ld (hl),d
1:      ld de,10
        add iy,de
        pop bc
        inc b
        ld a,b
        cp NCARS
        jp nz,.pt

        ; the picture
        ld hl,24592
        ld (pccount),hl
        ld a,WINPAGE
        ld hl,0
        ld c,RESPAGE
        ld de,0
        call pcset
        ld a,RESPAGE
        out (HMPR),a
        ; status bar digits
        xor a
.hp:    ld (hpanel),a
        call hudvals
        ld a,(hpanel)           ; IX -> this panel's first cell
        ld c,a
        add a,a
        add a,a
        add a,a
        sub c
        ld l,a
        ld h,0
        ld e,l
        ld d,h
        add hl,hl
        add hl,de
        add hl,hl
        ld de,hudcells
        add hl,de
        push hl
        pop ix
        ld b,0
.hc:    push bc
        ld a,b
        ld hl,hwant
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)
        cp 10
        jr nc,.hn
        ld e,a
        ld a,b
        cp 5
        jr nz,.hb
        ld hl,RSMALL
        ld bc,SMALLSZ
        jr .hg
.hb:    ld hl,RBIG
        ld bc,BIGSET
        ld a,(hpanel)
        or a
        jr z,2F
1:      add hl,bc
        dec a
        jr nz,1B
2:      ld bc,BIGSZ
.hg:    ld a,e
        or a
        jr z,2F
1:      add hl,bc
        dec a
        jr nz,1B
2:      call gshr               ; (one pixel left and one down of the
        ld b,(ix+0)             ;  race's status bar)
        dec b
        ld c,(ix+1)
        inc c
        call mdraw
.hn:    ld de,6
        add ix,de
        pop bc
        inc b
        ld a,b
        cp 7
        jr nz,.hc
        ld a,(hpanel)
        inc a
        cp 3
        jr nz,.hp
        ; the cars on the podium in their colours
        ld b,0
.rc:    push bc
        ld a,b
        ld hl,rplace
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld e,(hl)               ; car
        ld a,b
        add a,a
        add a,a
        add a,e
        add a,a
        ld hl,rmaps
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,d
        or e
        jr z,1F
        ld a,b
        add a,a
        ld hl,rspans
        add a,l
        ld l,a
        jr nc,2F
        inc h
2:      ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        call recolour
1:      pop bc
        inc b
        ld a,b
        cp 3
        jr nz,.rc
        ; times and points
        ld iy,rpts
        ld ix,rplaces
        ld b,NCARS
.dn:    push bc
        ld l,(iy+0)             ; place points
        ld h,(iy+1)
        ld b,(ix+1)
        ld c,(ix+0)
        call drawnum
        ld l,(iy+4)
        ld h,(iy+5)
        ld b,(ix+1)
        ld c,(ix+2)
        call drawnum
        ld l,(iy+8)
        ld h,(iy+9)
        ld b,(ix+1)
        ld c,(ix+3)
        call drawnum
        ld l,(iy+2)
        ld h,(iy+3)
        ld b,(ix+4)
        ld c,(ix+2)
        call drawtime
        ld l,(iy+6)
        ld h,(iy+7)
        ld b,(ix+4)
        ld c,(ix+3)
        call drawtime
        ld de,10
        add iy,de
        ld de,5
        add ix,de
        pop bc
        djnz .dn
        ; show it
        ld a,MODE4|RESPAGE
        out (VMPR),a
        ld a,RESPAGE
        call setpalp
        ld hl,mechfull          ; the mechanic, first frame
        ld de,MECHADDR
        ld b,32
1:      push bc
        push de
        ld bc,MECHW
        ldir
        pop de
        ex de,hl
        ld bc,128
        add hl,bc
        ex de,hl
        pop bc
        djnz 1B
        call flaginit           ; the crowd's flags
        ld hl,sfxcrowd          ; and their cheer, as the screen comes up
        di
        call sfxstart
        ei
        xor a
        ld (mkframe),a
        ld (mkloop),a
        ld a,(mechrate)         ; (frame 1 held a while)
        ld (mktick),a
        ld bc,0                 ; (it ends when the mechanic's done twice)
        call waitkey
        call survivors
        jp blackpal

; who carries on: the players placed ahead of every computer car - and a
; player right behind the first computer car home, if within a second of it
survivors:
        ld hl,rplace
        ld c,0
        ld b,NCARS
1:      ld a,(hl)               ; car in this place
        cp 3
        jr nc,2F                ; (the grey car: always the computer)
        push bc
        ld b,a
        inc b
        ld a,0x80
3:      rlca
        djnz 3B                 ; its bit
        pop bc
        ld e,a
        ld a,(humans)
        and e
        jr z,2F                 ; a computer car: no one behind it goes on
        ld a,c
        or e
        ld c,a
        inc hl
        djnz 1B
2:      ld a,b                  ; a place after this computer car?
        cp 2
        jr c,.fin
        push bc
        push hl
        ld a,(hl)               ; the computer car: home, and when
        call carix
        ld a,(ix+C_ORDER)
        or a
        jr z,.no
        ld e,(ix+C_LAST)
        ld d,(ix+C_LAST+1)
        ld (sqtime),de
        pop hl
        push hl
        inc hl
        ld a,(hl)               ; the car behind it: a player's?
        cp 3
        jr nc,.no
        ld (sqcar),a
        ld b,a
        inc b
        ld a,0x80
3:      rlca
        djnz 3B
        ld (sqbit),a
        ld e,a
        ld a,(humans)
        and e
        jr z,.no
        ld a,(sqcar)            ; home within 75 frames (1.5 seconds)?
        call carix
        ld a,(ix+C_ORDER)
        or a
        jr z,.no
        ld l,(ix+C_LAST)
        ld h,(ix+C_LAST+1)
        ld de,(sqtime)
        or a
        sbc hl,de
        ld de,76
        or a
        sbc hl,de
        jr nc,.no
        pop hl
        pop bc
        ld a,(sqbit)            ; (then it carries on too)
        or c
        ld c,a
        jr .fin
.no:    pop hl
        pop bc
.fin:   ld a,c
        ld (humans),a
        ld (rdmask),a
        ret
sqtime: dw 0
sqcar:  db 0
sqbit:  db 0

; the crowd's flags: keep what's under each, then draw them
FLAGRATE equ 5
flaginit:
        ld a,FLAGRATE
        ld (fltick),a
        ld hl,flphase           ; (each starts somewhere else in its wave)
        ld de,flph
        ld bc,FLAGN
        ldir
        xor a
1:      push af
        call flbuf              ; HL = its save area, DE = screen
        ex de,hl
        ld b,FLH
2:      push bc
        push hl
        ld bc,FLW
        ldir
        pop hl
        ld bc,128
        add hl,bc
        pop bc
        djnz 2B
        pop af
        push af
        call fldraw
        pop af
        inc a
        cp FLAGN
        jr nz,1B
        ret

; once a frame: the flags' next frames when due
flagstep:
        ld hl,fltick
        dec (hl)
        ret nz
        ld (hl),FLAGRATE
        xor a
1:      push af
        ld e,a
        ld d,0
        ld hl,flph
        add hl,de
        ld a,(hl)
        inc a
        cp 10
        jr c,2F
        xor a
2:      ld (hl),a
        pop af
        push af
        call fldraw
        pop af
        inc a
        cp FLAGN
        jr nz,1B
        ret

; flag A: HL = where what's under it is kept, DE = its box on the screen,
; and its x, top row in flx, fly
flbuf:  ld (flp),a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld hl,flpos
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)
        ld (flx),a
        inc hl
        ld a,(hl)
        ld (fly),a
        ld a,(flp)
        ld hl,flsave
        ld bc,FLW*FLH
        or a
        ret z
1:      add hl,bc
        dec a
        jr nz,1B
        ret

; flag A: put back what's under it, then draw its current frame
fldraw: call flbuf
        ld b,FLH
1:      push bc
        push de
        ld bc,FLW
        ldir
        pop de
        ex de,hl
        ld bc,128
        add hl,bc
        ex de,hl
        pop bc
        djnz 1B
        ld a,(flp)
        ld e,a
        ld d,0
        ld hl,flph
        add hl,de
        ld a,(hl)
        add a,a
        ld e,a
        ld hl,flfr
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld b,(hl)               ; pixels: x, y (in the cell), colour
        inc hl
2:      push bc
        ld a,(flx)
        add a,(hl)
        inc hl
        ld c,a
        ld a,(fly)
        add a,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        ld h,a                  ; 8000 + y * 128 + x / 2
        ld l,0
        srl h
        rr l
        ld a,c
        srl a
        add a,l
        ld l,a
        set 7,h
        bit 0,c
        jr nz,3F
        ld a,d                  ; (left pixel of the byte)
        rlca
        rlca
        rlca
        rlca
        ld d,a
        ld a,(hl)
        and 0x0f
        jr 4F
3:      ld a,(hl)
        and 0xf0
4:      or d
        ld (hl),a
        pop hl
        pop bc
        djnz 2B
        ret

fltick: db 0
flp:    db 0
flx:    db 0
fly:    db 0
flph:   ds FLAGN
flsave: ds FLAGN*FLW*FLH
        include "flags.inc"

; once a frame on the results screen: the mechanic's next frame when due
MECHRATE equ 12
mechstep:
        or a                    ; (no carry: not finished)
        ld hl,mktick
        dec (hl)
        ret nz
        ld a,(mkframe)
        inc a
        cp MECHN
        jr c,1F
        ld a,(mkloop)           ; back to frame 1: twice through, done
        inc a
        ld (mkloop),a
        cp 2
        scf
        ret z
        xor a
1:      ld (mkframe),a
        push hl
        ld hl,mechrate          ; how long this picture stays up
        ld e,a
        ld d,0
        add hl,de
        ld e,(hl)
        pop hl
        ld (hl),e
        add a,a
        ld e,a
        ld d,0
        ld hl,mechdel
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
.run:   ld e,(hl)               ; (screen address, count, bytes)
        inc hl
        ld d,(hl)
        inc hl
        ld a,d
        or a
        ret z
        ld c,(hl)
        inc hl
        ld b,0
        ldir
        jr .run
mkframe: db 0
mktick:  db 0
mkloop:  db 0

; wait BC frames, or until a key is pressed (once all keys are up)
waitkey:
        ld a,1
        ld (wkheld),a
.w:     ld hl,vbl
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        push bc
        call flagstep
        call mechstep
        pop bc
        ret c                   ; (the mechanic's finished)
        call anykey
        jr nz,.down
        xor a
        ld (wkheld),a
        jr .n
.down:  ld a,(wkheld)
        or a
        ret z                   ; a fresh press
.n:     dec bc
        ld a,b
        or c
        jr nz,.w
        ret

; HL += onto the race total
addtot: ld de,(rtotal)
        add hl,de
        ld (rtotal),hl
        ret

; HL = HL / C (C 1-4), HL < 32768 * C
div8:   ld b,16
        xor a
1:      add hl,hl
        rla
        cp c
        jr c,2F
        sub c
        inc l
2:      djnz 1B
        ret

; HL frames -> tenths of a second (/5), at most 999
tenths: ld c,5
        call div8
        ld de,1000
        or a
        sbc hl,de
        add hl,de
        ret c
        ld hl,999
        ret

; points for a lap of HL tenths: (par - HL) * 5, or none
lappts: ex de,hl
        ld a,(track)
        add a,a
        ld hl,partab
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        or a
        sbc hl,de
        jr nc,1F
        ld hl,0
        ret
1:      ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        ret

; HL as a number, right-hand pixel B (even), row C
drawnum:
        ld a,h
        and l
        inc a
        ret z                   ; (FFFF: nothing)
        call digits5
        ld a,b
        sub 4
        srl a
        ld b,a                  ; B = column of the units
        ld hl,rdigs+4
        ld e,5
1:      ld a,(hl)
        cp 10
        ret nc                  ; (leading blanks)
        push hl
        push de
        push bc
        call drawdig
        pop bc
        pop de
        pop hl
        dec hl
        dec b
        dec b
        dec b
        dec e
        jr nz,1B
        ret

; HL tenths as 'T.T' / 'TT.T', right-hand pixel B, row C
drawtime:
        ld a,h
        and l
        inc a
        ret z
        call digits5
        ld a,(rdigs+3)          ; (always a units digit)
        cp 10
        jr c,1F
        xor a
        ld (rdigs+3),a
1:      ld a,b
        sub 4
        srl a
        ld b,a
        ld a,(rdigs+4)          ; tenths
        push bc
        call drawdig
        pop bc
        dec b
        dec b
        push bc
        ld hl,RDOT
        call mdraw
        pop bc
        dec b
        dec b
        dec b
        ld a,(rdigs+3)
        push bc
        call drawdig
        pop bc
        dec b
        dec b
        dec b
        ld a,(rdigs+2)
        cp 10
        ret nc
        ; fall into drawdig

; digit A at column B, row C
drawdig:
        ld hl,RDIG
        ld de,RDIGSZ
        or a
        jr z,2F
1:      add hl,de
        dec a
        jr nz,1B
2:      jp mdraw

; HL -> rdigs: five digits, leading zeros as 10 (units always shown)
digits5:
        push bc
        ld de,rdigs
        ld a,1
        ld (hlead),a
        ld bc,-10000
        call hudvals.dig
        ld bc,-1000
        call hudvals.dig
        ld bc,-100
        call hudvals.dig
        ld bc,-10
        call hudvals.dig
        ld a,l
        ld (de),a
        pop bc
        ret

placepts: dw 1000,500,250,0
; per track: a lap in this many tenths of a second earns nothing
partab:  dw PAR1,PAR2,PAR3,PAR4,PAR5,PAR6,PAR7,PAR8

rkey:    ds NCARS
rplace:  ds NCARS
rcar:    db 0
rplc:    db 0
rtotal:  dw 0
rdigs:   ds 5
rpts:    ds 10*NCARS
wkheld:  db 0

; ---------------------------------------------------------------------------
; Upgrades: each player with 3 or more spanners picks an upgrade (3 spanners
; each) for as long as they can afford one. Steer left/right to turn the
; wheel, fire/accelerate to choose; after 10 seconds the item it points at is
; taken.
; ---------------------------------------------------------------------------
UPCOST   equ 3
SCOREUP  equ 1000       ; 'increase score'
UPSECS   equ 10

upgshop:
        xor a
.pl:    ld (ucar),a
        ld b,a                  ; only players shop
        inc b
        ld a,0x80
1:      rlca
        djnz 1B
        ld (rdmask),a           ; (their keys only)
        ld hl,humans
        and (hl)
        jr z,.next
        ld a,1                  ; (the first screen fades in from black)
        ld (ufirst),a
        call uspan              ; enough spanners?
        ld a,(hl)
        cp UPCOST
        jr c,.next
        call upgscreen          ; (the screen, then a choice)
        jr c,.next              ; (out of time: on to the next player)
.again: call uspan              ; more to spend: same screen, brought up
        ld a,(hl)               ; to date
        cp UPCOST
        jr c,.next
        call urefresh
        call uplay
        jr nc,.again
        jr .next
.next:  ld a,(ucar)
        inc a
        cp 3
        jr c,.pl
        ret

; the status bar's digits (the race's own glyphs, from the track page)
uhud:
        xor a
.hp:    ld (hpanel),a
        call hudvals
        ld a,(hpanel)
        ld c,a
        add a,a
        add a,a
        add a,a
        sub c
        ld l,a
        ld h,0
        ld e,l
        ld d,h
        add hl,hl
        add hl,de
        add hl,hl
        ld de,hudcells
        add hl,de
        push hl
        pop ix
        ld b,0
.hc:    push bc
        ld a,b
        ld hl,hwant
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)
        push af
        call .rest              ; (picture back under it first)
        pop af
        cp 10
        jr nc,.hx
        ld e,a
        ld a,b
        cp 5
        jr nz,.hb
        ld hl,SMALLG
        ld bc,SMALLSZ
        jr .hg
.hb:    ld hl,BIGG
        ld bc,BIGSET
        ld a,(hpanel)
        or a
        jr z,2F
1:      add hl,bc
        dec a
        jr nz,1B
2:      ld bc,BIGSZ
.hg:    ld a,e
        or a
        jr z,2F
1:      add hl,bc
        dec a
        jr nz,1B
2:      ld b,(ix+0)             ; (one pixel left and one down of the
        dec b                   ;  race's status bar)
        ld c,(ix+1)
        inc c
        call bgglyph
        jr .hx
.hn:    call .rest              ; (blank)
.hx:    ld de,6
        add ix,de
        pop bc
        inc b
        ld a,b
        cp 7
        jr nz,.hc
        ld a,(hpanel)
        inc a
        cp 3
        jr nz,.hp
        ret
; when (urest): put the picture back under cell IX (from the untouched copy)
.rest:  ld a,(urest)
        or a
        ret z
        push bc
        ld a,UPGSRC
        out (HMPR),a
        call cellrect
        inc a                   ; (moved: one down, a byte wider to the left)
        dec c
        inc b
        push af
        push bc
        push de
        ld hl,buf2k
        call grabrect
        ld a,UPGPAGE
        out (HMPR),a
        pop de
        pop bc
        pop af
        ld hl,buf2k
        call blitrect
        pop bc
        ret

; after a purchase: status bar and countdown brought up to date, and the
; wheel moved on if its item can't go any higher
urefresh:
        call urhud
        ld a,(upos)
        call uitem
        call ucan
        ret nz
        call ulow
        call unext
        jp uhigh

; the top bar redrawn, old digits cleared first - just after the frame
; interrupt, so it's done before the picture's top is shown (no flicker)
urhud:  ld a,1
        ld (urest),a
        ld hl,vbl
        ld (hl),0
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        jp uhud

; HL -> spanner count of (ucar)
uspan:  ld a,(ucar)
        ld e,a
        add a,a
        add a,e
        add a,2
        ld e,a
        ld d,0
        ld hl,pstat
        add hl,de
        ret

; HL -> upgrade level of item A for (ucar) (A = 0-2)
ulevel: ld e,a
        ld a,(ucar)
        ld d,a
        add a,a
        add a,d
        add a,e
        ld e,a
        ld d,0
        ld hl,upgrades
        add hl,de
        ret

upgscreen:
        ld a,(ufirst)           ; (later ones are redrawn in place)
        or a
        call nz,blackpal
        xor a
        ld (ufirst),a
        ld hl,24592
        ld (pccount),hl
        ld a,UPGSRC
        ld hl,0
        ld c,UPGPAGE
        ld de,0
        call pcset
        ld a,UPGPAGE
        out (HMPR),a
        xor a                   ; status bar digits
        ld (urest),a
        call uhud
        ; whose turn
        ld a,(ucar)
        ld e,a
        ld d,0
        ld hl,ucols
        add hl,de
        ld b,(hl)
        sla e
        ld hl,unames
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld c,UNAMEROW
        call mdraw
        ; the levels reached
        xor a
.lv:    push af
        call ulevel
        ld b,(hl)               ; level 0-5
        pop af
        push af
        ld c,a                  ; ulevs + (item*5)*2
        add a,a
        add a,a
        add a,c
        add a,a
        ld hl,ulevs
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,b
        or a
        jr z,.lvn
.ld:    push bc
        push hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        ld de,mlight
        call recolour
        pop hl
        inc hl
        inc hl
        pop bc
        djnz .ld
.lvn:   pop af
        inc a
        cp 3
        jr nz,.lv
        ; what's under the wheel and the countdown
        ld a,UWROW
        ld c,UWCOL
        ld b,UWW
        ld e,UWH
        ld hl,UWSAVE
        call grabrect
        ld a,UCROW
        ld c,UCCOL
        ld b,10
        ld e,11
        ld hl,UCSAVE
        call grabrect
        ; start on the first item that can still go up
        ld a,3
        ld (upos),a
        call unext
        call uhigh
        call usettime
        ld a,MODE4|UPGPAGE
        out (VMPR),a
        ld a,UPGPAGE
        call setpalp
        ld a,UPGPAGE
        out (HMPR),a
        ; fall into uplay

; choosing (the screen's up): returns once something's bought (no carry),
; or carry if the time ran out first
uplay:  call usettime
        jr .go

usettime:
        call uspan              ; 10 seconds, 5 more for every 3 spanners
        ld a,(hl)               ; over the first 3
        ld c,UPSECS
1:      sub UPCOST
        jr c,2F
        cp UPCOST
        jr c,2F
        ld b,a
        ld a,c
        add a,5
        ld c,a
        ld a,b
        jr 1B
2:      ld a,c
        cp 99
        jr c,3F
        ld a,99
3:      ld (usecs),a
        jp ucount
uplay.go:
        ld a,0xff               ; (keys must be let go first)
        ld (ukeys),a
        ld a,50
        ld (utick),a
.loop:  ld hl,vbl
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        ld hl,utick             ; the countdown
        dec (hl)
        jr nz,.keys
        ld (hl),50
        ld hl,usecs
        dec (hl)
        jr z,.out               ; time's up: nothing bought, this player's done
        call ucount
.keys:  call rdkeys
        ld b,a
        ld a,(ukeys)
        cpl
        and b                   ; newly pressed
        ld c,a
        ld a,b
        ld (ukeys),a
        bit 2,c
        jr nz,.take
        bit 0,c                 ; left: anticlockwise
        jr z,1F
        call ulow
        call uprev
        call uhigh
1:      bit 1,c                 ; right: clockwise
        jr z,.loop
        call ulow
        call unext
        call uhigh
        jr .loop
.out:   scf                     ; (the count already shows 0)
        ret
.take:  call uspan
        ld a,(hl)
        sub UPCOST
        ld (hl),a
        ld a,(upos)
        call uitem
        cp 3
        jr z,.score
        push af
        call ulevel
        inc (hl)
        ld b,(hl)               ; light the new level's digit
        pop af
        ld c,a                  ; ulevs + (item*5 + level-1)*2
        add a,a
        add a,a
        add a,c
        add a,b
        dec a
        add a,a
        ld hl,ulevs
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        ld de,mlight
        call recolour
        jr .tune
.score: call uscore
.tune:  call urhud              ; (spanners left, and the score, at once)
        ld hl,sfxpick            ; a short 'ding-ding', the music carries on
        di
        call sfxstart
        ei
        ld b,40                 ; a moment to see it (or a fresh key)
        ld a,0xff
        ld (ukeys),a
1:      ld hl,vbl
2:      ld a,(hl)
        or a
        jr z,2B
        ld (hl),0
        push bc
        call rdkeys
        pop bc
        ld c,a
        ld a,(ukeys)
        cpl
        and c
        ld a,c
        ld (ukeys),a
        ret nz
        djnz 1B
        ret

uscore: call uspan              ; score is the 2 bytes before
        dec hl
        dec hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        ld bc,SCOREUP
        add hl,bc
        jr nc,1F
        ld hl,0xffff
1:      ex de,hl
        ld (hl),d
        dec hl
        ld (hl),e
        ret

; wheel position (0-3, clockwise from top left) -> item: A -> A
uitem:  ld hl,uorder
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)
        ret
uorder: db 0,1,3,2              ; traction, top speed, score, acceleration

; can item A still be bought? Z if not
ucan:   cp 3
        jr z,1F
        call ulevel
        ld a,(hl)
        cp 5
        jr nc,2F
1:      or 1                    ; (NZ)
        ret
2:      xor a
        ret

; move the wheel on (clockwise / back) to the next item that can be bought
unext:  ld a,(upos)
        inc a
        and 3
        ld (upos),a
        call uitem
        call ucan
        jr z,unext
        ret
uprev:  ld a,(upos)
        add a,3
        and 3
        ld (upos),a
        call uitem
        call ucan
        jr z,uprev
        ret

; highlight the box the wheel points at, and turn the wheel to it
uhigh:  ld de,mlight
        call ubox
        ; the wheel: put back what was under it, then draw it turned
        ld a,UWROW
        ld c,UWCOL
        ld b,UWW
        ld e,UWH
        ld hl,UWSAVE
        call blitrect
        ld a,(upos)             ; flips: 0 none, 1 across, 2 both, 3 up-down
        ld hl,uflips
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)
        ld (uflip),a
        ld de,0x8000+UWROW*128+UWCOL
        xor a
.r:     ld (urow),a
        push de
        ld b,a                  ; source row: upside down from the bottom
        ld a,(uflip)
        bit 1,a
        jr z,1F
        ld a,UWH-1
        sub b
        ld b,a
1:      ld l,b                  ; HL = UWHEEL+2 + row*40
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld c,l
        ld b,h
        add hl,hl
        add hl,hl
        add hl,bc
        ld bc,UWHEEL+2
        add hl,bc
        ld a,(uflip)
        bit 0,a
        jr nz,.rev
        ld b,UWW
.f:     ld a,(de)
        and (hl)
        inc hl
        or (hl)
        inc hl
        ld (de),a
        inc de
        djnz .f
        jr .nr
.rev:   ld bc,UWW*2-2           ; mirrored: last pair first, nibbles swapped
        add hl,bc
        ld b,UWW
.g:     ld a,(hl)
        rlca
        rlca
        rlca
        rlca
        ld c,a
        ld a,(de)
        and c
        ld c,a
        inc hl
        ld a,(hl)
        rlca
        rlca
        rlca
        rlca
        or c
        ld (de),a
        dec hl
        dec hl
        dec hl
        inc de
        djnz .g
.nr:    pop de
        ex de,hl
        ld bc,128
        add hl,bc
        ex de,hl
        ld a,(urow)
        inc a
        cp UWH
        jr nz,.r
        ret
uflips: db 0,1,3,2              ; TL, TR (mirrored), BR (both), BL (upside down)

; take the highlight off
ulow:   push bc
        ld de,mdark
        call ubox
        pop bc
        ret

; recolour the outline of the box at wheel position (upos) with map DE
ubox:   push de
        ld a,(upos)
        call uitem              ; item = box number (TL, TR, BL, BR)
        add a,a
        ld hl,uboxes
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        pop de
        jp recolour

; the countdown digit
ucount: ld a,UCROW
        ld c,UCCOL
        ld b,10
        ld e,11
        ld hl,UCSAVE
        call blitrect
        ld a,(usecs)
        dec a
        ld c,0                  ; C = tens
1:      cp 10
        jr c,2F
        sub 10
        inc c
        jr 1B
2:      ld e,a
        ld a,c
        or a
        ld b,UCCOL+3            ; (one digit: in the middle)
        jr z,3F
        push de
        ld b,UCCOL
        call .dig
        pop de
        ld b,UCCOL+5
3:      ld a,e
.dig:   push bc
        ld hl,BIGG+2*BIGSET     ; digit A in yellow at column B
        ld de,BIGSZ
        or a
        jr z,2F
1:      add hl,de
        dec a
        jr nz,1B
2:      pop bc
        ld c,UCROW
        ; fall into bgglyph

; draw glyph HL (in the track page's spare top) at column B, row C here
bgglyph:
        push bc
        ld a,BGPAGE
        out (HMPR),a
        ld de,buf2k+256
        ld bc,BIGSZ
        ldir
        ld a,UPGPAGE
        out (HMPR),a
        ld hl,buf2k+256
        call gshr
        pop bc
        jp mdraw

; HL -> glyph (width, rows, mask/ink pairs): a copy one pixel further right
; (a byte wider) in buf2k; HL = buf2k
gshr:   ld de,buf2k
        ld a,(hl)
        ld c,a
        inc a
        ld (de),a
        inc hl
        inc de
        ld b,(hl)
        ld a,b
        ld (de),a
        inc hl
        inc de
.row:   push bc
        ld a,0xf0               ; (nothing comes in from the left)
        ld (gsm),a
        xor a
        ld (gsd),a
        ld b,c
.byte:  ld a,(hl)               ; mask: this byte's left pixel goes right,
        rlca                    ;  its right one on to the next byte
        rlca
        rlca
        rlca
        push af
        and 0x0f
        push hl
        ld hl,gsm
        or (hl)
        pop hl
        ld (de),a
        inc de
        pop af
        and 0xf0
        ld (gsm),a
        inc hl
        ld a,(hl)               ; ink, the same
        rlca
        rlca
        rlca
        rlca
        push af
        and 0x0f
        push hl
        ld hl,gsd
        or (hl)
        pop hl
        ld (de),a
        inc de
        pop af
        and 0xf0
        ld (gsd),a
        inc hl
        djnz .byte
        ld a,(gsm)              ; the last right-hand pixel
        or 0x0f
        ld (de),a
        inc de
        ld a,(gsd)
        ld (de),a
        inc de
        pop bc
        djnz .row
        ld hl,buf2k
        ret
gsm:    db 0
gsd:    db 0

; colour maps for recolour: the outline white <-> yellow (no exceptions)
mlight: db 0,1,15,3,4,5,6,7,8,9,10,11,12,13,14,15,0
mdark:  db 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,2,0

ucar:    db 0
upos:    db 0
usecs:   db 0
ufirst:  db 0
urest:   db 0
utick:   db 0
ukeys:   db 0
uflip:   db 0
urow:    db 0
        include "upnames.inc"
        include "mech.inc"
