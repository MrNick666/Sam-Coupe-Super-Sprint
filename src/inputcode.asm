; ---------------------------------------------------------------------------
; Players' controls and the front end's running order.
;
; Each player has three keys (left, right, accelerate), redefinable from the
; menu. Player 1 starts on the cursor keys, player 2 on joystick 1 (6 7 0)
; and player 3 on joystick 2 (1 2 5): the joysticks are just those keys.
; A key code is row * 8 + bit: rows 0-7 are the keyboard half-rows (bits 0-4
; on port FE, bits 5-7 on port F9), row 8 the cursor/CTRL row.
; ---------------------------------------------------------------------------
keytab:  db 8*8+3,8*8+4,8*8+1   ; player 1: cursor left, right, up
         db 4*8+4,4*8+3,4*8+0   ; player 2: joystick 1 (6, 7, 0)
         db 3*8+0,3*8+1,3*8+4   ; player 3: joystick 2 (1, 2, 5)
humans:  db 1                   ; which of cars 0-2 have a player (bits)
rdmask:  db 0                   ; players rdkeys listens to (bits)

; A = key code: NZ if it's down
keydown:
        push bc
        push hl
        ld c,a
        rrca
        rrca
        rrca
        and 15                  ; row
        ld hl,rowhi
        add a,l
        ld l,a
        jr nc,1F
        inc h
1:      ld b,(hl)               ; its address high byte
        ld a,c
        and 7
        ld h,a                  ; bit
        ld c,0xfe
        cp 5
        jr c,1F
        ld c,0xf9               ; (bits 5-7: port F9)
1:      in a,(c)
        inc h
2:      dec h
        jr z,3F
        rrca
        jr 2B
3:      cpl
        and 1
        pop hl
        pop bc
        ret
; NZ if any key's down (or a joystick's moved): every row at once
anykey: push bc
        xor a
        in a,(0xfe)             ; (high byte 0: rows 0-7)
        ld b,a
        ld a,0xff               ; (row 8: the cursors)
        in a,(0xfe)
        and b
        or 0xe0
        ld b,a
        xor a
        in a,(0xf9)             ; (bits 5-7: F keys, ESC and so on)
        or 0x1f
        and b
        inc a
        pop bc
        ret
rowhi:  db 0xfe,0xfd,0xfb,0xf7,0xef,0xdf,0xbf,0x7f,0xff

; A = player 0-2 -> A: bit 0 left, 1 right, 2 accelerate
playerin:
        push bc
        push de
        push hl
        ld e,a
        add a,a
        add a,e
        ld l,a
        ld h,0
        ld bc,keytab
        add hl,bc
        ld d,0                  ; D = the bits
        ld b,3
        ld c,1
1:      ld a,(hl)
        inc hl
        push bc
        call keydown
        pop bc
        jr z,2F
        ld a,d
        or c
        ld d,a
2:      sla c
        djnz 1B
        ld a,d
        pop hl
        pop de
        pop bc
        ret

; in menus: what the players in (rdmask) are pressing, together
rdkeys: ld a,(rdmask)
        ld e,a
        ld c,0
        xor a
1:      rr e
        jr nc,2F
        push af
        push de
        push bc
        call playerin
        pop bc
        or c
        ld c,a
        pop de
        pop af
2:      inc a
        cp 3
        jr nz,1B
        ld a,c
        ret

; ---------------------------------------------------------------------------
; the front end: menu, players joining, track select. Returns A = track.
frontend:
        ld hl,0x8000+24592
        ld (lzend),hl
        ld hl,menulz            ; the menu
        ld de,menuovl
        call runscreen
        cp 0x40                 ; (left a while: the high scores, then back)
        jr nz,1F
        ld a,3
        call hiscrun
        ld a,RESPAGE            ; (twice round: a demo race)
        out (HMPR),a
        call demochk
        jr nc,frontend
        ret
1:      bit 7,a
        jr nz,.test
        call newgame
        ld hl,0x8000+24592
        ld (lzend),hl
        ld hl,joinlz            ; who's playing
        ld de,joinovl
        call runscreen
        ld (humans),a
        jp choosetrack
.test:  push af                 ; F1-F8 on the menu: player 1, that track
        call newgame
        ld a,1
        ld (humans),a
        pop af
        and 7
        ret

; scores, spanners and upgrades back to nothing
newgame:
        ld a,1                  ; (ESCAPE goes back to the title from now on)
        ld (escok),a
        xor a                   ; first time round the tracks, from track 1
        ld (dcount),a
        ld (gloop),a
        ld (track),a
        ld (played),a
        ld hl,pstat
        ld b,9
1:      ld (hl),0
        inc hl
        djnz 1B
        ld hl,upgrades
        ld b,NCARS*3
1:      ld (hl),0
        inc hl
        djnz 1B
        IFDEF HSCORE
        ld hl,HSCORE            ; test: blue starts with points
        ld (pstat),hl
        ENDIF
        IFDEF SPTEST
        ld a,SPTEST             ; test: blue starts with spanners
        ld (pstat+2),a
        ENDIF
        ret

; unpack picture HL into the track page, load overlay DE (page, offset,
; length) into gatebuf and run it
runscreen:
        push de
        call blackpal
        ld a,BGPAGE
        call unpackfrom
        pop hl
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
        call gatebuf
        push af
        call blackpal
        pop af
        ret

menulz:  db MENULZPAGE
         dw MENULZOFF,MENULZLEN
joinlz:  db JOINLZPAGE
         dw JOINLZOFF,JOINLZLEN
menuovl: db MENUOPAGE
         dw MENUOOFF,MENUOLEN
joinovl: db JOINOPAGE
         dw JOINOOFF,JOINOLEN
