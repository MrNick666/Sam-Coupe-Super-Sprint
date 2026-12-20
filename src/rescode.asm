; ---------------------------------------------------------------------------
; Lap times and the results screen ('Winner's Circle').
;
; The picture lives untouched in WINPAGE; for each race it's copied into
; RESPAGE, whose top 8K (RESX) holds the digits and the podium colour
; changes, and everything is drawn there. RESPAGE is then shown as it is.
; ---------------------------------------------------------------------------
RESPAGE  equ 20
WINPAGE  equ 22
UPGPAGE  equ 28         ; upgrade screen, drawn and shown (+ its data at UPGX)
UPGSRC   equ 30         ; upgrade screen picture, untouched
RESTIME  equ 700        ; frames on show (or until a key)
ENDWAIT  equ 300        ; frames the others get to finish after the winner

; a car (IX) has just crossed the finish line onto lap A
laptime:
        cp LAPS+2
        ret nc                  ; (still driving after the race)
        ld hl,(clock)
        cp 1
        jr nz,.later
        ld (ix+C_FIRST),l       ; the first crossing: the clock starts
        ld (ix+C_FIRST+1),h
        jr .lt
.later: ld (ix+C_LAST),l
        ld (ix+C_LAST+1),h
        ld e,(ix+C_LT)          ; this lap's time
        ld d,(ix+C_LT+1)
        or a
        sbc hl,de
        ex de,hl                ; DE = lap time
        ld l,(ix+C_BEST)
        ld h,(ix+C_BEST+1)
        ld b,a
        ld a,h
        or l
        jr z,.best              ; (first full lap)
        or a
        sbc hl,de
        jr c,.nobest
.best:  ld (ix+C_BEST),e
        ld (ix+C_BEST+1),d
.nobest:
        ld a,b
        ld hl,(clock)
.lt:    ld (ix+C_LT),l
        ld (ix+C_LT+1),h
        cp LAPS+1
        ret nz
        ld hl,finorder          ; finished: which place?
        inc (hl)
        ld a,(hl)
        ld (ix+C_ORDER),a
        ld a,(ix+C_AI)          ; a player home: the crowd (music off)
        or a
        ret nz
        ld hl,sfxcrowd
        ld a,2
        jp rsfx

; copy pccount bytes from page pcsp offset pcso to page pcdp offset pcdo,
; 512 at a time through buf2k (offsets 0-16383 in that page)
pcopy:  ld hl,(pccount)
        ld a,h
        or l
        ret z
        ld bc,512
        or a
        sbc hl,bc
        jr nc,1F
        add hl,bc               ; the last bit
        ld b,h
        ld c,l
        ld hl,0
1:      ld (pccount),hl
        push bc
        ld a,(pcsp)
        out (HMPR),a
        ld hl,(pcso)
        set 7,h
        ld de,buf2k
        ldir
        pop bc
        push bc
        ld a,(pcdp)
        out (HMPR),a
        ld hl,buf2k
        ld de,(pcdo)
        set 7,d
        ldir
        pop bc
        ld hl,pcsp
        call .adv
        ld hl,pcdp
        call .adv
        jr pcopy
.adv:   push hl                 ; (HL) page, (HL+1) offset += BC
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        add hl,bc
        ex de,hl
        ld a,d
        res 6,d                 ; past 16K: next page
        ld (hl),d
        dec hl
        ld (hl),e
        pop hl
        and 0x40
        ret z
        inc (hl)
        ret

; set up a copy: A = from page, HL = offset; C = to page, DE = offset;
; (pccount) already set. Offsets may be over 16K.
pcset:  call .norm
        ld (pcsp),a
        ld (pcso),hl
        ex de,hl
        ld a,c
        call .norm
        ld (pcdp),a
        ld (pcdo),hl
        jp pcopy
.norm:  bit 6,h
        ret z
        res 6,h
        inc a
        ret

; at start up: the pictures and their data into their pages

; the track select screen: picture into the track page, its data above
; it, then the overlay. Returns A = track; players get their bonus spanners
choosetrack:
        ld a,COURSESEL
        call mstart
        call blackpal
        ld hl,0x8000+24592
        ld (lzend),hl
        ld hl,sellz
        ld a,BGPAGE
        call unpackfrom
        ld hl,SELXLEN
        ld (pccount),hl
        ld a,SELXSRCPAGE
        ld hl,SELXSRCOFF
        ld c,BGPAGE
        ld de,SELX-0x8000
        call pcset
        ld a,SELOSRCPAGE
        out (HMPR),a
        ld hl,0x8000+SELOSRCOFF
        ld de,selbase
        ld bc,SELOLEN
        ldir
        ld a,(humans)           ; (the players steer the wheel)
        ld (rdmask),a
        call selbase
        push af
        srl a                   ; bonus spanners for each player:
        ld b,a                  ; medium 1, hard 2, very hard 3
        ld a,(humans)
        ld c,a
        ld hl,pstat+2
        ld de,3
1:      rr c
        jr nc,2F
        ld a,(hl)
        add a,b
        ld (hl),a
2:      add hl,de
        ld a,l
        cp low (pstat+11)
        jr nz,1B
        call blackpal
        pop af
        ret

golz:   db WINLZPAGE           ; (put where the winner's packed picture was,
        dw WINLZOFF,GOLZLEN     ;  at start up)
winlz:  db WINLZPAGE
        dw WINLZOFF,WINLZLEN
upglz:  db UPGLZPAGE
        dw UPGLZOFF,UPGLZLEN
sellz:  db SELLZPAGE
        dw SELLZOFF,SELLZLEN

; the race is over: bring in the overlay (results, upgrades) and run it
; title palette, title page on show
titleshow:
1:      in a,(STATUS)           ; (at the frame interrupt, the bottom border:
        and 8                   ;  the colours and picture change out of
        jr nz,1B                ;  sight, not halfway down the screen)
        ld hl,titlepal
        ld b,0
1:      ld a,(hl)
        inc hl
        ld c,CLUT
        out (c),a
        inc b
        ld a,b
        cp 16
        jr nz,1B
        ld a,MODE4|TITLEPAGE
        out (VMPR),a
        ret

; game over: the high score table (anyone who's made it puts their
; initials in), then the title
gameover:
        xor a
        ld (escok),a
        call hiscrun
        jp restart

; the high score overlay on the menu's picture: A = 0 game over (initials,
; then the table), 3 the table only
hiscrun:
        ld (hiscgo+1),a
        call blackpal
        ld hl,0x8000+24592
        ld (lzend),hl
        ld a,(hiscgo+1)         ; game over: its picture into the (free)
        or a                    ;  screen pages too
        ld hl,golz
        ld a,SCR0
        call z,unpackfrom
        ld hl,0x8000+24592      ; the menu's picture to put it on
        ld (lzend),hl
        ld hl,menulz
        ld a,BGPAGE
        call unpackfrom
        ld a,UPGSRC             ; the overlay
        out (HMPR),a
        ld hl,0xe010
        ld de,gatebuf
        ld bc,HISCLEN
        ldir
        ld a,MODE4|BGPAGE       ; (the overlay puts the colours on when it's
        out (VMPR),a            ;  drawn)
        ld a,MODE4|BGPAGE
        out (VMPR),a
        ei
        ld a,(hiscgo+1)
        ld l,a
        ld h,0
        ld de,gatebuf
        add hl,de
        jp (hl)
