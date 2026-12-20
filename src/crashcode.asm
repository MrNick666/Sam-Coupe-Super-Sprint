; ---------------------------------------------------------------------------
; Crashes: a car that hits a wall flat out, or doesn't make a jump, blows up.
; The recovery helicopter then flies in from the side with a new car,
; lowers it onto the circuit a little way back, and flies off again.
; C_CRASH: 0 racing, 1 exploding, 2 waiting for the helicopter, 3 carried.
; ---------------------------------------------------------------------------
EXPLT    equ 16         ; frames of explosion before the car's gone
        ifndef JUMPMIN
JUMPMIN  equ 300        ; slower than this over a gap and you fall in
        endif
CRASHV   equ 540        ; head-on part of the speed that wrecks a car...
CRASHVAI equ 590        ; (for computer cars)
CRASHTOP equ 24         ; ...when it's going within this of its top speed
HANG     equ 20         ; car centre below the helicopter's top edge (tail end)
HANGF    equ 4          ; ...and when it's flipped
HSPEED   equ 4          ; helicopter speed (pixels a frame; even)

hstate:   db 0          ; 0 idle, 1 flying in, 2 lowering, 3 flying off
hecar:     dw 0          ; the car it's bringing
helix:       db 0          ; top-left (x even)
heliy:       db 0
htx:      db 0          ; where it hovers
hty:      db 0
hdropx:   db 0          ; where the car goes
hdropy:   db 0
hhang:    db 0
hhome:    db 0          ; the edge it leaves by
hflip:    db 0          ; 1: coming from the top, drawn upside down
hwp:      db 0          ; route point the car is dropped at
hang:     db 0          ; the car's heading then
hd0:      db 0,0,0,0    ; drawn in screen 0: flag, frame, address
hd1:      db 0,0,0,0

