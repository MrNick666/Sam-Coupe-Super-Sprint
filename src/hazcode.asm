; ---------------------------------------------------------------------------
; Hazards: oil and mud patches that pop up on the road, and the tornado.
; (Rising posts are handled as gates.)
; ---------------------------------------------------------------------------
NSLOTS   equ 10         ; slots 0-3 oil/mud/water (npatch of them), 4 the pickup, 5-9 cones
PKSLOT   equ 4
CNSLOT   equ 5
MAXCONES equ 5
PS_ON    equ 0          ; slot in use
PS_TIME  equ 1          ; ticks (every other frame) until it appears / goes
PS_TYPE  equ 2          ; 0 oil, 1 mud, 2 spanner, 3 100 points, 4 150 points, 5/6 cone,
                        ; 7 water
PS_X     equ 3          ; top-left pixel (even)
PS_Y     equ 4
PS_D0    equ 5          ; screen 0 / 1 needs: 1 patch drawn, 2 patch removed
PS_D1    equ 6
PS_W     equ 7          ; size (bytes, rows)
PS_H     equ 8
PS_SV    equ 9          ; where the picture under it is kept (2 bytes)
PS_OX    equ 11         ; cone: where it was before being knocked
PS_OY    equ 12
PSIZE    equ 13

TWFIRST  equ 4          ; tornado from track 5 on
TWSPEED  equ 0x50       ; tornado speed (1/256 px per frame, each axis)
TWORG    equ 0xe100     ; compiled tornado code in each screen page
TWDTAB   equ TWORG      ; draw routine per frame
TWETAB   equ TWORG+6    ; erase routine per frame
        include "twloc.inc"

; ---------------------------------------------------------------------------
; xorshift random number: A (and HL) = next
rand:   ld hl,(seed)
        ld a,h
        rra
        ld a,l
        rra
        xor h
        ld h,a
        ld a,l
        rra
        ld a,h
        rra
        xor l
        ld l,a
        xor h
        ld h,a
        ld (seed),hl
        ret

; A = random number below C (C > 0)
randbelow:
        call rand
        and 127
1:      cp c
        ret c
        sub c
        jr 1B

; ---------------------------------------------------------------------------
hazinit:
        xor a
        ld (spanct),a
        ld a,r
        ld hl,seed
        xor (hl)
        ld (hl),a
        ; spawn spots for this track
        ld a,(track)
        add a,a
        ld l,a
        ld h,0
        ld de,spottab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(hl)
        ld (nspots),a
        inc hl
        ld (spotlist),hl
        ; oil and mud: put down at the start, there for the whole race
        ld hl,pslots
        ld de,pslots+1
        ld bc,PSIZE*NSLOTS-1
        ld (hl),0
        ldir
        call hzlevel            ; how many patches, this time round
        ld (npatch),a
        or a
        jr z,.nopatch
        ld ix,pslots
        ld hl,PSAVEB
        ld b,a
.s:     push bc
        push hl
        ld a,(npatch)           ; oil, mud, water, oil...
        sub b
        ld e,a
        ld d,0
        ld hl,hztypes
        add hl,de
        ld a,(hl)
        pop hl
        push hl
        ld (ix+PS_TYPE),a
        ld b,24                 ; a few tries at a free spot
.try:   pop hl                  ; HL = this slot's save area
        push hl
        push bc
        call spawn
        pop bc
        ld a,(ix+PS_ON)
        or a
        jr nz,.ok
        djnz .try
.ok:    ld (ix+PS_D0),0         ; (the screens get the picture copied)
        ld (ix+PS_D1),0
        pop hl
        ld de,PSAVE
        add hl,de
        ld de,PSIZE
        add ix,de
        pop bc
        djnz .s
.nopatch:
        call hzlevel            ; (C: the tracks with cones, a bit each)
        ld a,(track)
        inc a
        ld b,a