hiscgo: db 0,0

played: db 0                    ; players in this game (bits)
lasthum: db 0                   ; players in the last race (bits)

; ESCAPE pressed (from the frame interrupt): drop everything, back to the
; title screen and on from there as at start up
demoend:
        di                      ; the demo over: on to the menu (in the
        ld sp,0x8000            ;  results page's top)
        ld a,RESPAGE
        out (HMPR),a
        jp demoup
restart:
        di
        ld sp,0x8000
        xor a
        ld (escok),a
        call mstop
        ld hl,sfxnone
        call sfxstart
        call blackpal
        ld hl,0x8000+24576      ; the title, unpacked over the mask page
        ld (lzend),hl
        ld hl,titlelz
        ld a,TITLEPAGE
        call unpackfrom
        call titleshow
        ld a,0xff               ; (the escape key let go first)
1:      ld a,0xf7
        in a,(0xf9)
        bit 5,a
        jr z,1B
        ei
        jp init.title

; the title screen (already showing): Next Stage for 10 seconds, the last
; two fading out, then on to the menu (a key goes straight there)
TITLEPAGE equ 18
TITLEHOLD equ 404       ; frames at full volume (then 16 steps of 6)
title:  di
        ld a,NEXTSTAGE
        call mstart
        ei
        ld bc,TITLEHOLD
.hold:  call .frame
        jr nz,.stop
        dec bc
        ld a,b
        or c
        jr nz,.hold
        ld a,1
.fade:  push af
        di
        call mfadeset
        ei
        ld b,6
1:      push bc
        call .frame
        pop bc
        jr nz,.done
        djnz 1B
        pop af
        inc a
        cp 17
        jr nz,.fade
        push af
.done:  pop af
.stop:  di
        call mstop
        xor a
        call mfadeset
        ei
        ret
; wait for the next frame; NZ if a key is down
.frame: ld hl,vbl
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        xor a
        in a,(0xfe)
        and 0x1f
        cp 0x1f
        ret

between:
        ld a,NEXTSTAGE
        call mstart
        ld a,SCRNSRCPAGE
        out (HMPR),a
        ld hl,0x8000+SCRNSRCOFF
        ld de,scrbase
        ld bc,SCRNLEN
        ldir
        jp scrbase

pcsp:    db 0
pcso:    dw 0
pcdp:    db 0
pcdo:    dw 0
pccount: dw 0
finorder: db 0

; recolour pixels: HL = spans (rows: offset, count, flag bytes; ends
; with a 00xx offset), DE = map (16 bytes, then exceptions: count, then
; offset, value with bit 4 = left pixel). Used by the results, upgrade and
; track select screens.
recolour:
        push hl
        ex de,hl
        ld de,rmapt
        ld bc,16
        ldir                    ; HL -> exception count
        ld (rexc),hl
        pop hl
.row:   ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,d
        or a
        jr z,.exc               ; (end)
        ld b,(hl)
        inc hl
.byte:  ld c,(hl)               ; bit 1: left pixel, bit 0: right
        inc hl
        push hl
        ld a,(de)
        bit 1,c
        jr z,1F
        rrca
        rrca
        rrca
        rrca
        call .map
        rlca
        rlca
        rlca
        rlca
        ld l,a
        ld a,(de)
        and 0x0f
        or l
1:      bit 0,c
        jr z,2F
        ld l,a
        and 0x0f
        call .map
        ld h,a
        ld a,l
        and 0xf0
        or h
2:      ld (de),a
        inc de
        pop hl
        djnz .byte
        jr .row
.map:   push hl                 ; A (0-15, maybe with junk above) -> map
        and 0x0f
        ld hl,rmapt
        add a,l
        ld l,a
        ld a,(hl)
        pop hl
        ret
.exc:   ld hl,(rexc)
        ld b,(hl)
        inc hl
        ld a,b
        or a
        ret z
.e:     ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)
        inc hl
        bit 4,a
        jr z,1F
        rlca
        rlca
        rlca
        rlca
        and 0xf0
        ld c,a
        ld a,(de)
        and 0x0f
        jr 2F
1:      and 0x0f
        ld c,a
        ld a,(de)
        and 0xf0
2:      or c
        ld (de),a
        djnz .e
        ret


rexc:    dw 0

; palette from page A's picture
setpalp:
        out (HMPR),a
        ld hl,0x8000+24576
        ld b,0
1:      ld a,(hl)
        inc hl
        ld c,CLUT
        out (c),a
        inc b
        ld a,b
        cp 16
        jr nz,1B
        ret

