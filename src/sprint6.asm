; ---------------------------------------------------------------------------
; SAM Super Sprint - stage 2: all eight tracks, bridges, laps & checkpoints
;
; Memory: our code/data page (2) sits in sections A/B (0000-7FFF) all the
; time. Big things - screens, the current track picture and mask - are
; switched into sections C/D (8000-FFFF) through HMPR when needed.
; ---------------------------------------------------------------------------

CLUT    equ 248
STATUS  equ 249
LMPR    equ 250
HMPR    equ 251
VMPR    equ 252
BORDER  equ 254

CODEPAGE equ 2
BGPAGE   equ 16         ; current track picture (+ palette at 8000+24576)
MASKPAGE equ 18         ; current track mask
SCR0     equ 24         ; two screen buffers (2 pages each)
SCR1     equ 26
MODE4    equ 0x60

TURN     equ 3
ACCEL    equ 10
FINSP    equ 340        ; after the race: everyone drives round at this
                        ;  (quick enough for the jumps: JUMPMIN)
TOPSTEP  equ 24         ; top speed added per upgrade level
ACCSTEP  equ 2          ; acceleration added per upgrade level
DRAG     equ 5
MAXSPEED equ 600
JGAPL   equ 125                 ; track 2: the jump's lips (x)
JGAPR   equ 149
        ifndef TIMING
TIMING   equ 0
        endif
        macro MARK n
        if TIMING
        push af
        ld a,n
        out (0xa1),a
        pop af
        endif
        endm
        ifndef NODRAW
NODRAW   equ 0
        endif
        ifndef NOLOGIC
NOLOGIC  equ 0
        endif
LAPS     equ 4
; lap points: (par - lap time) x 5, times in tenths of a second. Par is about
; 5.5s slower than the computer cars lap each track.
PAR1 equ 142
PAR2 equ 156
PAR3 equ 175
PAR4 equ 168
PAR5 equ 160
PAR6 equ 204
PAR7 equ 204
PAR8 equ 231
NCARS    equ 4

; mask colours
Z_WALL   equ 0
Z_ROAD   equ 1
Z_BRIDGE equ 2          ; green: upper level only
Z_FINISH equ 6
Z_CP1    equ 10
Z_CROSS  equ 11         ; teal: keep level
Z_CP2    equ 12
Z_RAMP   equ 13         ; red: go up
Z_UNDER  equ 14         ; blue: lower level only
Z_CP3    equ 15
Z_GAP    equ 4          ; track 6: the jump's gap (only flown over)

; car record layout
C_ACTIVE equ 0
C_INPUT  equ 1
C_ANGLE  equ 2
C_X      equ 3
C_Y      equ 5
C_VX     equ 7
C_VY     equ 9
C_SPEED  equ 11
C_LEVEL  equ 13
C_NEXTCP equ 14
C_LAP    equ 15
C_TAB    equ 16         ; high byte of this car's mask/colour tables
C_OLD0   equ 17         ; where it was drawn in screen 0 / screen 1
C_OLD1   equ 19
C_CTRL   equ 21         ; control scheme
C_WP     equ 22         ; next route waypoint
C_AI     equ 23         ; driven by the computer?
C_ZONE   equ 24         ; mask colour under the car's centre last frame
C_ONCP   equ 25         ; on the awaited checkpoint line: 1 came from behind, 2 from ahead
C_LSIDE  equ 26         ; which side of the awaited line it was on: 1 behind, 2 ahead
C_MAXSP  equ 27         ; top speed (2 bytes)
C_OSP0   equ 29         ; sprite drawn in screen 0 / 1 (for erasing)
C_OSP1   equ 31
C_SAVE   equ 33         ; this car's save-under area
C_INDEX  equ 35         ; car number 0-3
C_SHORT  equ 36         ; computer car on a gate shortcut: shortcut number + 1
C_SWP    equ 37         ; waypoint along that shortcut
C_WET    equ 38         ; on water: no control for this many frames
C_FALL   equ 39         ; too slow over a jump: how far into the gap (1/8 px)
C_SPIN   equ 40         ; uncontrolled spin: frames left
C_SPINR  equ 41         ; ... and how far it turns each frame
C_WIND   equ 42         ; spin from the tornado (kills momentum)
C_SLIDE  equ 43         ; low grip: frames left
C_LOCK   equ 44         ; no steering: frames left
C_HAZT   equ 45         ; hazards ignored for this many frames
C_GRIP   equ 46         ; tyre upgrade level (Super Traction, later)
C_STUCK  equ 47         ; computer car: how long it's been crawling
C_REV    equ 48         ; ... backing off a wall: frames left
C_ACCEL  equ 49         ; acceleration per frame (upgradable)
C_PUFFT  equ 50         ; no more dust puffs for this many frames
C_CRASH  equ 51         ; 0 racing, 1 exploding, 2 waiting for the helicopter, 3 carried
C_CRT    equ 52         ; explosion timer
C_PX     equ 53         ; computer car: where it was at the last progress check
C_PY     equ 54
C_LT     equ 55         ; clock when this lap started (2 bytes)
C_BEST   equ 57         ; best lap, frames (2)
C_FIRST  equ 59         ; clock at the first crossing of the line (2)
C_LAST   equ 61         ; clock at the latest crossing (2)
C_ORDER  equ 63         ; finishing place (0: not finished)
CARSIZE  equ 64
LOGICSIZE equ 29        ; fields the driving logic uses

; working copy of the car being processed
angle    equ cur+C_ANGLE
posx     equ cur+C_X
posy     equ cur+C_Y
vx       equ cur+C_VX
vy       equ cur+C_VY
speed    equ cur+C_SPEED
level    equ cur+C_LEVEL
nextcp   equ cur+C_NEXTCP
lap      equ cur+C_LAP
input    equ cur+C_INPUT
wpidx    equ cur+C_WP

        org 0x0000

entry:  di
        ld a,0x20|CODEPAGE      ; RAM in section A, page 2 in A/B
        out (LMPR),a
        jp init

        ds 0x38-$