1:      rr c
        djnz 1B
        sbc a,a                 ; (0xff: cones on this track this time round)
        ld (cnon),a
        ld a,(track)            ; the cones
        add a,a
        ld l,a
        ld h,0
        ld de,conetab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(hl)
        inc hl
        ld c,a
        ld a,(cnon)             ; (none, not yet)
        and c
        ld c,a
        add a,CNSLOT
        ld (nslots),a           ; slots in use on this track
        ld a,c
        or a
        jr z,.nocone
        ld b,a
        ld ix,pslots+CNSLOT*PSIZE
        ld de,PSAVEB+CNSLOT*PSAVE
.cn:    push bc
        ld a,(hl)
        ld (ix+PS_TYPE),a
        inc hl
        ld a,(hl)
        ld (ix+PS_X),a
        inc hl
        ld a,(hl)
        ld (ix+PS_Y),a
        inc hl
        ld (ix+PS_SV),e
        ld (ix+PS_SV+1),d
        push hl
        push de
        ld (ix+PS_ON),1
        call place
        ld (ix+PS_D0),0
        ld (ix+PS_D1),0
        pop hl
        ld de,PSAVE
        add hl,de
        ex de,hl
        pop hl
        ld bc,PSIZE
        add ix,bc
        pop bc
        djnz .cn
.nocone:
        ld c,100                ; first pickup after a few seconds
        call randbelow
        add a,50
        ld (pslots+PKSLOT*PSIZE+PS_TIME),a
        ; the tornado
        xor a
        ld (twon),a
        ld (twv0),a
        ld (twv1),a
        call hzlevel            ; (B: tornado tracks, a bit each)
        ld a,(track)
        inc a
1:      rr b
        dec a
        jr nz,1B
        ret nc
        ld a,1
        ld (twon),a
        call twtarget
        ld a,(twtx)             ; start at a random point of the track
        sub 7
        ld (twx+1),a
        ld a,(twty)
        sub 7
        ld (twy+1),a
        jp twtarget

; obstacles by time round the tracks: A = oil/mud/water patches on this
; track, B = the tracks with the tornado, C = the tracks with cones (a bit
; each, bit 0 track 1)
hzlevel:
        ld a,(gloop)
        cp 3
        jr c,1F
        ld a,3
1:      ld e,a
        add a,a
        add a,a
        add a,e
        add a,a                 ; 10 bytes per time round
        ld e,a
        ld d,0
        ld hl,hztab
        add hl,de
        ld b,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld a,(track)
        ld e,a
        add hl,de
        ld a,(hl)
        ret
;               tornado     cones       patches on tracks 1-8
hztab:  db 0b01000000,  0b00000000, 0,0,0,1,1,1,1,1     ; first time: tornado on 7, a patch from 4
        db 0b11000000,  0b11110000, 1,1,1,2,2,2,2,2     ; second time: something on every track
        db 0b11100000,  0b11111100, 2,2,2,2,3,3,3,3
        db 0b11110000,  0b11111111, 2,3,3,3,4,4,4,4     ; and from then on
cnon:   db 0

; HL -> main route of this track (count, then x,y pairs)
mainroute:
        ld a,(track)
        add a,a
        ld l,a
        ld h,0
        ld de,wptab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ret

; pick a new place for the tornado to head for: a random route point
twtarget:
        ifdef TWTEST
        ld a,(twtst)            ; (test: back and forth over the lower wall)
        xor 1
        ld (twtst),a
        ld a,60
        jr z,1F
        ld a,180
1:      ld (twtx),a
        ld a,139
        ld (twty),a
        ld a,250
        ld (twtime),a
        ret
twtst:  db 0
        endif
        call mainroute
        ld c,(hl)
        inc hl
        push hl
        call randbelow
        pop hl
        add a,a
        ld e,a
        ld d,0
        add hl,de
        ld a,(hl)
        ld bc,14*256+236
        call clamp
        ld (twtx),a
        inc hl
        ld a,(hl)
        ld bc,16*256+172
        call clamp
        ld (twty),a
        ld a,250                ; give up and choose again after 5s
        ld (twtime),a
        ret