; the car in cur / IX is wrecked
crash:  ld hl,sfxboom             ; (when the music's off)
        ld a,3
        call rsfx
        ld (ix+C_CRASH),1
        ld (ix+C_CRT),EXPLT
        xor a
        ld (ix+C_SPIN),a
        ld (ix+C_LOCK),a
        ld (ix+C_SLIDE),a
        ld (ix+C_REV),a
        ld hl,0
        ld (speed),hl
        ld (vx),hl
        ld (vy),hl
        ld a,(posx+1)
        ld b,a
        ld a,(posy+1)
        ld c,a
        ld a,5                  ; the explosion
        jp startfx

; a hit on a wall: wrecked if it's flat out and head on. HL = the speed
; into the wall. Carry set if so.
wallcrash:
        IFDEF CRASHTEST
        ld a,(ix+C_AI)          ; (test builds: a player wrecked by any wall)
        or a
        jr z,.boom
        ENDIF
        bit 7,h
        jr z,1F
        call negate
1:      ld de,CRASHV
        ld a,(ix+C_AI)          ; computer cars: only a dead straight hit
        or a
        jr z,2F
        ld de,CRASHVAI
2:      or a
        sbc hl,de
        ccf
        ret nc                  ; glancing
        ld hl,(speed)
        ld de,CRASHTOP
        add hl,de
        ld e,(ix+C_MAXSP)
        ld d,(ix+C_MAXSP+1)
        or a
        sbc hl,de
        ccf
        ret nc                  ; not flat out
.boom:  call crash
        scf
        ret

; once a frame for a wrecked car (IX)
crashstep:
        ld a,(ix+C_CRASH)
        cp 1
        jr nz,1F
        dec (ix+C_CRT)
        ret nz
        ld (ix+C_CRASH),2       ; gone: wait for the helicopter
        ret
1:      cp 2
        ret nz
        ld a,(hstate)
        or a
        ret nz                  ; it's busy
        ; where to put the new car: the nearest route point, then back a bit
        ; to plain road
        call mainroute
        ld a,(hl)
        ld (wpn),a
        inc hl
        ld (wpl),hl
        ld c,0                  ; C = index, (wbest) = best
        ld a,255
        ld (wdist),a
.n:     call wpat               ; B,C... -> D = x, E = y of point C
        ld a,d
        sub (ix+C_X+1)
        call absa
        ld b,a
        ld a,e
        sub (ix+C_Y+1)
        call absa
        add a,b
        jr c,2F
        ld hl,wdist
        cp (hl)
        jr nc,2F
        ld (hl),a
        ld a,c
        ld (wbest),a
2:      inc c
        ld a,(wpn)
        cp c
        jr nz,.n
        ld a,MASKPAGE
        out (HMPR),a
        ld a,(wbest)
        ld c,a
        ld b,4+12               ; 4 back, then up to 12 more for plain road
.back:  ld a,c
        or a
        jr nz,3F
        ld a,(wpn)
        ld c,a
3:      dec c
        ld a,b
        cp 13
        jr nc,4F                ; (always the first 4)
        push bc
        call wpat
        ld b,d
        ld c,e
        call maskat
        pop bc
        cp Z_ROAD
        jr z,.got
4:      djnz .back
.got:   ld a,c
        ld (hwp),a
        call wpat
        ld a,d
        ld (hdropx),a
        ld a,e
        ld (hdropy),a
        ; heading: towards the next route point
        inc c
        ld a,(wpn)
        cp c
        jr nz,5F
        ld c,0
5:      push de
        call wpat
        pop hl                  ; H = x, L = y of the drop point
        ld a,d
        sub h
        ld b,a                  ; dx
        ld a,e
        sub l
        ld c,a                  ; dy
        call angleto
        ld (hang),a
        ; the helicopter: hovers with the car just above its spot
        ld a,(hdropx)
        sub 12
        jr nc,6F
        xor a
6:      cp 232
        jr c,6F
        ld a,232
6:      and 0xfe
        ld (htx),a
        ld (helix),a
        ld a,(hdropy)           ; in from the nearer of top and bottom
        IFDEF HBOT
        cp 0
        ELSE
        cp 96
        ENDIF
        ld bc,HANG*256+168      ; from the bottom: nose up, as drawn
        ld a,0
        jr nc,8F
        ld bc,HANGF*256+0       ; from the top: flipped, nose down
        inc a
8:      ld (hflip),a
        ld a,c
        ld (heliy),a
        cpl                     ; leaves by the other edge: 168 - start
        add a,169
        ld (hhome),a
        ld a,b
        ld (hhang),a
        add a,8
        ld b,a
        ld a,(hdropy)           ; hover with the car just short of its spot
        sub b
        jr nc,7F
        xor a
7:      cp 168
        jr c,7F
        ld a,168
7:      and 0xfe
        ld (hty),a
        ld (hecar),ix
        ld (ix+C_CRASH),3
        ld (ix+C_LEVEL),1       ; (drawn over bridges, under the helicopter)
        ld a,(hang)
        ld (ix+C_ANGLE),a
        ld a,1
        ld (hstate),a
        jp hcarpos

; D = x, E = y of route point C
wpat:   ld hl,(wpl)
        ld a,c
        add a,a
        ld e,a
        ld d,0
        add hl,de
        ld d,(hl)
        inc hl
        ld e,(hl)
        ret

; A = heading for direction B = dx, C = dy (signed)
angleto:
.shr:   ld a,b
        add a,16
        cp 32
        jr nc,.half
        ld a,c
        add a,16
        cp 32
        jr c,.fit
.half:  sra b
        sra c
        jr .shr
.fit:   ld a,c
        add a,16
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,b
        add a,16
        ld e,a
        ld d,0
        add hl,de
        ld de,atantab
        add hl,de
        ld a,MASKPAGE
        out (HMPR),a
        ld a,(hl)
        ret

; once a frame: the helicopter
heliupdate:
        ld a,(hstate)
        or a
        ret z
        cp 1
        jr nz,.low
        ld hl,helix                ; flying in
        ld a,(htx)
        call hmove
        ld c,a
        ld hl,heliy
        ld a,(hty)
        call hmove
        or c
        jp nz,hcarpos
        ld a,2                  ; there: lower the car
        ld (hstate),a
        jp hcarpos
.low:   cp 2
        jr nz,.off
        ld a,(ticks)
        and 1
        jp nz,hcarpos
        ld a,(heliy)
        ld hl,hhang
        add a,(hl)
        ld b,a
        ld a,(hdropy)
        cp b
        jr z,.drop
        jr c,.drop
        inc (hl)
        jp hcarpos
.drop:  ld ix,(hecar)            ; down: off it goes
        ld a,(hdropx)
        ld (ix+C_X+1),a
        ld (ix+C_X),128
        ld a,(hdropy)
        ld (ix+C_Y+1),a
        ld (ix+C_Y),128
        xor a
        ld (ix+C_CRASH),a
        ld (ix+C_LEVEL),a
        ld (ix+C_SPEED),a
        ld (ix+C_SPEED+1),a
        ld (ix+C_VX),a
        ld (ix+C_VX+1),a
        ld (ix+C_VY),a
        ld (ix+C_VY+1),a
        ld (ix+C_SHORT),a
        ld (ix+C_ONCP),a
        ld (ix+C_LSIDE),a
        ld (ix+C_STUCK),a
        ld (ix+C_ZONE),Z_ROAD
        ld (ix+C_HAZT),40
        ld a,(hwp)
        inc a
        ld hl,wpn
        cp (hl)
        jr c,1F
        xor a
1:      ld (ix+C_WP),a
        ld a,3
        ld (hstate),a
        ret
.off:   ld hl,heliy                ; flying on, out the other side
        ld a,(hhome)
        call hmove
        ret nz
        xor a
        ld (hstate),a
        ret

; move (HL) a step towards A; A = 0 when there
hmove:  ld b,a
        sub (hl)
        jr z,.at
        jr c,.dn
        cp HSPEED+1             ; (within a step: right on to it)
        jr c,.set
        ld a,(hl)
        add a,HSPEED
        ld (hl),a
        or 1
        ret
.dn:    neg
        cp HSPEED+1
        jr c,.set
        ld a,(hl)
        sub HSPEED
        ld (hl),a
        or 1
        ret
.set:   ld (hl),b
        or 1
.at:    ret

; the carried car hangs under the helicopter
hcarpos:
        ld a,(hstate)
        cp 3
        ret z
        ld ix,(hecar)
        ld a,(helix)
        add a,12
        ld (ix+C_X+1),a
        ld a,(heliy)
        ld hl,hhang
        add a,(hl)
        ld bc,12*256+178        ; (the car's box must stay on the screen)
        call clamp
        ld (ix+C_Y+1),a
        ret

; remove the helicopter from the back buffer (first thing): the save buffer
; holds rows of count, screen address, then the bytes; a 0 count ends it
heliundo:
        ld a,(backpage)
        out (HMPR),a
        call hdlist
        ld a,(hl)
        or a
        ret z
        ld (hl),0
        ld hl,HSAVEA
.r:     ld a,(hl)
        or a
        ret z
        inc hl
        ld c,a
        ld b,0
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ldir
        jr .r

; HL -> rows of helicopter frame A
hdata:  add a,a
        ld e,a
        ld d,0
        ld hl,helitab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ret

; HL -> this screen's record
hdlist: ld hl,hd0
        ld a,(backpage)
        cp SCR0
        ret z
        ld hl,hd1
        ret

; draw the helicopter into the back buffer (last thing), keeping what's under it
; (row by row: what's there goes to the save buffer as the helicopter goes on)
helidraw:
        ld a,(hstate)
        or a
        ret z
        ld a,(backpage)
        out (HMPR),a
        ld a,(heliy)
        ld h,a
        ld l,0
        srl h
        rr l
        ld a,(helix)
        srl a
        or l
        ld l,a
        set 7,h
        ld (hbase),hl
        call hdlist
        ld (hl),1
        ld a,(ticks)            ; rotor: a frame every 2
        rrca
        and 3
        call hdata
        push ix
        ld bc,HSAVEA
        ld a,(hl)               ; rows
        inc hl
.s:     push af
        ld e,(hl)               ; this row's place
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hflip)
        or a
        call nz,hoff
        push hl
        ld hl,(hbase)
        add hl,de
        ex de,hl                ; DE = screen
        pop hl
        ld a,(hl)               ; count
        inc hl
        ld (bc),a               ; (saved: count, address, bytes)
        inc bc
        ld ixl,a
        ld a,e
        ld (bc),a
        inc bc
        ld a,d
        ld (bc),a
        inc bc
.p:     ld a,(de)
        ld (bc),a
        inc bc
        and (hl)
        inc hl
        or (hl)
        inc hl
        ld (de),a
        inc e
        dec ixl
        jr nz,.p
        pop af
        dec a
        jr nz,.s
        ld (bc),a               ; (the end)
        pop ix
        ret
        assert HSAVEA+HSAVE+3*24+1 <= 0x10000   ; (the save buffer, row records too)

; flipped (coming from the top): row offset DE (row*128 + byte) becomes
; (23 - row)*128 + byte
hoff:   ld a,e
        rla
        ld a,d
        rla                     ; A = row
        cpl
        add a,24                ; 23 - row
        res 7,e
        or a
        rra
        ld d,a
        ret nc
        set 7,e
        ret

hbase:    dw 0
wpn:      db 0
wpl:      dw 0
wbest:    db 0
wdist:    db 0