im1:    push af
        in a,(STATUS)
        bit 3,a                 ; frame interrupt? (active low)
        jr nz,.notframe
        ld a,1
        ld (vbl),a
        ld a,(ticks)
        inc a
        ld (ticks),a
        push hl
        ld hl,(clock)
        inc hl
        ld (clock),hl
        push bc
        push de
        call music
        call sfx
        call engine
        pop de
        pop bc
        pop hl
        ld a,(escok)            ; ESCAPE (once a game's under way): back to
        or a                    ;  the title screen
        jr z,.notframe
        ld a,0xf7
        in a,(0xf9)
        bit 5,a
        jp z,restart
        ld a,(escok)            ; (2: the demo - any key, back to the menu)
        dec a
        jr z,.notframe
        call anykey
        jp nz,demoend
.notframe:
        pop af
        ei
        reti

; data here, then the tables that must start on a 256-byte boundary: early
; on, so the padding before them stays the same as the code grows
cur:      ds CARSIZE            ; the car being worked on
drawn0:   ds 1+NCARS
drawn1:   ds 1+NCARS
dshift:   db 0
daddr:    dw 0
gstate:   ds GSIZE*MAXGATES
        align 256
cartabs:  incbin "cartabs.bin"  ; per car: mask table, colour table
carspans: incbin "carspans.bin"
        align 256               ; (carspans ends 16 short of a page boundary)
squares:  db 0,1,4,9,16,25,36,49,64
        align 16
rmapt:    ds 16                 ; (the results' colour map: 16-aligned)

; ---------------------------------------------------------------------------
init:   ld sp,0x8000
        im 1
        ld a,0xff
        out (STATUS),a          ; no line interrupts
        xor a
        out (BORDER),a
        call blackpal
        ld a,MODE4|SCR0
        out (VMPR),a
        call titleshow          ; the title screen (loaded into the mask
        ld a,HISCSRCPAGE        ;  page) while things are set up
        out (HMPR),a
        ld hl,0x8000+0x2000     ; (the start-up code: loaded after the high
        ld de,savebuf           ;  score screen's)
        ld bc,INITLEN
        ldir
        call savebuf
        ei
.title: call title
.menu:  call frontend           ; menu, players, track
        di
        call loadtrack
        ei

; ---------------------------------------------------------------------------
mainloop:
        ld hl,vbl
.wait:  ld a,(hl)
        or a
        jr z,.wait
        ld (hl),0
        MARK 0
        IFDEF FRSTATS
        call timing             ; (test builds: frames per loop counted)
        ENDIF

        ld a,(backpage)         ; show what we drew, draw into the other
        or MODE4
        out (VMPR),a
        ld a,(backpage)
        xor SCR0^SCR1
        ld (backpage),a

        call fkeys              ; F1-F8 jump to a track (test feature)
        IFDEF F9KEY
        call f9key              ; F9 toggles self-driving for car 1 (test builds)
        ENDIF

        MARK 12
        call gateupdate
        ; (MARK 13 off)
        ; (MARK 14 off)
        call twupdate           ; the tornado wanders
        call pickupdate         ; spanners and bonuses come and go
        ifdef FXTEST
        ld a,(ticks)            ; (test: explosions on the bottom edge)
        and 31
        jr nz,1F
        ld bc,FXTEST*256+191
        ld a,5
        call startfx
1:
        endif
        call objupdate          ; flag, dust puffs
        call heliupdate         ; the recovery helicopter
        MARK 1
        ; move every car
        ld ix,cars
        ld b,NCARS
.upd:   push bc
        ld a,(ix+C_ACTIVE)
        or a
        jr z,.skipu
        ld a,(startwait)        ; waiting for the start
        or a
        jr nz,.skipu
        ld a,(ix+C_CRASH)       ; wrecked: no driving
        or a
        jr z,1F
        call crashstep
        jr .skipu
1:
        if NOLOGIC
        jr .skipu
        endif
        call loadcar
        ld a,(lap)              ; its race is over: the computer drives it
        cp LAPS+1               ;  round slowly (a player's too: hands off)
        jr nc,.done
        ld a,(cur+C_AI)
        or a
        jr nz,.aion
        IFDEF HUMANAI
        ld a,(ix+C_INDEX)       ; (test: blue's a player, driven by the
        or a                    ;  computer's code)
        jr z,.aion
        ENDIF
        call readinput
        jr .phys
.done:  ld a,(cur+C_AI)
        or a
        jr nz,1F
        ld a,2                  ; (2: just taken over - find the route)
        ld (cur+C_AI),a
1:      ld a,(ticks)
        xor (ix+C_INDEX)
        and 1
        call z,aidrive
        ld hl,(speed)           ; no quicker than FINSP
        ld de,FINSP
        or a
        sbc hl,de
        jr c,.phys
        ld hl,input
        res 2,(hl)
        jr .phys
.aion:  ld a,(ticks)            ; steer every other frame, cars staggered
        xor (ix+C_INDEX)
        and 1
        call z,aidrive
.phys:  MARK 9
        call physics
        MARK 10
        call zones
        ld a,(ticks)            ; hazards: every other frame, cars staggered
        xor (ix+C_INDEX)
        and 1
        call nz,hazcheck
        MARK 11
        call savecar
.skipu: ld de,CARSIZE
        add ix,de
        pop bc
        dec b
        jp nz,.upd

        call bumpcars
        MARK 2
        if !NODRAW
        call heliundo
        call objerase
        call twerase
        MARK 15
        call eraseall
        MARK 16
        call gatescreens        ; gates that changed, into this screen
        call patchscreens
        call hudscreens
        call flagscreens
        MARK 3
        xor a
        call drawlevel          ; cars under bridges first
        MARK 4
        call coverall           ; bridge pieces over them
        MARK 5
        ld a,1
        call drawlevel          ; then cars on top
        MARK 6
        call coverover          ; overhead signs over everything
        call engset             ; (the engine note's speed)
        ld a,(backpage)         ; (rubber banding, every other frame: in the
        cp SCR1                 ;  results page's spare top)
        jr nz,1F
        ld a,RESPAGE
        out (HMPR),a
        call rband
        ld a,(backpage)
        out (HMPR),a
1:
        call twdraw
        call objdraw
        call helidraw
        MARK 7
        endif
        call hudstep
        IFDEF STK
        ld a,(track)            ; test: put the red car where one got stuck
        cp 2
        jr nz,.stk
        ld a,(stkdone)
        or a
        jr nz,.stk
        ld a,(startwait)
        or a
        jr nz,.stk
        inc a
        ld (stkdone),a
        ld ix,cars+CARSIZE
        ld (ix+C_ANGLE),STKA
        ld (ix+C_X+1),STKX
        ld (ix+C_Y+1),STKY
        ld (ix+C_WP),STKW
        xor a
        ld (ix+C_SPEED),a
        ld (ix+C_SPEED+1),a
        ld (ix+C_VX),a
        ld (ix+C_VX+1),a
        ld (ix+C_VY),a
        ld (ix+C_VY+1),a
.stk:
        ENDIF
        IFDEF JTW
        ld a,(track)            ; test: blue the wrong way into track 2's jump
        cp 1
        jr nz,.jw
        ld a,(jtdone)
        or a
        jr nz,.jw
        ld a,(startwait)
        or a
        jr nz,.jw
        inc a
        ld (jtdone),a
        ld ix,cars
        ld (ix+C_ANGLE),JTWA
        ld (ix+C_X+1),JTWX
        ld (ix+C_Y+1),JTWY
        ld hl,JTW
        ld (ix+C_SPEED),l
        ld (ix+C_SPEED+1),h
        ld hl,JTWV
        ld (ix+C_VX),l
        ld (ix+C_VX+1),h
        ld hl,JTWVY
        ld (ix+C_VY),l
        ld (ix+C_VY+1),h
        ld (ix+C_LEVEL),JTWL
.jw:
        ENDIF
        IFDEF JTEST
        ld a,(track)            ; test: put the blue car before the jump
        cp 5
        jr nz,.jt
        ld a,(jtdone)
        or a
        jr nz,.jt
        ld a,(startwait)
        or a
        jr nz,.jt
        inc a
        ld (jtdone),a
        ld ix,cars
        ld (ix+C_ANGLE),64
        ld (ix+C_X+1),JTX
        ld (ix+C_Y+1),JTY
        ld l,(ix+C_MAXSP)
        ld h,(ix+C_MAXSP+1)
        ld (ix+C_SPEED),l
        ld (ix+C_SPEED+1),h
        ld (ix+C_VX),0
        ld (ix+C_VX+1),0xfe
        ld (ix+C_VY),0
        ld (ix+C_VY+1),0
.jt:
        ENDIF
        call raceend
        MARK 8
        jp mainloop

; ---------------------------------------------------------------------------
; car record <-> working copy (IX = record)
loadcar:
        push ix
        pop hl
        ld de,cur
        rept LOGICSIZE
        ldi
        endr
        ret
savecar:
        push ix
        pop de
        ld hl,cur
        rept LOGICSIZE
        ldi
        endr
        ret

; ---------------------------------------------------------------------------
; Load track A (0-7): unpack picture and mask, copy bridge covers, reset cars
loadtrack:
        ld (track),a
        call mstop
        call blackpal
        ld a,(track)
        add a,a
        ld l,a
        ld h,0
        ld de,trackptr
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        push hl
        ld de,0x8000+24592
        ld (lzend),de
        ld a,BGPAGE
        call unpackfrom         ; picture
        pop hl
        ld de,5
        add hl,de
        push hl
        ld de,0x8000+24576
        ld (lzend),de
        ld a,MASKPAGE
        call unpackfrom         ; mask
        pop hl
        ld de,5
        add hl,de
        push hl
        ; covers: copy straight into coverbuf
        ld a,(hl)
        out (HMPR),a
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld b,(hl)
        ex de,hl
        set 7,h                 ; source offset + 8000
        ld de,coverbuf
        ldir
        pop hl
        ld de,5
        add hl,de               ; -> gates
        push hl
        ld a,(hl)
        out (HMPR),a
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld b,(hl)
        ex de,hl
        set 7,h
        ld de,gatebuf
        ldir
        pop hl
        ld de,5
        add hl,de               ; -> start grid (4 x x,y,angle)

        ; reset the cars
        ld (gridptr),hl
        ld hl,cars
        ld de,cars+1
        ld bc,CARSIZE*NCARS-1
        ld (hl),0
        ldir
        xor a                   ; no helicopter left over from a race cut short
        ld (hstate),a
        ld (hd0),a
        ld (hd1),a
        ld ix,cars
        ld hl,(gridptr)
        ld c,0
.cl:    ld a,(hl)
        ld (ix+C_X+1),a
        ld (ix+C_X),128
        inc hl
        ld a,(hl)
        ld (ix+C_Y+1),a
        ld (ix+C_Y),128
        inc hl
        ld a,(hl)
        ld (ix+C_ANGLE),a
        inc hl
        ld a,c
        add a,a
        add a,high cartabs      ; 2 table pages per car
        ld (ix+C_TAB),a
        ld (ix+C_OLD0+1),0x80
        ld (ix+C_OLD1+1),0x80
        ld de,CARSIZE
        add ix,de
        inc c
        ld a,c
        cp NCARS
        jr nz,.cl
        ; HL -> checkpoint list (colour, x, y, nx, ny ... ending with the finish)
        ld (cplist),hl
        ld c,0
.fin:   ld a,(hl)
        cp Z_FINISH
        jr z,.gotfin
        inc c
        ld de,5
        add hl,de
        jr .fin
.gotfin:
        ld ix,cars
        ld b,NCARS
        ld de,CARSIZE
.setf:  ld (ix+C_NEXTCP),c       ; first thing to cross is the finish line
        add ix,de
        djnz .setf
        ; car 1 is the player, cars 2-4 are computer driven
        ld ix,cars
        ld a,(gloop)            ; top speeds for this time round the tracks
        cp 3
        jr c,1F
        ld a,3
1:      add a,a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld hl,topspeeds
        add hl,de
        ld b,NCARS
.act:   ld (ix+C_ACTIVE),1
        ld (ix+C_AI),1
        ld a,(hl)
        ld (ix+C_MAXSP),a
        inc hl
        ld a,(hl)
        ld (ix+C_MAXSP+1),a
        inc hl
        ld de,CARSIZE
        add ix,de
        djnz .act
        ld a,(humans)           ; cars with a player in them
        ld c,a
        ld hl,played            ; (and everyone who's played this game)
        or (hl)
        ld (hl),a
        bit 0,c
        jr z,1F
        IFDEF F9KEY
        ld a,(autopilot)        ; (F9: blue drives itself)
        ELSE
        xor a
        ENDIF
        ld (cars+C_AI),a
1:      xor a
        bit 1,c
        jr z,1F
        ld (cars+CARSIZE+C_AI),a
1:      bit 2,c
        jr z,1F
        ld (cars+2*CARSIZE+C_AI),a
1:      ld hl,(cars+C_MAXSP)    ; every player's car as quick as blue
        ld ix,cars+CARSIZE
        bit 1,c
        jr z,1F
        ld (ix+C_MAXSP),l
        ld (ix+C_MAXSP+1),h
1:      ld ix,cars+2*CARSIZE
        bit 2,c
        jr z,1F
        ld (ix+C_MAXSP),l
        ld (ix+C_MAXSP+1),h
1:
        ; car numbers and save-under areas; nothing drawn yet
        ld ix,cars
        ld hl,savebuf
        ld c,0
.sv:    ld (ix+C_INDEX),c
        ld (ix+C_SAVE),l
        ld (ix+C_SAVE+1),h
        ld de,SAVEMAX*2
        add hl,de
        ld de,CARSIZE
        add ix,de
        inc c
        ld a,c
        cp NCARS
        jr nz,.sv
        xor a
        ld (drawn0),a
        ld (drawn1),a

        xor a
        ld (finished),a
        ld (finorder),a
        call gateinit           ; gates into the picture and the mask
        call hudinit            ; status bar
        call hazinit            ; oil, mud, cones, pickups, tornado
        call objinit            ; starter's flag
        call applyups
        ld a,RESPAGE            ; (the computer's improvements: in the results
        out (HMPR),a            ;  page's spare top)
        call aibonus
        IFDEF BLUEFAST
        ld hl,BLUEFAST          ; test: blue a lot quicker (it wins)
        ld (cars+C_MAXSP),hl
        ENDIF
        IFDEF AISLOW
        ld hl,AISLOW            ; test: the others crawl (blue wins)
        ld (cars+CARSIZE+C_MAXSP),hl
        ld (cars+2*CARSIZE+C_MAXSP),hl
        ld (cars+3*CARSIZE+C_MAXSP),hl
        ENDIF
        ; picture onto both screens
        ld a,SCR0
        call copybg
        ld a,SCR1
        call copybg
        ld a,SCR1
        ld (backpage),a
        call setpal
        ld a,(track)            ; the track's tune (looping)
        jp mstart

; HL -> (page, offset, length) of an LZ block; unpack it into page A
unpackfrom:
        ld (.dst+1),a
        ld a,(hl)
        out (HMPR),a
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld b,(hl)
        ex de,hl
        set 7,h
        ld de,gatebuf           ; stage the packed data in A/B (gatebuf and
                                ;  workbuf: up to 10596 bytes)
        ldir
.dst:   ld a,0
        out (HMPR),a
        ld hl,gatebuf
        ld de,0x8000
        ; fall into unlz

; LZ unpack: HL = packed data (A/B), DE = destination (C/D), stops at 8000+24592
unlz:
.next:  ld a,(hl)
        inc hl
        cp 0x80
        jr nc,.match
        inc a                   ; literal run of A+1 bytes
        ld c,a
        ld b,0
        ldir
        jr .chk
.match: and 0x7f
        add a,3
        ld (.len+1),a
        ld c,(hl)
        inc hl
        ld b,(hl)
        inc hl
        push hl
        ld h,d
        ld l,e
        or a
        sbc hl,bc
.len:   ld bc,0
        ldir
        pop hl
.chk:   push hl
        ld hl,(lzend)
        or a
        sbc hl,de
        pop hl
        jr nz,.next
        ret

; frame timing statistics (for testing): how many frames each loop took
        IFDEF FRSTATS
timing: ld a,(ticks)
        ld hl,lastticks
        ld b,(hl)
        ld (hl),a
        sub b                   ; frames since last loop
        cp 4
        jr c,1F
        ld a,3
1:      add a,a
        ld l,a
        ld h,0
        ld de,frstats
        add hl,de
        inc (hl)
        ret nz
        inc hl
        inc (hl)
        ret

        ENDIF

; top speeds per car, the first time round the tracks a fifth slower,
; building up to full speed on the fourth time round
; (blue's is every player's; red and yellow's for when the computer drives
; them. The grey car starts slower than you and catches up: about level
; the second time round, then ahead)
topspeeds:
        dw 600*80/100, 420, 432, 405     ; (computer cars slower at first)
        dw 600*87/100, 570*87/100, 590*87/100, 505
        dw 600*94/100, 570*94/100, 590*94/100, 570
        dw 600, 570, 590, 630
gloop:  db 0                    ; times round all eight tracks (0: the first)


; car upgrades (bought with wrenches between races, levels 0-5), per car:
; traction, top speed, acceleration. They last from race to race.
upgrades: ds NCARS*3

applyups:
        ld ix,cars
        ld hl,upgrades
        ld b,NCARS
.u:     ld a,(hl)               ; traction: better grip on oil, mud, wind
        ld (ix+C_GRIP),a
        inc hl
        ld c,(hl)               ; top speed
        inc hl
        push hl
        ld l,(ix+C_MAXSP)
        ld h,(ix+C_MAXSP+1)
        ld de,TOPSTEP
        inc c
        jr 2F
1:      add hl,de
2:      dec c
        jr nz,1B
        ld (ix+C_MAXSP),l
        ld (ix+C_MAXSP+1),h
        pop hl
        ld a,(hl)               ; acceleration
        inc hl
        add a,a
        add a,ACCEL
        ld (ix+C_ACCEL),a
        ld de,CARSIZE
        add ix,de
        djnz .u
        ret

; ---------------------------------------------------------------------------
blackpal:
        ld b,0
.bp:    ld c,CLUT
        xor a
        out (c),a
        inc b
        ld a,b
        cp 16
        jr nz,.bp
        ret

setpal: ld a,BGPAGE
        out (HMPR),a
        ld hl,0x8000+24576
        ld b,0
.pal:   ld a,(hl)
        inc hl
        ld c,CLUT
        out (c),a
        inc b
        ld a,b
        cp 16
        jr nz,.pal
        ret

; copy the track picture into the screen at page A (24K, 2K at a time)
copybg: ld (.dst+1),a
        ld hl,0x8000
        ld b,48
.chunk: push bc
        push hl
        ld a,BGPAGE
        out (HMPR),a
        ld de,buf2k
        ld bc,512
        ldir
.dst:   ld a,0
        out (HMPR),a
        pop de
        push de
        ld hl,buf2k
        ld bc,512
        ldir
        pop hl
        ld bc,512
        add hl,bc
        pop bc
        djnz .chunk
        ret

; ---------------------------------------------------------------------------
; F1-F8: restart on that track
fkeys:  ld bc,0xfef9            ; F1 F2 F3 (bits 5-7, active low)
        ld e,0
        call .row
        jr c,.go
        ld bc,0xfdf9            ; F4 F5 F6
        ld e,3
        call .row
        jr c,.go
        ld bc,0xfbf9            ; F7 F8
        ld e,6
        call .row
        ret nc
.go:    ld a,e
        cp 8
        ret nc
        ld hl,track
        cp (hl)
        ret z
        di
        call loadtrack
        ei
        ret
.row:   in a,(c)
        rlca
        rlca
        rlca                    ; bit5 -> bit0
        ld d,3
.bit:   rrca
        jr nc,.hit
        inc e
        dec d
        jr nz,.bit
        or a
        ret
.hit:   scf
        ret

; ---------------------------------------------------------------------------
; input: bit0 left, bit1 right, bit2 accelerate
readinput:
        ld a,(ix+C_INDEX)       ; this car's player's keys
        call playerin
        ld c,a
1:      ld a,(lap)              ; after its race the car coasts
        cp LAPS+1
        jr c,1F
        res 2,c
1:      ld a,c
        ld (input),a
        ret

; ---------------------------------------------------------------------------
physics:
        ld a,MASKPAGE
        out (HMPR),a
        ; which wall rules apply: ground, under a bridge, or on a bridge
        ld a,(level)
        or a
        ld a,32
        jr nz,1F
        ld a,(cur+C_ZONE)
        cp Z_CROSS
        jr z,.under2
        cp Z_UNDER
        jr z,.under2
        xor a
        jr 1F
.under2:
        ld a,16
1:      ld iyl,a
        ; hazards: low grip, no steering, or a spin out of control
        ld a,(cur+C_AI)         ; grip: 1/8 a frame, the computer's cars 1/4
        or a                    ;  (they can't feel their way round)
        ld a,3
        jr z,2F
        dec a
2:      ld (easesh),a
        ld a,(ix+C_SLIDE)
        or a
        jr z,1F
        dec (ix+C_SLIDE)
        ld a,(ix+C_GRIP)        ; grip while sliding: 1/32, 1/16 from
        inc a                   ; traction 1, 1/8 (normal) from 3
        srl a
        cp 3
        jr c,.gripok
        ld a,2
.gripok:
        ld b,a
        ld a,5
        sub b
        ld (easesh),a
1:      ld a,(ix+C_PUFFT)
        or a
        jr z,1F
        dec (ix+C_PUFFT)
1:      ld a,(input)
        ld (pin),a
        ld a,(cur+C_ZONE)       ; over a jump's gap (tracks 2 and 6)?
        ld c,a
        ld a,(track)
        ld b,22*8               ; (how far in a slow car gets: about the middle)
        cp 1
        jr nz,.t6
        ld a,c
        cp Z_UNDER              ; off the side of the jump: down onto the
        jr nz,2F                ;  road beneath, a little way out
        ld a,(level)
        or a
        jr z,.land
        ld b,6*8
        jr .slow
2:      cp Z_CROSS
        jr nz,.land
        ld a,(level)
        or a
        jr z,.land              ; (that's the road underneath)
        ld a,(posx+1)           ; (the zone runs onto the decks a little: over
        cp JGAPL                ;  the gap itself only, between the lips)
        jr c,.land
        cp JGAPR+1
        jr nc,.land
        ld b,12*8               ; (slow: down about the middle)
        jr .air
.t6:    cp 5
        jr nz,.land
        ld b,9*8
        ld a,c
        cp Z_GAP
        jr nz,.land
        ld a,(level)
        or a
        jr z,.fall              ; drove into the gap
.air:   push bc
        ld a,(ix+C_LOCK)        ; just taken off: straight across, no steering
        or a
        call z,straighten
        pop bc
        ld (ix+C_LOCK),6        ; (and for a moment after landing)
        ld hl,(speed)
        ld de,JUMPMIN
        or a
        sbc hl,de
        jr nc,.ground
        ; too slow to make it: on out over the gap, then down in the middle
.slow:  ld hl,(speed)
        ld a,h
        or a
        jr nz,1F
        ld a,l
        cp 64
        jr c,.fall              ; (all but stopped: down now)
1:      ld a,5                  ; speed / 32 = 1/8 px this frame
2:      srl h
        rr l
        dec a
        jr nz,2B
        ld a,(ix+C_FALL)
        add a,l
        jr c,.fall
        ld (ix+C_FALL),a
        cp b
        jr nc,.fall
        jr .ground
.fall:  ld (ix+C_FALL),0
        jp crash                ; down it goes
.land:  ld (ix+C_FALL),0
.ground:
        ld a,(ix+C_WET)         ; on water: no steering, no throttle
        or a
        jr z,1F
        dec (ix+C_WET)
        ld a,(speed+1)          ; crawling (or stopped): control back, so it
        or a                    ;  can get off again
        jr z,1F
        xor a
        ld (pin),a
        ld hl,(speed)           ; and it drags a little: 1/64 off a frame
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        ld e,h                  ; DE = speed / 64
        ld d,0
        ld hl,(speed)
        or a
        sbc hl,de
        ld (speed),hl
1:      ld a,(ix+C_LOCK)
        or a
        jr z,1F
        dec (ix+C_LOCK)
        ld a,(pin)
        and 4
        ld (pin),a
1:      ld a,(ix+C_SPIN)
        or a
        jp nz,.spin
        ; steering
        ld a,(pin)
        ld b,a
        ld a,(angle)
        bit 0,b
        jr z,1F
        add a,TURN
1:      bit 1,b
        jr z,1F
        sub TURN
1:      ld c,a
        call turnto
        ld a,(ix+C_REV)         ; backing off a wall?
        or a
        jr z,.fwd
        dec (ix+C_REV)
        ld hl,0
        ld (speed),hl
        ld a,(angle)
        ld l,a
        ld h,high dirtab
        ld a,(hl)
        push hl
        call backv
        ld (vx),hl
        pop hl
        inc h
        ld a,(hl)
        call backv
        ld (vy),hl
        jp .move
.fwd:   ld a,(pin)
        ld b,a
        ; speed
        ld hl,(speed)
        bit 2,b
        jr z,.coast
        ld e,(ix+C_ACCEL)
        ld d,0
        add hl,de
        ld de,(cur+C_MAXSP)
        or a
        sbc hl,de
        jr c,.under
        ld hl,0
.under: add hl,de
        jr .setsp
.coast: ld de,DRAG
        or a
        sbc hl,de
        jr nc,.setsp
        ld hl,0
.setsp: ld (speed),hl
        ; velocity eases towards direction * speed
        ld a,(angle)
        ld l,a
        ld h,high dirtab
        ld a,(hl)
        push hl
        call scale
        ld de,(vx)
        call ease
        ld (vx),hl
        pop hl
        inc h
        ld a,(hl)
        call scale
        ld de,(vy)
        call ease
        ld (vy),hl
        ; move: try the whole step first, then x and y separately
.move:  ld a,(angle)
        call framefor
        ld (tframe),a
        ld hl,(posx)
        ld de,(vx)
        add hl,de
        ld (newx),hl
        ld hl,(posy)
        ld de,(vy)
        add hl,de
        ld (newy),hl
        ld a,(newx+1)
        ld b,a
        ld a,(newy+1)
        ld c,a
        ld a,(posx+1)
        cp b
        jr nz,.test
        ld a,(posy+1)
        cp c
        jr z,.whole             ; same pixel: nothing new to hit
.test:  call hitwall
        jr z,.whole
        call slide              ; nearly running along the wall: slide on
        ret z
        jr .split
.whole: ld hl,(newx)
        ld (posx),hl
        ld hl,(newy)
        ld (posy),hl
        ret
.split: ld hl,(posx)
        ld de,(vx)
        add hl,de
        push hl
        ld b,h
        ld a,(posy+1)
        ld c,a
        call hitwall
        pop hl
        jr nz,.bouncex
        ld (posx),hl
        jr .movey
.bouncex:
        ld a,(angle)            ; only just touching? (pointing nearly along
        ld l,a                  ; the wall: x part of heading much smaller)
        ld h,high dirtab
        ld d,(hl)
        inc h
        ld e,(hl)
        ld hl,(vx)
        call glance
        jr nc,1F
        ld (vx),hl
        jr .movey
1:      call sfxbash            ; (a bash)
        ld hl,(vx)
        call wallcrash
        ret c
        call wallhit
        ld hl,(vx)
        call halfneg
        ld (vx),hl
        call slowdown
.movey: ld hl,(posy)
        ld de,(vy)
        add hl,de
        push hl
        ld a,(posx+1)
        ld b,a
        ld c,h
        call hitwall
        pop hl
        jr nz,.bouncey
        ld (posy),hl
        ret
.bouncey:
        ld a,(angle)
        ld l,a
        ld h,high dirtab
        ld e,(hl)
        inc h
        ld d,(hl)
        ld hl,(vy)
        call glance
        jr nc,1F
        ld (vy),hl
        ret
1:      call sfxbash            ; (a bash)
        ld hl,(vy)
        call wallcrash
        ret c
        call wallhit
        ld hl,(vy)
        call halfneg
        ld (vy),hl
        jp slowdown

; spinning: no control, keep sliding the way we were going
.spin:  dec (ix+C_SPIN)
        jr nz,1F
        ld (ix+C_WIND),0
1:      ld a,(angle)
        add a,(ix+C_SPINR)
        ld c,a
        call turnto
        ld b,7                  ; coasting
        ld a,(ix+C_WIND)
        or a
        jr z,1F
        ld b,4                  ; in the tornado: momentum dies fast
1:      ld hl,(vx)
        call decay
        ld (vx),hl
        ld hl,(vy)
        call decay
        ld (vy),hl
        ld hl,(speed)
        call decay
        ld (speed),hl
        jp .move

; Heading D = part across the wall, E = part along it (signed); HL =
; velocity across. If the car points nearly along the wall (across < half of
; along): carry, HL = small push back off it, and a little speed lost.
; Otherwise no carry.
glance: ld a,d
        call absa
        ld d,a
        ld a,e
        call absa
        srl a                   ; along / 2
        cp d
        ccf
        ret nc                  ; (across as big: a real hit)
        sra h                   ; push back: -across/4
        rr l
        sra h
        rr l
        call negate
        push hl
        call rub
        pop hl
        scf
        ret

; grazing a wall: lose a sixteenth of the speed
rub:    ld hl,(speed)
        ld d,h
        ld e,l
        ld b,4
1:      srl d
        rr e
        djnz 1B
        or a
        sbc hl,de
        ld (speed),hl
        ret

; the whole step hit a wall: try it again shifted a pixel to either side
; (square to the way the car is going). If that fits the car was nearly
; running along the wall: take it, turn a little away from the wall, and
; lose a little speed. Z if done, NZ if not.
slide:  ld hl,(vx)              ; A = |vx|/16, B = |vy|/16 (pixel/16 units)
        call abs16x
        ld (sax),a
        ld hl,(vy)
        call abs16x
        ld (say),a
        ld b,a
        ld a,(sax)              ; M = the bigger
        cp b
        jr nc,1F
        ld a,b
1:      ld c,a
        or a
        jp z,.none              ; (not moving)
        ; side step A = (-sign(vy), sign(vx)), each only if that part counts
        ld d,0
        ld a,(say)
        add a,a
        cp c
        jr c,1F
        ld a,(vy+1)
        rla
        ld d,1
        jr c,1F
        ld d,-1
1:      ld e,0
        ld a,(sax)
        add a,a
        cp c
        jr c,1F
        ld a,(vx+1)
        rla
        ld e,-1
        jr c,1F
        ld e,1
1:      ld a,d                  ; try +A
        ld (sdx),a
        ld a,e
        ld (sdy),a
        ld a,-3
        call .try
        ret z
        ld a,(sdx)              ; then -A
        neg
        ld (sdx),a
        ld a,(sdy)
        neg
        ld (sdy),a
        ld a,3
        call .try
        ret z
        ld a,(sdx)              ; no: a sharper angle (a corner or a
        add a,a                 ; diagonal wall)? two pixels, -A then +A,
        ld (sdx),a              ; and more speed lost
        ld a,(sdy)
        add a,a
        ld (sdy),a
        ld a,1
        ld (srub2),a
        xor a                   ; (and no turn: that's a knock, not a slide)
        call .try
        jr z,.done
        ld a,(sdx)
        neg
        ld (sdx),a
        ld a,(sdy)
        neg
        ld (sdy),a
        xor a
        call .try
.done:  push af
        xor a
        ld (srub2),a
        pop af
        ret z
.none:  or 1
        ret
.try:   ld (sturn),a
        ld a,(newx+1)
        ld hl,sdx
        add a,(hl)
        ld b,a
        ld a,(newy+1)
        inc hl
        add a,(hl)
        ld c,a
        push bc
        call hitwall
        pop bc
        ret nz
        ld a,(newx)             ; fits: move there
        ld (posx),a
        ld a,b
        ld (posx+1),a
        ld a,(newy)
        ld (posy),a
        ld a,c
        ld (posy+1),a
        ld a,(srub2)
        or a
        jr nz,1F
        call rub
        jr 2F
1:      call slowdown           ; (a knock off a corner: half the speed)
2:
        ld a,(sturn)            ; ease the nose off the wall
        ld hl,angle
        add a,(hl)
        ld c,a
        call turnto
        xor a
        ret

; A = |HL| / 16 (capped at 255)
abs16x: bit 7,h
        jr z,1F
        call negate
1:      ld b,4
2:      srl h
        rr l
        djnz 2B
        ld a,h
        or a
        ld a,l
        ret z
        ld a,255
        ret

sax:    db 0
say:    db 0
sdx:    db 0
sdy:    db 0
sturn:  db 0
srub2:  db 0

; over the jump on track 2: point straight across, all speed that way
straighten:
        ld a,(vx+1)
        rla
        ld a,192                ; going right
        jr nc,1F
        ld a,64                 ; going left
1:      ld (angle),a
        ld l,a
        ld h,high dirtab
        ld a,(hl)
        call scale
        ld (vx),hl
        ld hl,0
        ld (vy),hl
        ret

; hit a wall hard: a dust puff (not too often)
wallhit:
        ld a,(ix+C_PUFFT)
        or a
        ret nz
        ld a,(level)            ; not under a bridge (it would show on top)
        or a
        jr nz,1F
        ld a,(cur+C_ZONE)
        cp Z_CROSS
        ret z
        cp Z_UNDER
        ret z
1:
        ld hl,(speed)
        ld de,440
        or a
        sbc hl,de
        ret c
        ld (ix+C_PUFFT),50
        ld a,(vx+1)             ; which corner: from the way it was going
        rla
        ld c,0
        rl c                    ; C bit 0 = going left
        ld a,(vy+1)
        rla
        rl c                    ; bit 0 = going up, bit 1 = going left
        ld a,c                  ; 00 right-down 0, 11 left-up 1,
        ld hl,corners           ; 10 left-down 2, 01 right-up 3
        ld e,a
        ld d,0
        add hl,de
        ld a,(hl)
        push af
        add a,a                 ; a little towards the corner hit
        ld e,a
        ld hl,pufoff
        add hl,de
        ld a,(posx+1)
        add a,(hl)
        ld b,a
        inc hl
        ld a,(posy+1)
        add a,(hl)
        ld c,a
        pop af
        jp startfx
corners: db 0,3,2,1

; (the physics tables are loaded straight into the spare top of the mask
;  page, E000+)

; HL = -2 * A (A signed): backing up
backv:  ld l,a
        rla
        sbc a,a
        ld h,a
        add hl,hl
        jp negate

; turn to angle C if the car's outline fits
turnto: ld a,(angle)
        cp c
        ret z
        call framefor           ; outline only changes when the sprite frame does
        ld e,a
        ld a,c
        call framefor
        cp e
        jr nz,tryturn
        ld a,c
        ld (angle),a
        ret

; HL -= HL >> B (signed)
decay:  push bc
        ld d,h
        ld e,l
1:      sra d
        rr e
        djnz 1B
        or a
        sbc hl,de
        pop bc
        ret

halfneg:
        sra h
        rr l
negate: xor a
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
        ret

slowdown:
        ld hl,(speed)
        srl h
        rr l
        ld (speed),hl
        ret

; HL = A(signed direction) * speed / 128
scale:  ld c,a
        or a
        jp p,1F
        neg
1:      ld hl,(speed)
        srl h
        rr l
        ex de,hl
        ld hl,0
        ld b,8
.ml:    add hl,hl
        rla
        jr nc,.nx
        add hl,de
.nx:    djnz .ml
        ld b,6
.sh:    srl h
        rr l
        djnz .sh
        bit 7,c
        ret z
        jr negate

; HL = DE + (HL - DE)/8
ease:   or a
        sbc hl,de
        ld a,(easesh)
        ld b,a
1:      sra h
        rr l
        djnz 1B
        add hl,de
        ret

tryturn:
        ld a,c
        ld (newangle),a
        call framefor
        ld (tframe),a
        ld hl,nudges
.try:   ld a,(posx+1)
        add a,(hl)
        ld b,a
        inc hl
        ld a,(posy+1)
        add a,(hl)
        ld c,a
        inc hl
        push hl
        push bc
        call hitwall
        pop bc
        pop hl
        jr z,.fits
        ld a,(hl)
        cp 0x80
        jr nz,.try
        ret
.fits:  ld a,b
        ld (posx+1),a
        ld a,c
        ld (posy+1),a
        ld a,(newangle)
        ld (angle),a
        ret

nudges: db 0,0, 1,0, -1,0, 0,1, 0,-1, 1,1, -1,1, 1,-1, -1,-1
        db 2,0, -2,0, 0,2, 0,-2, 0x80

framefor:
        add a,4
        rrca
        rrca
        rrca
        and 31
        ret

; Car outline (tframe) at pixel (B,C) touching a wall for this car's
; level? NZ if so. Mask page in C/D, IYL = wall rule table offset.
hitwall:
        ld a,b
        cp 9
        jp c,.yes
        cp 247
        jp nc,.yes
        ld a,c
        cp 9
        jp c,.yes
        cp 183
        jp nc,.yes
        ld a,(tframe)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,shapetab
        add hl,de
        ex de,hl
        rept 8
        ld a,(de)               ; outline point x
        inc de
        add a,b
        ld l,a
        ld a,(de)               ; outline point y
        inc de
        add a,c
        scf
        rra                     ; H = 80 + y/2, carry = y odd
        ld h,a
        ld a,l
        rra                     ; L = (y odd)*128 + x/2, carry = x odd
        ld l,a
        ld a,(hl)
        jr c,1F
        rrca
        rrca
        rrca
        rrca
1:      and 15
        or iyl
        ld l,a
        ld h,high walltab
        ld a,(hl)
        or a
        ret nz
        endr
        ret
.yes:   or 1
        ret

; A = mask colour; NZ if that is a wall for the current car's level
iswall: or a
        jr z,.wall
        cp Z_BRIDGE
        jr z,.ifdown
        cp Z_UNDER
        jr z,.ifup
        cp Z_RAMP
        jr z,.ramp
        xor a
        ret
.ramp:  ld a,(level)            ; a ramp is a wall to a car under the bridge
        or a
        jr nz,.no
        ld a,(cur+C_ZONE)
        cp Z_CROSS
        jr z,.wall
        cp Z_UNDER
        jr z,.wall
.no:    xor a
        ret
.ifdown:
        ld a,(level)
        cp 1
        ret                     ; lower level (0): NZ = wall
.ifup:  ld a,(level)
        or a
        ret z                   ; upper level (1): a wall - but on track 2
        ld a,(track)            ;  you can drive off the side of the jump
        cp 1                    ;  (and fall)
        ret
.wall:  or 1
        ret

; A = mask colour at pixel (B,C)
maskat: ld l,c
        ld h,l
        ld l,0
        srl h
        rr l
        ld a,b
        srl a
        add a,l
        ld l,a
        set 7,h
        ld a,(hl)
        bit 0,b
        jr nz,.odd
        rrca
        rrca
        rrca
        rrca
.odd:   and 0x0f
        ret

; ---------------------------------------------------------------------------
; level changes and checkpoints from the colour under the car's centre
zones:  ld a,MASKPAGE
        out (HMPR),a
        ld a,(posx+1)
        ld b,a
        ld a,(posy+1)
        ld c,a
        call maskat
        ld c,a
        ld (cur+C_ZONE),a
        cp Z_RAMP
        jr nz,1F
        ld a,1
        ld (level),a
        jr .cp
1:      cp Z_BRIDGE
        jr z,.cp
        cp Z_CROSS
        jr z,.cp
        cp Z_UNDER
        jr z,.cp
        cp Z_GAP
        jr z,.cp
        xor a                   ; plain road or a line: ground level
        ld (level),a
        ; the checkpoint we're waiting for: count it once the car leaves
        ; the line on the far side
.cp:    ld a,(nextcp)
        ld l,a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de               ; *5
        ld de,(cplist)
        add hl,de
        ld a,(hl)
        ld (tcol),a
        cp c
        jr nz,.off
        ld a,(cur+C_ONCP)       ; on the line: remember which side we came from
        or a
        ret nz
        ld a,(cur+C_LSIDE)
        ld (cur+C_ONCP),a
        ret
.far:   pop hl
        ret
.off:   push hl                 ; off the line. Far from it (40 pixels or
        inc hl                  ;  more either way): nothing to work out
        ld a,(posx+1)
        sub (hl)
        ld (tdx),a
        jr nc,1F
        cp 256-39
        jr c,.far
        jr 2F
1:      cp 40
        jr nc,.far
2:      inc hl
        ld a,(posy+1)
        sub (hl)
        ld (tdy),a
        jr nc,1F
        cp 256-39
        jr c,.far
        jr 2F
1:      cp 40
        jr nc,.far
2:      inc hl
        ld a,(hl)
        ld (tnx),a
        inc hl
        ld a,(hl)
        ld (tny),a
        ld a,(cur+C_ONCP)       ; a quick car can step right over the line
        or a                    ;  in one frame: was it under us halfway?
        jr nz,.side
        ld hl,(vx)
        sra h
        rr l
        ex de,hl
        ld hl,(posx)
        or a
        sbc hl,de
        ld b,h
        ld hl,(vy)
        sra h
        rr l
        ex de,hl
        ld hl,(posy)
        or a
        sbc hl,de
        ld c,h
        call maskat
        ld hl,tcol
        cp (hl)
        jr nz,.side
        ld a,(cur+C_LSIDE)      ; (then as if we'd been on it)
        ld (cur+C_ONCP),a
.side:  pop hl                  ; which side are we?
        ld a,(tdx)
        ld e,a
        ld a,(tnx)
        call muls
        ld (t1),hl
        ld a,(tdy)
        ld e,a
        ld a,(tny)
        call muls
        ld de,(t1)
        add hl,de
        ld c,1                  ; behind
        bit 7,h
        jr nz,1F
        ld a,h
        or l
        jr z,1F
        ld c,2                  ; ahead
1:      ld a,c
        ld (cur+C_LSIDE),a
        ld a,(cur+C_ONCP)
        ld b,a
        xor a
        ld (cur+C_ONCP),a
        ld a,b
        cp 1                    ; we were on the line, having come from behind...
        ret nz
        ld a,c
        cp 2                    ; ...and left it ahead: crossed
        ret nz
        ld a,(tcol)
        cp Z_FINISH
        jr z,.lap
        ld a,(nextcp)
        inc a
        ld (nextcp),a
        ld (cur+C_LSIDE),a      ; (any value: recomputed next frame)
        xor a
        ld (cur+C_LSIDE),a
        ret
.lap:   xor a
        ld (cur+C_LSIDE),a
        ld (nextcp),a
        ld a,(lap)
        inc a
        ld (lap),a
        jp laptime



; ---------------------------------------------------------------------------
; Gates. gatebuf: count, then per gate a header
;   0 gfx byte col, 1 gfx top row, 2 gfx width (bytes), 3 gfx rows,
;   4 mask byte col, 5 mask top row, 6 mask width, 7 mask rows,
;   8 timer start, 9-12 hold box (x0,y0,x1,y1), 13-14 total size,
; then 4 graphics states (shut, closing, nearly open, open) and 2 mask
; states (shut, open). Timer: 225 frames per cycle.
G_SHUT   equ 105
G_OPEN   equ 115
G_CLOSE  equ 205
G_CYCLE  equ 225
MAXGATES equ 6

gateinit:
        ld hl,gatebuf
        ld a,(hl)
        ld (ngates),a
        inc hl
        or a
        ret z
        ld b,a
        ld ix,gstate
.g:     ld (ix+0),l             ; pointer to header
        ld (ix+1),h
        push hl
        ld de,8
        add hl,de
        ld a,(hl)
        ld (ix+2),a             ; timer
        ld (ix+3),255           ; graphics state shown
        ld (ix+4),255           ; mask state
        ld (ix+5),0             ; needs drawing in screen 0 / 1
        ld (ix+6),0
        ld (ix+7),0             ; (posts: extra time down)
        pop hl
        ld de,13
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)               ; DE = this gate's size
        ld l,(ix+0)
        ld h,(ix+1)
        add hl,de               ; next header
        ld de,GSIZE
        add ix,de
        djnz .g
        call gateupdate         ; draw the starting states into picture + mask
        ld ix,gstate            ; (screens get the picture copied anyway)
        ld a,(ngates)
        ld b,a
        ld de,GSIZE
.c:     ld (ix+5),0
        ld (ix+6),0
        add ix,de
        djnz .c
        ret
GSIZE   equ 8

; graphics state for timer A
gfxstate:
        cp G_SHUT
        jr c,.s0
        cp G_SHUT+5
        jr c,.s1
        cp G_OPEN
        jr c,.s2
        cp G_CLOSE
        jr c,.s3
        cp G_CLOSE+5
        jr c,.s2
        cp G_CLOSE+10
        jr c,.s1
.s0:    xor a
        ret
.s1:    ld a,1
        ret
.s2:    ld a,2
        ret
.s3:    ld a,3
        ret

gateupdate:
        ld a,(ngates)
        or a
        ret z
        ld b,a
        ld ix,gstate
.g:     push bc
        ld a,b                  ; each gate is looked at every other frame
        ld hl,ticks
        xor (hl)
        and 1
        jp nz,.next
        ld l,(ix+0)
        ld h,(ix+1)
        push hl
        pop iy                  ; IY = header
        ld a,(ix+7)             ; a post lying low for a while longer?
        or a
        jr z,1F
        dec (ix+7)
        jp .next
1:      ld a,(ix+2)
        cp G_CLOSE-1
        jr nz,.tick
        call carnear            ; about to shut: wait while a car is in the way
        jr nz,.state
        ld a,(ix+2)
.tick:  add a,2
        bit 0,(iy+15)           ; a post: stays up only half as long
        jr z,2F
        cp G_SHUT
        jr nc,2F
        add a,2
2:      bit 0,(iy+15)           ; posts go down and come up at random
        jr z,3F
        cp G_OPEN+1
        jr nz,4F
        call rand               ; just gone down: stay down a random while
        and 63
        add a,40
        ld (ix+7),a
        ld a,G_OPEN+1
        jr 1F
4:      cp G_CYCLE
        jr c,1F
        call rand               ; risen: stay up a random while
        and 62
        jr 1F
3:      cp G_CYCLE
        jr c,1F
        xor a
1:      ld (ix+2),a
.state: ld a,(ix+2)
        call gfxstate
        cp (ix+3)
        jr z,.mask
        ld (ix+3),a
        ld (ix+5),1
        ld (ix+6),1
        ld c,BGPAGE
        call drawgate
.mask:  ld a,(ix+3)
        cp 3
        ld a,0
        jr nz,1F
        inc a                   ; open
1:      cp (ix+4)
        jr z,.next
        ld (ix+4),a
        call maskgate
.next:  ld de,GSIZE
        add ix,de
        pop bc
        dec b
        jp nz,.g
        ret

; NZ if any car's centre is inside gate IY's hold box
carnear:
        push ix
        ld ix,cars
        ld b,NCARS
.c:     ld a,(ix+C_ACTIVE)
        or a
        jr z,.n
        ld a,(ix+C_X+1)
        cp (iy+9)
        jr c,.n
        ld c,a
        ld a,(iy+11)
        cp c
        jr c,.n
        ld a,(ix+C_Y+1)
        cp (iy+10)
        jr c,.n
        ld c,a
        ld a,(iy+12)
        cp c
        jr c,.n
        pop ix
        or 1
        ret
.n:     ld de,CARSIZE
        add ix,de
        djnz .c
        pop ix
        xor a
        ret

; draw gate IY's graphics state (IX+3) into page C
drawgate:
        ld a,c
        out (HMPR),a
        ld l,(iy+2)             ; size of one state = w*h
        ld h,0
        ld e,(iy+3)
        call mul8
        ld a,(ix+3)
        ld b,a
        ex de,hl                ; DE = state size
        push iy
        pop hl
        ld bc,16
        add hl,bc
        ld b,a
        inc b
        jr .st
.sk:    add hl,de
.st:    djnz .sk                ; HL -> graphics for this state
        ld a,(iy+1)             ; destination row
        ld c,(iy+0)
        ld b,(iy+2)
        ld e,(iy+3)
        jp blitrect

; write gate IY's mask state (IX+4) into the mask page
maskgate:
        ld a,MASKPAGE
        out (HMPR),a
        ld l,(iy+2)
        ld h,0
        ld e,(iy+3)
        call mul8
        add hl,hl
        add hl,hl               ; 4 graphics states
        push iy
        pop de
        add hl,de
        ld de,16
        add hl,de               ; -> shut mask
        ld a,(ix+4)
        or a
        jr z,1F
        push hl
        ld l,(iy+6)
        ld h,0
        ld e,(iy+7)
        call mul8
        pop de
        add hl,de               ; -> open mask
1:      ld a,(iy+5)
        ld c,(iy+4)
        ld b,(iy+6)
        ld e,(iy+7)
        jp blitrect

; HL = L * E (both small)
mul8:   ld d,0
        ld a,l
        ld hl,0
        or a
        ret z
        ld b,a
1:      add hl,de
        djnz 1B
        ret

; copy a B bytes x E rows block from HL to row A, byte column C of the page in C/D
blitrect:
        push hl
        ld h,a
        ld l,0
        srl h
        rr l
        ld a,c
        add a,l
        ld l,a
        set 7,h
        ex de,hl                ; DE = destination, L = rows
        ld a,l
        pop hl
.r:     push af
        push bc
        push de
        ld c,b
        ld b,0
        ldir
        pop de
        ex de,hl
        ld bc,128
        add hl,bc
        ex de,hl
        pop bc
        pop af
        dec a
        jr nz,.r
        ret

; after erasing: gates whose look changed, into the back buffer
gatescreens:
        ld a,(ngates)
        or a
        ret z
        ld b,a
        ld ix,gstate
.g:     push bc
        ld a,(backpage)
        cp SCR0
        ld a,(ix+5)
        jr z,1F
        ld a,(ix+6)
1:      or a
        jr z,.n
        ld a,(backpage)
        cp SCR0
        jr nz,2F
        ld (ix+5),0
        jr 3F
2:      ld (ix+6),0
3:      ld l,(ix+0)
        ld h,(ix+1)
        push hl
        pop iy
        ld a,(backpage)
        ld c,a
        call drawgate
.n:     ld de,GSIZE
        add ix,de
        pop bc
        djnz .g
        ret

; ---------------------------------------------------------------------------
; car-to-car bumps: every pair of cars on the same level
bumpcars:
        ld ix,cars
        ld b,NCARS-1
.i:     push bc
        push ix
        pop iy
.j:     ld de,CARSIZE
        add iy,de
        push bc
        call bump1
        pop bc
        djnz .j
        ld de,CARSIZE
        add ix,de
        pop bc
        djnz .i
        ret

; IX, IY = two cars
bump1:  ld a,(ix+C_CRASH)       ; wrecks and carried cars don't collide
        or (iy+C_CRASH)
        ret nz
        ld a,(ix+C_LEVEL)
        cp (iy+C_LEVEL)
        ret nz
        ld c,0                  ; bit 0: IY is left of IX, bit 1: IY is above IX
        ld a,(iy+C_X+1)
        sub (ix+C_X+1)
        jr nc,1F
        neg
        set 0,c
1:      cp 9
        ret nc
        ld d,a                  ; |dx|
        ld a,(iy+C_Y+1)
        sub (ix+C_Y+1)
        jr nc,1F
        neg
        set 1,c
1:      cp 9
        ret nc
        ld e,a                  ; |dy|
        ld h,high squares
        ld l,d
        ld a,(hl)
        ld l,e
        add a,(hl)
        cp 81                   ; closer than 9 pixels?
        ret nc
        ld a,d
        cp e
        jr c,.yaxis
; mostly side by side: work along x
.xaxis: ld l,(iy+C_VX)          ; relative velocity = IY.vx - IX.vx
        ld h,(iy+C_VX+1)
        ld e,(ix+C_VX)
        ld d,(ix+C_VX+1)
        or a
        sbc hl,de
        bit 0,c
        call nz,negate          ; measured towards IY
        bit 7,h                 ; closing?
        jr z,.xpush
        ld l,(iy+C_VX)          ; swap the x speeds
        ld h,(iy+C_VX+1)
        ld (ix+C_VX),l
        ld (ix+C_VX+1),h
        ld (iy+C_VX),e
        ld (iy+C_VX+1),d
        call slowboth
.xpush: ld de,64                ; ease them apart
        bit 0,c
        jr z,1F
        ld de,-64
1:      ld l,(iy+C_VX)
        ld h,(iy+C_VX+1)
        add hl,de
        ld (iy+C_VX),l
        ld (iy+C_VX+1),h
        ld l,(ix+C_VX)
        ld h,(ix+C_VX+1)
        or a
        sbc hl,de
        ld (ix+C_VX),l
        ld (ix+C_VX+1),h
        ret
; mostly nose to tail (vertically): work along y
.yaxis: ld l,(iy+C_VY)
        ld h,(iy+C_VY+1)
        ld e,(ix+C_VY)
        ld d,(ix+C_VY+1)
        or a
        sbc hl,de
        bit 1,c
        call nz,negate
        bit 7,h
        jr z,.ypush
        ld l,(iy+C_VY)
        ld h,(iy+C_VY+1)
        ld (ix+C_VY),l
        ld (ix+C_VY+1),h
        ld (iy+C_VY),e
        ld (iy+C_VY+1),d
        call slowboth
.ypush: ld de,64
        bit 1,c
        jr z,1F
        ld de,-64
1:      ld l,(iy+C_VY)
        ld h,(iy+C_VY+1)
        add hl,de
        ld (iy+C_VY),l
        ld (iy+C_VY+1),h
        ld l,(ix+C_VY)
        ld h,(ix+C_VY+1)
        or a
        sbc hl,de
        ld (ix+C_VY),l
        ld (ix+C_VY+1),h
        ret

; both cars lose a quarter of their speed
slowboth:
        ld a,(ix+C_AI)          ; a knock, when a player's car's in it (and
        and (iy+C_AI)           ;  the music's off)
        jr nz,1F
        push bc
        push de
        push hl
        ld hl,sfxbump
        ld a,1
        call rsfx
        pop hl
        pop de
        pop bc
1:      ld l,(ix+C_SPEED)
        ld h,(ix+C_SPEED+1)
        call .q
        ld (ix+C_SPEED),l
        ld (ix+C_SPEED+1),h
        ld l,(iy+C_SPEED)
        ld h,(iy+C_SPEED+1)
        call .q
        ld (iy+C_SPEED),l
        ld (iy+C_SPEED+1),h
        ret
.q:     ld d,h
        ld e,l
        srl d
        rr e
        srl d
        rr e
        or a
        sbc hl,de
        ret

; ---------------------------------------------------------------------------
; lap counter for player 1; race end after LAPS
raceend:
        ld a,(finished)
        or a
        jr nz,.counting
        ld a,(finorder)         ; the winner's home: the rest get a while
        or a
        ret z
        ld a,1
        ld (finished),a
        ld hl,ENDWAIT
        ld (endtimer),hl
        ret
.counting:
        ld a,(finorder)         ; everyone home: no need to wait
        cp NCARS
        jr nc,.over
        ld hl,(endtimer)
        dec hl
        ld (endtimer),hl
        ld a,h
        or l
        ret nz
.over:  ld a,(escok)            ; (the demo: back to the menu)
        cp 2
        jp z,demoend
        ld a,(humans)           ; (who was still in: the game over car)
        ld (lasthum),a
        call between
        ld a,(humans)           ; nobody left in: game over (high scores,
        or a                    ;  then the title)
        jp z,gameover
        ld a,(track)
        inc a
        and 7
        jr nz,1F
        ld hl,gloop             ; round to track 1 again: harder
        inc (hl)
        jr nz,1F
        dec (hl)
1:      di
        call loadtrack
        ei
        ret


; ---------------------------------------------------------------------------
; F9: toggle self-driving for car 1 (test builds)
        IFDEF F9KEY
f9key:  ld bc,0xfbf9
        in a,(c)
        bit 7,a
        ld hl,f9was
        jr nz,.up
        ld a,(hl)
        or a
        ret nz                  ; still held
        ld (hl),1
        ld a,(autopilot)
        xor 1
        ld (autopilot),a
        ld (cars+C_AI),a
        ret
.up:    ld (hl),0
        ret
        ENDIF

; computer driver: steer for the next waypoint on this track's route
aidrive:
        ld a,MASKPAGE           ; (its angle table lives there)
        out (HMPR),a
        ld a,(ticks)            ; every 32 frames: has it got anywhere?
        and 31
        jr nz,.nochk
        ld a,(ix+C_X+1)
        sub (ix+C_PX)
        call absa
        ld b,a
        ld a,(ix+C_Y+1)
        sub (ix+C_PY)
        call absa
        add a,b
        ld c,a
        ld a,(ix+C_X+1)
        ld (ix+C_PX),a
        ld a,(ix+C_Y+1)
        ld (ix+C_PY),a
        ld a,c
        cp 4
        jr nc,.nochk
        ld a,(ix+C_REV)
        or a
        jr z,.unstk             ; going nowhere (pinned on a wall): back off
.nochk: ld a,(ix+C_REV)         ; stuck against a wall for a while? back off
        or a
        jr nz,.nost
        ld a,(ix+C_SPIN)
        or a
        jr nz,.nost
        ld hl,(speed)
        ld de,160
        or a
        sbc hl,de
        jr nc,.moving
        inc (ix+C_STUCK)
        ld a,(ix+C_STUCK)
        cp 30
        jr c,.nost
.unstk: ld (ix+C_REV),14
        ld a,(ix+C_SHORT)       ; and aim back along the route a little
        or a
        jr nz,.moving
        ld a,(wpidx)
        sub 2
        jr nc,1F
        ld hl,wpcount
        add a,(hl)
1:      ld (wpidx),a
        ifndef NOSEEN
        ld a,1                  ; (and somewhere it can actually see)
        ld (unstuck),a
        endif
.moving:
        ld (ix+C_STUCK),0
.nost:  ld a,(track)            ; this car's own route (in the mask page)
        add a,a
        add a,a
        add a,(ix+C_INDEX)
        add a,a
        ld l,a
        ld h,0
        ld de,AIRT
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)               ; DE -> count, then x,y pairs
        ld a,(de)
        ld (wpcount),a
        inc de
        ld (wplist),de
        ld a,(unstuck)          ; just backed off a wall: if the point it's
        or a                    ;  after is behind a wall, go further back
        jr z,2F
        xor a
        ld (unstuck),a
        ld a,(ix+C_SHORT)
        or a
        jr nz,2F
        ld b,16
1:      push bc
        call wpseen
        pop bc
        jr z,2F
        ld a,(wpidx)
        sub 1
        jr nc,3F
        ld a,(wpcount)
        dec a
3:      ld (wpidx),a
        djnz 1B
2:      ld a,(cur+C_AI)         ; a player's car just taken over: pick up
        cp 2                    ;  the route where it is
        jr nz,2F
        inc a
        ld (cur+C_AI),a
        ld (ix+C_SHORT),0
        call nearestwp
2:      xor a
        ld (onshort),a
        ld (shortdone),a
        ld a,(ix+C_SHORT)
        or a
        call z,checkshort
        ld a,(ix+C_SHORT)
        or a
        call nz,useshort
        ; target offset; move on when close, or when the next one is nearer
        call wpdelta            ; B = dx, C = dy (signed), for wpidx
        call absmax
        cp 12
        jr c,.next
        push bc
        ld (dist0),a
        ld a,(wpidx)
        push af
        call wpinc
        call wpdelta
        call absmax
        ld e,a
        pop af
        ld (wpidx),a
        pop bc
        ld a,(dist0)
        cp e
        jr c,.steer             ; current one is nearer: keep it
        jr z,.steer
.next:  call wpinc
        call wpdelta
.steer: ld a,b
        ld (tdx),a
        ld a,c
        ld (tdy),a
        ld a,RESPAGE            ; (a car close ahead: aim off to one side)
        out (HMPR),a
        call avoid
        ld a,MASKPAGE
        out (HMPR),a
        ; shrink (dx,dy) into -16..15 keeping its direction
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
        add a,16                ; row 0-31
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; *32
        ld a,b
        add a,16
        ld e,a
        ld d,0
        add hl,de
        ld de,atantab
        add hl,de
        ld a,(angle)
        ld b,a
        ld a,(hl)
        sub b                   ; A = turn needed (signed)
        ld (tdiff),a
        ld c,0
        cp 3
        jp m,1F                 ; < 3
        set 0,c                 ; turn left
        jr .acc
1:      cp -2
        jp p,.acc               ; >= -2: dead ahead
        set 1,c                 ; turn right
.acc:   ld a,(tdiff)            ; accelerate unless it's a sharp turn at speed
        or a
        jp p,1F
        neg
1:      cp 40
        jr c,.gas
        ld hl,(speed)
        ld de,250
        or a
        sbc hl,de
        jr nc,.done
.gas:   set 2,c
.done:  ld a,(tdiff)            ; close waypoint well behind us? move on
        add a,80
        cp 160
        jr c,.done2
        push bc
        ld a,(tdx)
        ld b,a
        ld a,(tdy)
        ld c,a
        call absmax
        pop bc
        cp 28
        jr nc,.done2
        push bc
        call wpinc
        pop bc
.done2: push bc                  ; (after the race the main loop holds it to
        call endshort           ;  FINSP)
        pop bc
        ld a,c
        ld (input),a
        ret

wpinc:  ld a,(wpcount)
        ld b,a
        ld a,(wpidx)
        inc a
        cp b
        jr c,1F
        ld a,(onshort)          ; end of a shortcut: stay on its last point
        or a
        jr z,2F
        ld a,1
        ld (shortdone),a
        ld a,b
        dec a
        jr 1F
2:      xor a
1:      ld (wpidx),a
        ret

; HL -> this track's shortcut list, A = how many
scfirst:
        ld a,(track)
        add a,a
        ld l,a
        ld h,0
        ld de,sctab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(hl)
        inc hl
        ret

; HL -> the next shortcut entry after the one at HL (5 + 2n bytes)
scnext: push de
        ld de,4
        add hl,de
        ld a,(hl)
        add a,a
        inc a
        ld e,a
        ld d,0
        add hl,de
        pop de
        ret

; HL -> shortcut entry A
scget:  push af
        call scfirst
        pop af
        or a
        ret z
        ld b,a
1:      call scnext
        djnz 1B
        ret

; DE -> state entry of gate A (pointer, timer, shown state, ...)
gatest: ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl               ; *GSIZE (8)
        ld de,gstate
        add hl,de
        ex de,hl
        ret

; on the main route: take a shortcut starting here if its gate is open
; with time to spare
checkshort:
        call scfirst
        or a
        ret z
        ld b,a
        ld c,0
.s:     inc hl
        ld a,(wpidx)            ; (heading for its first waypoint, or the
        cp (hl)                 ;  one before)
        jr z,1F
        inc a
        cp (hl)
1:      dec hl
        jr nz,.no
        push hl
        push bc
        ld a,(hl)
        call gatest
        inc de
        inc de
        ld a,(de)               ; timer
        cp G_CLOSE-25
        jr nc,.shut
        inc de
        ld a,(de)               ; shown state
        cp 3
        jr nz,.shut
        pop bc
        pop hl
        ld a,c
        inc a
        ld (ix+C_SHORT),a
        ld (ix+C_SWP),0
        ret
.shut:  pop bc
        pop hl
.no:    call scnext
        inc c
        djnz .s
        ret

; on a shortcut: follow it, or give up if its gate shut before we got there
useshort:
        ld a,(ix+C_SHORT)
        dec a
        call scget
        push hl
        ld a,(hl)
        call gatest
        inc de
        inc de
        inc de
        ld a,(de)
        pop hl
        cp 3
        jr z,.go
        inc hl
        inc hl
        inc hl
        ld a,(hl)               ; waypoint at the gate
        dec hl
        dec hl
        dec hl
        cp (ix+C_SWP)
        jr c,.go                ; already past it
        ld (ix+C_SHORT),0       ; give up: back to the nearest main waypoint
        jr nearestwp
.go:    inc hl
        inc hl
        inc hl
        inc hl
        ld a,(hl)
        ld (wpcount),a
        inc hl
        ld (wplist),hl
        ld a,(wpidx)
        ld (savedwp),a
        ld a,(ix+C_SWP)
        ld (wpidx),a
        ld a,1
        ld (onshort),a
        ret

; after steering on a shortcut: remember progress, rejoin when done
endshort:
        ld a,(onshort)
        or a
        ret z
        ld a,(wpidx)
        ld (ix+C_SWP),a
        ld a,(savedwp)
        ld (wpidx),a
        ld a,(shortdone)
        or a
        ret z
        ld a,(ix+C_SHORT)
        dec a
        call scget
        inc hl
        inc hl
        ld a,(hl)               ; rejoin waypoint
        ld (wpidx),a
        ld (ix+C_SHORT),0
        ret

; wpidx = nearest main route waypoint
nearestwp:
        xor a
        ld (wpidx),a
        ld a,255
        ld (dist0),a
        xor a
.n:     push af
        ld (wpidx),a
        call wpdelta
        call absmax
        ld hl,dist0
        cp (hl)
        jr nc,1F
        ld (hl),a
        pop af
        ld (savedwp),a
        push af
1:      pop af
        inc a
        ld hl,wpcount
        cp (hl)
        jr c,.n
        ld a,(savedwp)
        ld (wpidx),a
        ret

; Z if there's no wall on the straight line from the car to waypoint wpidx
; (mask page in)
wpseen: call wpdelta
        ld a,b                  ; steps of 1/16 of the way, 8.8
        call .s16
        ld (wsx),hl
        ld a,c
        call .s16
        ld (wsy),hl
        ld a,(posx+1)
        ld h,a
        ld l,128
        ld (wpx),hl
        ld a,(posy+1)
        ld h,a
        ld (wpy),hl
        ld b,15
.l:     push bc
        ld hl,(wpx)
        ld de,(wsx)
        add hl,de
        ld (wpx),hl
        ld b,h
        ld hl,(wpy)
        ld de,(wsy)
        add hl,de
        ld (wpy),hl
        ld c,h
        call maskat
        pop bc
        or a
        jr z,.wall
        djnz .l
        xor a
        ret
.wall:  inc a                   ; (NZ)
        ret
.s16:   ld l,a                  ; HL = A (signed) * 16
        rla
        sbc a,a
        ld h,a
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ret
wsx:    dw 0
wsy:    dw 0
wpx:    dw 0
wpy:    dw 0
unstuck: db 0

; B = target x - car x, C = target y - car y for waypoint wpidx
wpdelta:
        ld a,(wpidx)
        ld l,a
        ld h,0
        add hl,hl
        ld de,(wplist)
        add hl,de
        ld a,(posx+1)
        ld b,a
        ld a,(hl)
        sub b
        ld b,a
        inc hl
        ld a,(posy+1)
        ld c,a
        ld a,(hl)
        sub c
        ld c,a
        ret

; A = max(|B|, |C|)
absmax: ld a,b
        or a
        jp p,1F
        neg
1:      ld e,a
        ld a,c
        or a
        jp p,1F
        neg
1:      cp e
        ret nc
        ld a,e
        ret

; HL = E (signed) * A (small signed, -4..4)
mulsmall:
        ld hl,0
        ld d,0
        bit 7,e
        jr z,1F
        dec d
1:      or a
        ret z
        jp p,.pos
        neg
        ld b,a
.n:     or a
        sbc hl,de
        djnz .n
        ret
.pos:   ld b,a
.p:     add hl,de
        djnz .p
        ret

; HL = A * E, both signed 8-bit
muls:   ld d,a
        xor e                   ; sign of result
        ld (msign),a
        ld a,d
        or a
        jp p,1F
        neg
1:      ld d,a
        ld a,e
        or a
        jp p,1F
        neg
1:      ld e,a
        ; unsigned D * E -> HL
        ld hl,0
        ld a,d
        ld d,0
        ld b,8
.ml:    add hl,hl
        rla
        jr nc,.nx
        add hl,de
.nx:    djnz .ml
        ld a,(msign)
        bit 7,a
        ret z
        jp negate

; ---------------------------------------------------------------------------
; drawing

; HL = screen address of the car's box (cur), A = pre-shift (0/1)
carbox: ld a,(posy+1)
        sub 8
        ld h,a
        ld l,0
        srl h
        rr l
        ld a,(posx+1)
        sub 8
        ld c,a
        srl a
        add a,l
        ld l,a
        set 7,h
        ld a,c
        and 1
        ret

; IX = car record: HL -> its saved screen address for the back buffer
oldslot:
        push ix
        pop hl
        ld de,C_OLD0
        ld a,(backpage)
        cp SCR0
        jr z,1F
        ld de,C_OLD1
1:      add hl,de
        ret

; Each screen keeps a list of the cars drawn into it, in order. Erasing
; puts back what was saved under each one, last-drawn first.
eraseall:
        ld a,(backpage)
        out (HMPR),a
        call drawnlist
        ld a,(hl)
        or a
        ret z
        ld (hl),0               ; list empty again
        ld b,a
        ld e,a
        ld d,0
        add hl,de               ; last entry
.e:     push bc
        push hl
        ld a,(hl)
        call carix
        call erase1
        pop hl
        pop bc
        dec hl
        djnz .e
        ret

; HL -> draw list for the back buffer
drawnlist:
        ld hl,drawn0
        ld a,(backpage)
        cp SCR0
        ret z
        ld hl,drawn1
        ret

; IX = record of car A
carix:  ld ix,cars
        or a
        ret z
        ld b,a
        ld de,CARSIZE
1:      add ix,de
        djnz 1B
        ret

; put back what was under car IX in the back buffer
; draw all active cars on level A
drawlevel:
        ld (.lv+1),a
        ld a,(backpage)
        out (HMPR),a
        ld ix,cars
        ld b,NCARS
.d:     push bc
        ld a,(ix+C_ACTIVE)
        or a
        jr z,.nx
        ld a,(ix+C_CRASH)       ; (blown up, or waiting for the helicopter)
        dec a
        cp 2
        jr c,.nx
        ld a,(ix+C_LEVEL)
.lv:    cp 0
        jr nz,.nx
        or a                    ; under the bridge level: at a bridge? right
        jr nz,1F                ;  under its deck: then not drawn at all
        call cvscan             ;  (nor covered)
        ld c,a
        ld a,(ix+C_INDEX)
        ld e,a
        ld d,0
        ld hl,cvflag
        add hl,de
        ld (hl),c
        ld a,(backpage)
        out (HMPR),a
        ld a,c
        cp 2
        jr z,.nx
1:      call draw1
.nx:    ld de,CARSIZE
        add ix,de
        pop bc
        djnz .d
        ret

; draw car in cur (record IX) into the back buffer, saving what's under it
draw1:  ld a,(ix+C_Y+1)          ; box corner: (x-8, y-8)
        sub 8
        ld h,a
        ld l,0
        srl h
        rr l
        ld a,(ix+C_X+1)
        sub 8
        ld c,a
        srl a
        add a,l
        ld l,a
        set 7,h
        ld a,c
        and 1
        ld (dshift),a
        ld (daddr),hl
        ld a,(ix+C_ANGLE)
        call framefor
        add a,a
        ld hl,dshift
        add a,(hl)
        add a,a
        ld l,a
        ld h,0
        ld de,sprptrs
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)               ; DE = span data
        ld l,(ix+C_SAVE)
        ld h,(ix+C_SAVE+1)
        ld a,(backpage)
        cp SCR0
        jr nz,.s1
        ld (ix+C_OSP0),e
        ld (ix+C_OSP0+1),d
        push hl
        ld hl,(daddr)
        ld (ix+C_OLD0),l
        ld (ix+C_OLD0+1),h
        pop hl
        jr .s2
.s1:    ld (ix+C_OSP1),e
        ld (ix+C_OSP1+1),d
        push hl
        ld hl,(daddr)
        ld (ix+C_OLD1),l
        ld (ix+C_OLD1+1),h
        pop hl
        push de
        ld de,SAVEMAX
        add hl,de
        pop de
.s2:    push hl
        exx
        pop de                  ; DE' = save area
        exx
        call drawnlist          ; add to this screen's list
        inc (hl)
        ld a,(hl)
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(ix+C_INDEX)
        ld (hl),a
        ld h,(ix+C_TAB)         ; H = mask table, H+1 = colour table
        push iy
        ld a,(de)               ; rows
        inc de
        or a
        jr z,.out
        ld iyl,a
.row:   ld bc,(daddr)           ; BC = screen position of this row
        ld a,(de)
        inc de
        add a,c
        ld c,a
        ld a,(de)
        inc de
        adc a,b
        ld b,a
        ld a,(de)               ; count
        inc de
        exx
        ld b,a
        exx
.byte:  ld a,(de)               ; sprite byte
        inc de
        ld l,a
        ld a,(bc)               ; what's on screen...
        exx
        ld (de),a               ; ...is saved
        inc de
        exx
        and (hl)                ; transparency mask
        inc h
        or (hl)                 ; car colours
        dec h
        ld (bc),a
        inc bc
        exx
        dec b
        exx
        jr nz,.byte
        dec iyl
        jr nz,.row
.out:   pop iy
        ret

; ---------------------------------------------------------------------------
; Bridge pieces back over the cars (the work itself, cvcar, runs from the
; spare top of the screen being drawn: covcode.asm)
; car IX and the bridges: A = 0 nowhere near one, 1 at one (draw it, then
; cover it), 2 right under a deck - every point of it on the road beneath
; (out of sight: not drawn, nor covered). Its box against each bridge
; piece's first, then the mask under its centre and body corners. (Leaves
; the mask page in.)
cvscan: ld a,(ix+C_X+1)         ; box: byte column, top row (9 x 16)
        sub 8
        srl a
        ld d,a
        ld a,(ix+C_Y+1)
        sub 8
        ld e,a
        ld hl,coverbuf
        ld a,(hl)
        or a
        ret z
        inc hl
        ld b,a
.p:     ld a,(hl)               ; (bridge pieces only)
        or a
        jr nz,.n
        inc hl
        ld a,d                  ; x: box end > piece x, box x < piece end
        add a,9
        cp (hl)
        jr c,.n0
        jr z,.n0
        inc hl
        inc hl
        ld a,(hl)
        dec hl
        dec hl
        add a,(hl)
        ld c,a
        ld a,d
        cp c
        jr nc,.n0
        inc hl                  ; y the same
        ld a,e
        add a,16
        cp (hl)
        jr c,.n1
        jr z,.n1
        inc hl
        inc hl
        ld a,(hl)
        dec hl
        dec hl
        add a,(hl)
        ld c,a
        ld a,e
        cp c
        jr c,.near
        jr .n1
.n0:    inc hl
.n1:    dec hl                  ; back to the flag
        dec hl
.n:     push de
        ld de,5
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        add hl,de
        pop de
        djnz .p
        xor a
        ret
.near:  ld a,(track)            ; (track 2's 'bridge' is the jump: the road
        cp 1                    ;  under its gap is open to see)
        ld a,1
        ret z
        ld a,MASKPAGE           ; at a bridge: under it, or right under?
        out (HMPR),a
        ld hl,cvpts
        ld de,5*256             ; D points, E how many on the deck
1:      ld a,(ix+C_X+1)
        add a,(hl)
        ld b,a
        inc hl
        ld a,(ix+C_Y+1)
        add a,(hl)
        ld c,a
        inc hl
        push hl
        push de
        call maskat
        pop de
        pop hl
        cp Z_CROSS
        jr nz,2F
        inc e
2:      dec d
        jr nz,1B
        ld a,e
        cp 5
        ld a,2
        ret z
        dec a
        ret
cvpts:  db 0,0, -7,-7, 7,-7, -7,7, 7,7

; overhead pieces (signs) over every car
coverover:
        ld a,1
        ld (cvmode),a
        ld a,(coverbuf)
        or a
        ret z
        ld ix,cars
        ld b,NCARS
.c:     push bc
        ld a,(ix+C_ACTIVE)
        or a
        call nz,cvcar
        ld de,CARSIZE
        add ix,de
        pop bc
        djnz .c
        ret

; (its variables)
cvmode:  db 0
cvn:     db 0
cvbx:    db 0
cvby:    db 0
cvpx:    db 0
cvpy:    db 0
cvpw:    db 0
cvph:    db 0
cvpw2:   db 0
cvdata:  dw 0
cvspan:  dw 0
cvbase:  dw 0
cvrows:  db 0
cvcnt:   db 0
cvnext:  dw 0
cvscr:   dw 0
cvcol:   db 0
cvc0:    db 0
cvn2:    db 0
cvlrow:  db 0
cvflag:  ds NCARS
cvprod:  dw 0

; ---------------------------------------------------------------------------
vbl:      db 0
ticks:    db 0
clock:    dw 0
        IFDEF JTEST
jtdone: db 0
        ELSE
        IFDEF JTW
jtdone: db 0
        ENDIF
        ENDIF
        IFDEF STK
stkdone: db 0
        ENDIF
        IFDEF FRSTATS
lastticks: db 0
frstats:  dw 0,0,0,0          ; loops taking 0,1,2,3+ frames
        ENDIF
backpage: db SCR1
track:    db 0
finished: db 0
endtimer: dw 0
lzend:    dw 0
gridptr:  dw 0
newangle: db 0
tframe:   db 0
count:    db 0
rows:     db 0
ngates:   db 0
onshort:  db 0
shortdone: db 0
savedwp:  db 0
scptr:    dw 0
ebase:    dw 0
newx:     dw 0
newy:     dw 0
pflag:    db 0
cplist:   dw 0
tcol:     db 0
tnx:      db 0
tny:      db 0
        IFDEF F9KEY
f9was:    db 0
autopilot: db 0
        ENDIF
dcount:   db 0                  ; the menu left alone this many times
wpcount:  db 0
wplist:   dw 0
dist0:    db 0
headx:    db 0
heady:    db 0
t1:       dw 0
cross:    dw 0
dot:      dw 0
msign:    db 0
tdiff:    db 0
tdx:      db 0
tdy:      db 0

        include "hazcode.asm"
        include "hudcode.asm"
        include "scrx.inc"
        include "objcode.asm"
        include "crashcode.asm"
        include "rescode.asm"
        include "inputcode.asm"
        include "musiccode.asm"
        include "resx.inc"
        include "upgx.inc"
        include "selx.inc"
        include "airoutes.inc"
titlepal: incbin "titlepal.bin"
        include "titlelz.inc"
titlelz: db WINPAGE         ; (a packed copy in the spare top of the winner's page)
        dw 0x6010,TITLELZLEN
escok:  db 0
        include "hazards.inc"

; tables kept in the spare top of the mask page (copied there at boot): the
; physics and the computer drivers use them with the mask page in
walltab  equ 0xe000             ; wall rules (3 x 16)
dirtab   equ 0xe100             ; 256 x-dirs, 256 y-dirs
atantab  equ 0xe300             ; 32x32 angles to (dx,dy)
shapetab equ 0xe700             ; car outlines
        include "carspans.inc"
cars:     ds CARSIZE*NCARS
        include "bgx.inc"
        include "trackdata.inc"  ; (here, after the aligned tables, to keep
        include "waypoints.inc"  ;  the code below them)
savebuf:  ds SAVEMAX*2*NCARS
buf2k:    ds 512
gatebuf:  ds 3940               ; (gatebuf and workbuf hold the overlays
workbuf:  ds 5760-TIMING*192     ;  between races, and packed data at load time) / bridge covers in a race
WORKEND   equ workbuf+5760+TIMING*0x4000   ; (test timing builds: overlays unchecked)
coverbuf  equ workbuf
codeend:
        if TIMING
        assert codeend < 0x7fd0         ; (test build: less stack)
        else
        IFDEF FRSTATS
        assert codeend < 0x7f80         ; (test build: less stack)
        ELSE
        IFDEF HUMANAI
        assert codeend < 0x7f80         ; (test build: less stack)
        ELSE
        assert codeend < 0x7f00         ; (256 bytes of stack above)
        ENDIF
        ENDIF
        endif
        ds 0x8000-$

; ---------------------------------------------------------------------------
; the overlay: results and upgrades, run between races from gatebuf
        OUTPUT "screens.bin"
        org gatebuf
scrbase:
        include "screens.asm"
scrend:
        assert scrend <= WORKEND
        OUTEND

; start up only, run from savebuf
        OUTPUT "init.bin"
        org savebuf
        include "initcode.asm"
initend:
        assert initend <= savebuf+SAVEMAX*2*NCARS
        OUTEND

; the high scores, at game over
        OUTPUT "hisc.bin"
        org gatebuf
        include "hisccode.asm"
hiscend:
        assert hiscend <= WORKEND
        assert hiscend-gatebuf <= 0x10000-0xE010
        OUTEND

; the bridge covers, run from the spare top of both race screens (between
; the tornado's code and SCRX; copied there at start up)
        OUTPUT "cover.bin"
        org 0xEA48
        include "covcode.asm"
covend:
        assert covend <= SCRX           ; (SCRX, then the effects' and the
                                        ;  helicopter's save areas, OSAVE..)
        OUTEND

; more of it (the loops over the cars, and the engine note's speed), in the
; screens' spare bytes after the palette
        OUTPUT "cover2.bin"
        org 0xE010
; bridge pieces over every car on the lower level
coverall:
        IFDEF NOCOV
        ret
        ENDIF
        xor a
        ld (cvmode),a
        ld a,(coverbuf)
        or a
        ret z
        ld ix,cars
        ld b,NCARS
.c:     push bc
        ld a,(ix+C_ACTIVE)
        or a
        jr z,.nx
        ld a,(ix+C_LEVEL)
        or a
        jr nz,.nx
        ld a,(ix+C_INDEX)       ; (only a car at a bridge needs it, and one
        ld e,a                  ;  right under the deck wasn't drawn)
        ld d,0
        ld hl,cvflag
        add hl,de
        ld a,(hl)
        cp 1
        call z,cvcar
.nx:    ld de,CARSIZE
        add ix,de
        pop bc
        djnz .c
        ret


; the engine note (music off): the quickest player's car still racing,
; for the interrupt to play (it lets the note go if this stops coming)
engset: ld ix,cars
        ld hl,0
        ld b,NCARS
.c:     ld a,(ix+C_AI)
        or a
        jr nz,.n
        ld a,(ix+C_ACTIVE)
        or a
        jr z,.n
        ld a,(ix+C_CRASH)
        or a
        jr nz,.n
        ld e,(ix+C_SPEED)
        ld d,(ix+C_SPEED+1)
        bit 7,d
        jr nz,.n
        push hl
        or a
        sbc hl,de
        pop hl
        jr nc,.n
        ex de,hl
        inc hl                  ; (0 means none: a car sitting still idles)
.n:     ld de,CARSIZE
        add ix,de
        djnz .c
        ld (engspd),hl
        ld a,3
        ld (englive),a
        ret

; (put back what a car's sprite covered: run with the screen paged in)
erase1: ld e,(ix+C_SAVE)
        ld d,(ix+C_SAVE+1)
        ld a,(backpage)
        cp SCR0
        jr nz,.b1
        ld l,(ix+C_OSP0)
        ld h,(ix+C_OSP0+1)
        push hl
        pop iy
        ld l,(ix+C_OLD0)
        ld h,(ix+C_OLD0+1)
        jr .go
.b1:    ld hl,SAVEMAX
        add hl,de
        ex de,hl
        ld l,(ix+C_OSP1)
        ld h,(ix+C_OSP1+1)
        push hl
        pop iy
        ld l,(ix+C_OLD1)
        ld h,(ix+C_OLD1+1)
.go:    ld b,h
        ld c,l                  ; BC = where it was drawn
        push iy
        pop hl                  ; HL = its span data
        ld a,(hl)               ; rows
        inc hl
        or a
        ret z
        ld ixl,a
        push de
        exx
        pop hl                  ; HL' = saved bytes
        exx
.row:   ld a,(hl)               ; screen position of this row
        inc hl
        add a,c
        ld e,a
        ld a,(hl)
        inc hl
        adc a,b
        ld d,a
        ld a,(hl)               ; byte count
        inc hl
        push de
        exx
        pop de
        ld c,a
        ld b,0
        ldir                    ; put them back
        exx
        add a,l                 ; skip the sprite bytes
        ld l,a
        jr nc,1F
        inc h
1:      dec ixl
        jr nz,.row
        ret

cov2end:
        assert cov2end <= 0xE100
        OUTEND

; in the results page's spare top (after RESX): the computer's improvements
; at the start of each race, and its rubber banding (every other frame).
; (Not in the screens' spare tops: a car or the helicopter right at the top
; of the track wraps round into their last rows when drawn.)
        OUTPUT "upper.bin"
        org 0xFA00
; the computer's cars get better each time round (top speed and
; acceleration, up to the fifth time), and keep up a little with the
; players' upgrades: half the top speed (12 a level of the best player's)
; and half the acceleration (1 a level)
AIUPSP   equ 15
AIFOLLOW equ 12
aibonus:
        ld hl,upgrades          ; the best traction: the computer's the same
        ld b,NCARS
        ld c,0
1:      ld a,(hl)
        cp c
        jr c,2F
        ld c,a
2:      inc hl
        inc hl
        inc hl
        djnz 1B
        ld ix,cars
        ld b,NCARS
1:      ld a,(ix+C_AI)
        or a
        jr z,2F
        ld (ix+C_GRIP),c
2:      ld de,CARSIZE
        add ix,de
        djnz 1B
        ld hl,upgrades+1        ; the best upgrades: top speed D, acceleration E
        ld de,0
        ld b,NCARS
1:      ld a,(hl)
        cp d
        jr c,2F
        ld d,a
2:      inc hl
        ld a,(hl)
        cp e
        jr c,3F
        ld e,a
3:      inc hl
        inc hl
        djnz 1B
        ld a,(gloop)
        cp 4
        jr c,1F
        ld a,4
1:      ld c,a
        ld a,e                  ; acceleration: 2 a level of the best
        add a,a                 ;  player's, and 1 a time round
        add a,c
        ld e,a                  ; E: acceleration added
        ld a,c                  ; top speed added: 15 a time round...
        add a,a
        add a,a
        add a,a
        add a,a
        sub c
        ld c,a
        ld a,d                  ; ...and 20 a level (a player gets 24)
        add a,a
        add a,a
        add a,d
        add a,a
        add a,a
        add a,c
        ld c,a
        ld a,(track)            ; ...and a little per track, where the
        ld hl,aitrack           ;  computer's lines are slow
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld a,(hl)
        add a,c
        ld c,a                  ; C: top speed added
        ld ix,cars
        ld b,NCARS
.c:     ld a,(ix+C_AI)
        or a
        jr z,.n
        ld a,(ix+C_MAXSP)
        add a,c
        ld (ix+C_MAXSP),a
        jr nc,1F
        inc (ix+C_MAXSP+1)
1:      ld a,(ix+C_ACCEL)
        add a,e
        ld (ix+C_ACCEL),a
.n:     push de
        ld de,CARSIZE
        add ix,de
        pop de
        djnz .c
        ld hl,rbapp             ; (no boosts given yet)
        ld b,2*NCARS
1:      ld (hl),0
        inc hl
        djnz 1B
        ret


; rubber banding: a computer car behind the leading player gets RBSTEP
; more top speed for each checkpoint it's behind, up to RBMAX, and 1 more
; acceleration for each, up to RBACC (and loses them again as it catches
; up). Progress: lap*8 + checkpoint.
RBSTEP   equ 40
RBMAX    equ 200
RBACC    equ 3
rband:  ld ix,cars
        ld bc,NCARS*256         ; C: the best player's progress
        ld d,0                  ; D: any player racing?
.p:     ld a,(ix+C_AI)
        IFDEF RBTEST
        xor a                   ; (test: everyone counts as a player here)
        ENDIF
        or (ix+C_CRASH)
        jr nz,.pn
        ld a,(ix+C_ACTIVE)
        or a
        jr z,.pn
        call .prog
        cp c
        jr c,1F
        ld c,a
1:      ld d,1
.pn:    push de
        ld de,CARSIZE
        add ix,de
        pop de
        djnz .p
        ld ix,cars
        ld hl,rbapp
        ld b,NCARS
.c:     ld e,0                  ; E: the boost it should have
        ld a,(ix+C_AI)
        cp 1
        jr nz,.set
        ld a,d
        or a
        jr z,.set
        ld a,(ix+C_LAP)
        cp LAPS+1
        jr nc,.set
        call .prog
        ld e,a
        ld a,c
        sub e
        ld e,0
        jr c,.set
        jr z,.set
        ld (rbdiff),a
        push bc
        ld b,a
        xor a
1:      add a,RBSTEP
        cp RBMAX
        jr nc,2F
        djnz 1B
        jr 3F
2:      ld a,RBMAX
3:      pop bc
        ld e,a
.set:   push hl                 ; acceleration += new - old
        push de
        ld de,NCARS
        add hl,de
        pop de
        ld a,e                  ; (none if no top speed boost)
        or a
        jr z,1F
        ld a,(rbdiff)
        cp RBACC
        jr c,1F
        ld a,RBACC
1:      ld (rbnew),a
        sub (hl)
        push af
        ld a,(rbnew)
        ld (hl),a
        pop af
        add a,(ix+C_ACCEL)
        ld (ix+C_ACCEL),a
        pop hl
        ld a,e                  ; top speed += new boost - old
        sub (hl)
        ld (hl),e
        push hl
        ld l,a
        ld h,0
        jr nc,1F
        dec h
1:      ld a,(ix+C_MAXSP)
        add a,l
        ld (ix+C_MAXSP),a
        ld a,(ix+C_MAXSP+1)
        adc a,h
        ld (ix+C_MAXSP+1),a
        pop hl
        inc hl
        push de
        ld de,CARSIZE
        add ix,de
        pop de
        djnz .c
        ret
.prog:  ld a,(ix+C_LAP)
        add a,a
        add a,a
        add a,a
        add a,(ix+C_NEXTCP)
        ret
aitrack: db 0,30,10,35,0,0,0,0  ; (tracks 1-8: the computer a little quicker)
rbapp:  ds NCARS                ; top speed boosts given
rbacc:  ds NCARS                ; acceleration boosts given
rbdiff: db 0
rbnew:  db 0

DEMOAFTER equ 1                 ; (times round the menu and high scores first)
; the menu and high scores shown in turn, untouched: a demo race (the
; computer driving all four on a track picked at random). Carry set and A =
; the track then.
demochk:
        ld hl,dcount
        inc (hl)
        ld a,(hl)
        cp DEMOAFTER
        ccf
        ret nc                  ; (NC: not yet)
        call newgame
        xor a
        ld (humans),a
        ld (dcount),a
        ld a,2                  ; (escok 2: the demo)
        ld (escok),a
        ld a,r
        and 7
        scf
        ret

; the demo over (the race run or a key pressed): back to the menu
demoup: xor a
        ld (escok),a
        ld (dcount),a
        call mstop
        ld hl,sfxnone
        call sfxstart
        call blackpal
1:      call anykey             ; (the key let go first)
        jr nz,1B
        ei
        jp init.menu
; computer car: another car close in front (within 24 pixels, less than 12
; to one side of the line it's aiming along)? Aim off away from it, about 27
; degrees, so it goes round instead of shunting it. B,C = the aim (signed),
; changed in place. Not on a shortcut, a bridge or the jump, or backing off.
AVNEAR  equ 30
AVSIDE  equ 16
avoid:  push iy
        call .go
        pop iy
        ret
.go:    ld a,(ix+C_SHORT)
        or (ix+C_LEVEL)
        or (ix+C_REV)
        ret nz
        ld a,b
        ld (avtx),a
        ld a,c
        ld (avty),a
        call absmax             ; (roughly how long the aim is)
        or a
        ret z
        ld (avtm),a
        ld hl,cars
        xor a
.car:   ld (avk),a
        cp (ix+C_INDEX)
        jp z,.nx
        push hl
        pop iy
        ld a,(iy+C_ACTIVE)
        or a
        jp z,.nx
        ld a,(iy+C_CRASH)
        or a
        jp nz,.nx
        ld a,(iy+C_LEVEL)
        cp (ix+C_LEVEL)
        jp nz,.nx
        ld a,(iy+C_X+1)         ; where it is from here
        sub (ix+C_X+1)
        ld (avvx),a
        add a,AVNEAR
        cp 2*AVNEAR+1
        jp nc,.nx
        ld a,(iy+C_Y+1)
        sub (ix+C_Y+1)
        ld (avvy),a
        add a,AVNEAR
        cp 2*AVNEAR+1
        jp nc,.nx
        push hl
        ld a,(avtx)             ; ahead? (aim . offset > 0)
        ld e,a
        ld a,(avvx)
        call muls
        push hl
        ld a,(avty)
        ld e,a
        ld a,(avvy)
        call muls
        pop de
        add hl,de
        bit 7,h
        jr nz,.no
        ld a,h
        or l
        jr z,.no
        ld a,(avtx)             ; which side, how far: aim x offset
        ld e,a
        ld a,(avvy)
        call muls
        push hl
        ld a,(avty)
        ld e,a
        ld a,(avvx)
        call muls
        pop de
        ex de,hl
        or a
        sbc hl,de               ; HL = tx*vy - ty*vx
        ld a,h
        ld (avside),a
        bit 7,h
        jr z,1F
        xor a                   ; |HL|
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
1:      push hl
        ld a,(avtm)             ; against AVSIDE * |aim|
        ld e,a
        ld a,AVSIDE
        call muls
        pop de
        ex de,hl
        or a
        sbc hl,de               ; NC: too far to the side to matter
        jr nc,.no
        pop hl
        ; turn the aim: half of it, plus a quarter of it turned square, away
        ld a,(avtx)
        sra a
        ld b,a
        ld a,(avty)
        sra a
        ld c,a
        ld a,(avty)
        sra a
        sra a
        ld d,a                  ; D = ty/4
        ld a,(avtx)
        sra a
        sra a
        ld e,a                  ; E = tx/4
        ld a,(avside)
        or a
        jp m,2F
        ld a,b                  ; it's to the right: (ty, -tx), to the left
        add a,d
        ld b,a
        ld a,c
        sub e
        ld c,a
        ret
2:      ld a,b                  ; to the left: (-ty, tx)
        sub d
        ld b,a
        ld a,c
        add a,e
        ld c,a
        ret
.no:    pop hl
.nx:    ld de,CARSIZE
        add hl,de
        ld a,(avk)
        inc a
        cp NCARS
        jp c,.car
        ld a,(avtx)
        ld b,a
        ld a,(avty)
        ld c,a
        ret

avtx:   db 0
avty:   db 0
avtm:   db 0
avvx:   db 0
avvy:   db 0
avk:    db 0
avside: db 0
upend:
        assert aibonus >= RESX+RESXLEN
        assert upend <= 0x10000
        OUTEND

; the game over board, run from the spare top of the picture's page (SCR0,
; after SCRX)
        OUTPUT "gotimes.bin"
        org 0xFCC0
        include "gotimes.asm"
gotend:
        assert gotend <= 0x10000
        OUTEND

; and the track select screen
        OUTPUT "select.bin"
        org gatebuf
selbase:
        include "selcode.asm"
selend:
        assert selend <= WORKEND
        OUTEND

; the menu, and the players joining
        OUTPUT "menu.bin"
        org gatebuf
        include "menucode.asm"
menuend:
        assert menuend <= WORKEND
        OUTEND
        OUTPUT "join.bin"
        org gatebuf
        include "joincode.asm"
joinend:
        assert joinend <= WORKEND
        OUTEND