; ---------------------------------------------------------------------------
; try to put a patch in slot IX (save area HL)
spawn:  ld (ix+PS_SV),l
        ld (ix+PS_SV+1),h
        ld a,1
        ld (ix+PS_TIME),a       ; if it doesn't work out, try again soon
        ld a,(nspots)
        ld c,a
        call randbelow
        add a,a
        ld e,a
        ld d,0
        ld hl,(spotlist)
        add hl,de
        ld b,(hl)               ; B,C = top-left
        inc hl
        ld c,(hl)
        ; not where another patch is
        ld iy,pslots
        ld e,NSLOTS
.o:     ld a,(iy+PS_ON)
        or a
        jr z,.on
        ld a,(iy+PS_X)
        cp b
        jr nz,.on
        ld a,(iy+PS_Y)
        cp c
        ret z
.on:    push de
        ld de,PSIZE
        add iy,de
        pop de
        dec e
        jr nz,.o
        ; not right under a car
        push ix
        ld ix,cars
        ld e,NCARS
.c:     ld a,(ix+C_X+1)
        sub b
        sub 4
        call absa
        cp 24
        jr nc,.cok
        ld a,(ix+C_Y+1)
        sub c
        sub 4
        call absa
        cp 24
        jr nc,.cok
        pop ix
        ret
.cok:   push de
        ld de,CARSIZE
        add ix,de
        pop de
        dec e
        jr nz,.c
        pop ix
        ; here it goes
        ld (ix+PS_X),b
        ld (ix+PS_Y),c
        ld (ix+PS_ON),1
; slot IX into the picture at its place (saving what's there); screens follow
place:  ld (ix+PS_D0),1
        ld (ix+PS_D1),1
        ld a,BGPAGE             ; keep what was there, then into the picture
        out (HMPR),a
        call prect
        ld (ix+PS_W),b
        ld (ix+PS_H),e
        ld l,(ix+PS_SV)
        ld h,(ix+PS_SV+1)
        call grabrect
        call prect              ; HL = sprite
        ld b,c
        ld c,(ix+PS_Y)
        jp mdraw

; slot IX's patch goes: the picture back (screens follow)
unpatch:
        ld (ix+PS_ON),0
        ld (ix+PS_D0),2
        ld (ix+PS_D1),2
        ld a,BGPAGE
        out (HMPR),a
        call prect
        ld l,(ix+PS_SV)
        ld h,(ix+PS_SV+1)
        jp blitrect

; slot IX's patch (picture page in): A = row, C = byte column, B = width,
; E = rows, HL = its sprite
prect:  ld a,(ix+PS_TYPE)
        add a,a
        ld l,a
        ld h,0
        ld de,sprtab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld b,(hl)
        inc hl
        ld e,(hl)
        dec hl
        ld a,(ix+PS_X)
        srl a
        ld c,a
        ld a,(ix+PS_Y)
        ret

; once a frame: a spanner or a bonus comes and goes
pickupdate:
        ld a,(nspots)
        or a
        ret z
        ld a,(ticks)
        and 1
        ret nz
        ld ix,pslots+PKSLOT*PSIZE
        ld a,(ix+PS_TIME)
        or a
        jr z,.due
        dec (ix+PS_TIME)
        ret
.due:   ld a,(ix+PS_ON)
        or a
        ret nz                  ; (it stays until it's picked up)
        call rand               ; mostly spanners, some 100s and 150s
        ld b,2
        cp 150
        jr c,1F
        inc b
        cp 215
        jr c,1F
        inc b
1:      ld a,b                  ; no more than MAXSPAN spanners a race
        cp 2
        jr nz,1F
        ld a,(spanct)
        cp MAXSPAN
        jr c,1F
        inc b                   ; (a 100 instead)
1:      ld (ix+PS_TYPE),b
        ld hl,PSAVEB+PKSLOT*PSAVE
        call spawn
        ld a,(ix+PS_ON)
        or a
        ret z
        ld a,(ix+PS_TYPE)
        cp 2
        ret nz
        ld hl,spanct
        inc (hl)
        ret
.gone:  call unpatch
pkwait: ld c,100                ; next one in 3-7 seconds
        call randbelow
        add a,75
        ld (ix+PS_TIME),a
        ret

; after erasing: patches that came or went, copied from the picture
patchscreens:
        ld ix,pslots
        ld a,(nslots)
        ld b,a
.s:     push bc
        ld a,(backpage)
        cp SCR0
        jr nz,1F
        ld a,(ix+PS_D0)
        ld (ix+PS_D0),0
        jr 2F
1:      ld a,(ix+PS_D1)
        ld (ix+PS_D1),0
2:      or a
        jr z,.nx
        ld c,(ix+PS_X)
        srl c
        ld b,(ix+PS_W)
        ld e,(ix+PS_H)
        ld a,(ix+PS_Y)
        call bgcopy
.nx:    ld de,PSIZE
        add ix,de
        pop bc
        djnz .s
        ret


; ---------------------------------------------------------------------------
; the tornado drifts towards a random point of the track, through anything
twupdate:
        ld a,(twon)
        or a
        ret z
        ld a,(ticks)
        and 3
        jr nz,1F
        ld a,(twanim)
        inc a
        cp 3
        jr c,2F
        xor a
2:      ld (twanim),a
1:      ld hl,twtime
        dec (hl)
        jr z,.new
        ld a,(twx+1)
        add a,7
        ld b,a
        ld a,(twtx)
        ld hl,(twx)
        call twstep
        ld (twx),hl
        ld a,h
        ld bc,4*256+238
        call clamp
        ld (twx+1),a
        ld a,(twy+1)
        add a,7
        ld b,a
        ld a,(twty)
        ld hl,(twy)
        call twstep
        ld (twy),hl
        ld a,h
        ld bc,8*256+170
        call clamp
        ld (twy+1),a
        ld a,(twx+1)            ; there yet?
        add a,7
        ld b,a
        ld a,(twtx)
        sub b
        call absa
        cp 3
        ret nc
        ld a,(twy+1)
        add a,7
        ld b,a
        ld a,(twty)
        sub b
        call absa
        cp 3
        ret nc
.new:   jp twtarget

; HL moves a step from centre B towards target A (unsigned)
twstep: cp b
        ret z
        ld de,TWSPEED
        jr nc,1F
        ld de,-TWSPEED
1:      add hl,de
        ret

; A clamped to B..C
clamp:  cp b
        jr nc,1F
        ld a,b
1:      cp c
        ret c
        ld a,c
        ret

; A = |A|
absa:   bit 7,a
        ret z
        neg
        ret

; remove the tornado from the back buffer (compiled code in the screen page)
twerase:
        ld a,(backpage)
        out (HMPR),a
        ld hl,twv0
        cp SCR0
        jr z,1F
        ld hl,twv1
1:      ld a,(hl)
        or a
        ret z
        ld (hl),0
        inc hl
        ld a,(hl)               ; frame
        inc hl
        ld e,(hl)               ; screen address
        inc hl
        ld d,(hl)
        add a,a
        ld l,a
        ld h,high TWETAB
        ld a,l
        add a,low TWETAB
        ld l,a
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld (.call+1),hl
        ld hl,twsave0
        ld a,(backpage)
        cp SCR0
        jr z,.call
        ld hl,twsave1
.call:  jp 0

; draw the tornado into the back buffer, keeping what was under it
twdraw: ld a,(twon)
        or a
        ret z
        ld a,(backpage)
        out (HMPR),a
        ld a,(twy+1)            ; screen address of the top-left
        ld h,a
        ld l,0
        srl h
        rr l
        ld a,(twx+1)
        srl a
        add a,l
        ld l,a
        set 7,h
        ex de,hl
        ld hl,twv0
        ld a,(backpage)
        cp SCR0
        jr z,1F
        ld hl,twv1
1:      ld (hl),1
        inc hl
        ld a,(twanim)
        ld (hl),a
        inc hl
        ld (hl),e
        inc hl
        ld (hl),d
        add a,a
        add a,low TWDTAB
        ld l,a
        ld h,high TWDTAB
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld (.call+1),hl
        ex de,hl                ; HL = screen
        ld de,twsave0
        ld a,(backpage)
        cp SCR0
        jr z,.call
        ld de,twsave1
.call:  jp 0

; copy the compiled tornado into the spare top of both screens (once)

; ---------------------------------------------------------------------------
; copy a B bytes x E rows block at row A, byte column C of the page in C/D to HL
grabrect:
        push hl
        ld h,a
        ld a,e
        ld (mh),a
        ld l,0
        srl h
        rr l
        ld a,c
        add a,l
        ld l,a
        set 7,h                 ; HL = source in the page
        pop de                  ; DE = buffer
.r:     push bc
        push hl
        ld c,b
        ld b,0
        ldir
        pop hl
        ld bc,128
        add hl,bc
        pop bc
        ld a,(mh)
        dec a
        ld (mh),a
        jr nz,.r
        ret

; masked sprite HL (w, h, then keep/ink byte pairs) at byte column B, row C
; of the page in C/D
mdraw:  ld a,(hl)
        ld (mw),a
        inc hl
        ld a,(hl)
        ld (mh),a
        inc hl
        push hl
        ld h,c
        ld l,0
        srl h
        rr l
        ld a,l
        or b
        ld l,a
        set 7,h
        ex de,hl                ; DE = screen
        pop hl
.row:   push de
        ld a,(mw)
        ld b,a
.col:   ld a,(de)
        and (hl)
        inc hl
        or (hl)
        inc hl
        ld (de),a
        inc e
        djnz .col
        pop de
        ex de,hl
        ld bc,128
        add hl,bc
        ex de,hl
        ld a,(mh)
        dec a
        ld (mh),a
        jr nz,.row
        ret

; ---------------------------------------------------------------------------
; the car being processed (cur, record IX) meets a hazard?
hazcheck:
        ld a,(ix+C_HAZT)
        ld (hzbusy),a
        or a
        jr z,1F
        dec (ix+C_HAZT)
        jr .patches
1:      ld a,(twon)
        or a
        jr z,.patches
        ld a,(twx+1)
        add a,7
        ld b,a
        ld a,(posx+1)
        sub b
        call absa
        cp 9
        jr nc,.patches
        ld a,(twy+1)
        add a,7
        ld b,a
        ld a,(posy+1)
        sub b
        call absa
        cp 9
        jr nc,.patches
        ; caught in the tornado: two turns, out of control, momentum gone
        ld (ix+C_SPIN),43
        ld (ix+C_SPINR),12
        ld (ix+C_WIND),1
        ld c,60
        ld b,8
        call gripped
        ld (ix+C_SLIDE),a
        ld (ix+C_HAZT),100
        ret
.patches:
        ld iy,pslots
        ld a,(nslots)
        ld b,a
.p:     ld a,(iy+PS_ON)
        or a
        jp z,.pn
        ld a,(iy+PS_X)          ; centre of it
        add a,(iy+PS_W)
        ld c,a
        ld a,(posx+1)
        sub c
        call absa
        cp 7
        jp nc,.pn
        ld a,(iy+PS_H)
        srl a
        add a,(iy+PS_Y)
        ld c,a
        ld a,(posy+1)
        sub c
        call absa
        cp 7
        jp nc,.pn
        ld a,(iy+PS_TYPE)
        cp 7
        jr z,.water
        cp 5
        jp nc,.cone
        cp 2
        jr nc,.pick
        ld c,a
        ld a,(hzbusy)           ; just hit something: not again yet
        or a
        jp nz,.pn
        ld a,c
        or a
        jr nz,.mud
        ; oil: the grip goes; hit it on the throttle at speed and it spins
        ld (ix+C_HAZT),25
        ld c,50
        ld b,7
        call gripped
        ld (ix+C_SLIDE),a
        ld a,(ix+C_GRIP)
        cp 2                    ; traction level 2 or more: no spin
        ret nc
        ld a,(input)
        bit 2,a
        ret z
        ld a,(speed+1)
        or a
        ret z                   ; slower than 256: just slides
        ld (ix+C_SPIN),32       ; one full turn
        ld (ix+C_SPINR),8
        ret
; water: no control at all while on it (steering or throttle)
.water: ld (ix+C_WET),4
        jr .pn
.mud:   ; mud: slows right down, slides, and no steering for a moment
        ld (ix+C_HAZT),25
        ld hl,(speed)
        srl h
        rr l
        ld (speed),hl
        ld hl,(vx)
        sra h
        rr l
        ld (vx),hl
        ld hl,(vy)
        sra h
        rr l
        ld (vy),hl
        ld c,20
        ld b,3
        call gripped
        ld (ix+C_LOCK),a
        ld c,45
        ld b,6
        call gripped
        ld (ix+C_SLIDE),a
        ret
.pn:    ld de,PSIZE
        add iy,de
        dec b
        jp nz,.p
        ret
; driving over a pickup: the red, blue and yellow cars collect it
.pick:  ld a,(ix+C_INDEX)
        cp 3
        jp nc,.pn
        ld a,(lap)              ; (nothing more once its race is over)
        cp LAPS+1
        jp nc,.pn
        ld a,(ix+C_INDEX)
        ld c,a                  ; pstat + car*3
        add a,a
        add a,c
        ld e,a
        ld d,0
        ld hl,pstat
        add hl,de
        ld a,(iy+PS_TYPE)
        cp 2
        jr nz,.bonus
        inc hl
        inc hl
        inc (hl)                ; a spanner
        jr .took
.bonus: ld de,100
        cp 3
        jr z,1F
        ld de,150
1:      ld a,(hl)
        add a,e
        ld (hl),a
        inc hl
        ld a,(hl)
        adc a,d
        jr nc,1F
        ld a,255                ; (score tops out)
1:      ld (hl),a
.took:  ld a,(ix+C_AI)           ; (a player's: a jingle, when the music's off)
        or a
        ld hl,sfxjing
        ld a,2
        call z,rsfx
        push ix
        push iy
        pop ix
        call unpatch
        call pkwait
        pop ix
        ret
; hitting a cone: it's smashed, and you lose a third of your speed
.cone:  call sfxbash
        ld hl,(speed)
        call third
        ld (speed),hl
        ld hl,(vx)
        call third
        ld (vx),hl
        ld hl,(vy)
        call third
        ld (vy),hl
        ld a,(iy+PS_X)          ; bits of cone where it was
        add a,(iy+PS_W)
        ld b,a
        ld a,(iy+PS_H)
        srl a
        add a,(iy+PS_Y)
        ld c,a
        ld a,4
        call startfx
        push ix
        push iy
        pop ix
        call unpatch
        pop ix
        ret

; HL -= about a third of HL (signed): HL/4 + HL/16 + HL/64
third:  ld d,h
        ld e,l
        ld b,3
1:      sra d
        rr e
        sra d
        rr e
        or a
        sbc hl,de
        djnz 1B
        ret

; A = C - B * traction level (frames of trouble, less with better tyres)
gripped:
        ld a,(ix+C_GRIP)
        or a
        ld a,c
        ret z
        push de
        ld e,(ix+C_GRIP)
1:      sub b
        dec e
        jr nz,1B
        pop de
        ret

; ---------------------------------------------------------------------------
seed:     dw 0x1d2b
nspots:   db 0
npatch:   db 3              ; oil, mud, water patches per race (more on later loops)
hztypes:  db 0,1,7,0          ; (what they are, in order)
spotlist: dw 0
hzbusy:   db 0
nslots:   db CNSLOT
pslots:   ds PSIZE*NSLOTS
pin:      db 0
easesh:   db 3
mw:       db 0
mh:       db 0
twon:     db 0
twx:      dw 0
twy:      dw 0
twtx:     db 0
twty:     db 0
twtime:   db 0
twanim:   db 0
twv0:     db 0,0,0,0        ; drawn in screen 0: flag, frame, address
twv1:     db 0,0,0,0
twsave0:  ds TWSAVE
twsave1:  ds TWSAVE

MAXSPAN equ 2           ; spanners on offer in one race
spanct:  db 0
