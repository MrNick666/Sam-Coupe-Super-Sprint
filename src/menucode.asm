; ---------------------------------------------------------------------------
; The menu (an overlay run from gatebuf; the picture's in BGPAGE). Keys 0-4
; choose (with a page for defining keys, and the credits). Returns A = 0 to
; start a game, 0x80 + track for F1-F8 (testing: straight into a race).
; ---------------------------------------------------------------------------
menuentry:
        ld a,BGPAGE
        out (HMPR),a
        ld a,MODE4|BGPAGE
        out (VMPR),a
        ld a,BGPAGE
        call setpalp
        ld a,BGPAGE
        out (HMPR),a
        ld a,(mplay)            ; Goal 7 (still going if it's back from the
        or a                    ;  high scores)
        jr z,1F
        ld a,(mcur)
        cp 6
        jr z,.main
1:      ld a,6
        call mstart
.main:  ld hl,mainmenu
        call mshow
        ld hl,500               ; 10 seconds left alone: the high scores
        ld (midle),hl
.loop:  call mframe
        ld hl,(midle)
        dec hl
        ld (midle),hl
        ld a,h
        or l
        ld a,0x40
        ret z
        call mfkeys
        jr nc,1F
        or 0x80                 ; (testing: F1-F8 straight into a race)
        ret
1:      call mdigit
        jr nc,.loop
        or a
        ret z                   ; 0: start
        dec a
        jr z,.keys
        dec a
        jr z,.music
        dec a
        jr nz,.loop
        ld hl,credits           ; 3: credits, until a key
        call mshow
1:      call mframe
        call mscan
        jr nc,1B
        jr .main
.music: ld a,(mmute)            ; 2: music on/off
        xor 1
        ld (mmute),a
        di
        push af
        call mrestore           ; (the music silenced, or back, at once)
        pop af
        ei
        jr nz,1F
        ld hl,sfxpick           ; (a ding when it comes back on)
        di
        call sfxstart
        ei
1:      call mwait
        jr .loop
.keys:  ld hl,keymenu           ; 1: whose keys?
        call mshow
1:      call mframe
        call mdigit
        jr nc,1B
        cp 4
        jr z,.main
        jr nc,1B
        or a
        jr z,1B
        dec a
        call defkeys
        jr .keys

midle:  dw 0

; lines HL (count, then 0-terminated strings) on the lower part, centred;
; then wait for everything to be let go
mshow:  push hl
        ld a,MBLUE
        ld bc,112*256+8
        ld e,72
        ld l,MTOP-2
        call mclear
        pop hl
        ld b,(hl)               ; lines
        inc hl
        ld a,(hl)               ; gap
        inc hl
        ld (mgap),a
        ld c,(hl)               ; top row
        inc hl
1:      push bc
        push hl
        call mcentre
        pop hl
2:      ld a,(hl)               ; (on to the next string)
        inc hl
        or a
        jr nz,2B
        pop bc
        ld a,(mgap)
        add a,c
        ld c,a
        djnz 1B
        jp mwait
mgap:   db 0

; a digit key 0-5 just pressed? carry, A = digit
mdigit: ld a,0xef               ; 0
        in a,(0xfe)
        bit 0,a
        jr nz,1F
        xor a
        scf
        ret
1:      ld a,0xf7               ; 1-5
        in a,(0xfe)
        cpl
        and 31
        ret z
        ld b,0
2:      inc b
        rrca
        jr nc,2B
        ld a,b
        scf
        ret

mainmenu: db 4,18,MTOP      ; (lines, gap, top: the last ~8 rows from the bottom)
        db "a START GAME",0
        db "b DEFINE KEYS",0
        db "c MUSIC ON/OFF",0
        db "d CREDITS",0
keymenu: db 4,18,MTOP
        db "b PLAYER 1 CONTROLS",0
        db "c PLAYER 2 CONTROLS",0
        db "d PLAYER 3 CONTROLS",0
        db "e BACK TO MENU",0
credits: db 5,14,MTOP+1
        db "SAM COUPE VERSION",0
        db "GRAPHICS MR NICK666",0
        db "CODE CLAUDE",0
        db "MUSIC ATARI GAMES",0
        db "LIGHTNING STUDIOS 2026",0

mframe: ld hl,vbl
1:      ld a,(hl)
        or a
        jr z,1B
        ld (hl),0
        ret
; wait until no key is down
mwait:  call mframe
        call mscan
        jr c,mwait
        ret

; any key down? carry and A = its code
mscan:  ld e,0                  ; code of bit 0 of this row
        ld hl,rowhi
.r:     ld b,(hl)
        ld c,0xfe
        in a,(c)
        cpl
        and 31
        jr nz,.hit
        ld a,e
        cp 64
        jr nc,.n                ; (row 8 has no F9 half)
        ld c,0xf9
        in a,(c)
        cpl
        and 0xe0
        jr nz,.hit
.n:     inc hl
        ld a,e
        add a,8
        ld e,a
        cp 72
        jr c,.r
        or a
        ret
.hit:   ld d,e
1:      rrca
        jr c,2F
        inc d
        jr 1B
2:      ld a,d
        scf
        ret

; define player A's keys on the lower half of the menu
defkeys:
        ld (dplayer),a
        ld a,MBLUE              ; clear the options
        ld bc,112*256+8
        ld e,72
        ld l,MTOP-2
        call mclear
        ld a,(dplayer)
        add a,'1'
        ld (dtitle+7),a
        ld hl,dtitle
        ld c,MTOP
        call mcentre
        xor a
.k:     ld (dkey),a
        ld e,a                  ; label
        add a,a
        ld l,a
        ld h,0
        ld bc,dlabels
        add hl,bc
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(dkey)
        call drow
        ld b,13
        call mtext
        call mwait
1:      call mframe
        call mscan
        jr nc,1B
        ld (dcode),a
        call dtaken             ; someone else's? (then wait for another)
        jr c,1B
        ld a,(dplayer)          ; keytab + player*3 + key
        ld c,a
        add a,a
        add a,c
        ld hl,dkey
        add a,(hl)
        ld e,a
        ld d,0
        ld hl,keytab
        add hl,de
        ld a,(dcode)
        ld (hl),a
        add a,a                 ; its name
        ld e,a
        ld d,0
        ld hl,keynames
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(dkey)
        call drow
        ld b,72
        call mtext
        ld a,(dkey)
        inc a
        cp 3
        jr nz,.k
        call mwait
        ld b,40
1:      push bc
        call mframe
        pop bc
        djnz 1B
        ret
; is (dcode) taken: by another player's keys, the game's own (M, ESC), or one of
; this player's keys already chosen? carry if so
dtaken: ld hl,keytab
        ld c,0                  ; C = slot 0-8
1:      ld a,(dplayer)          ; (this player's slots from (dkey) on are
        ld b,a                  ;  being redefined: they don't count)
        add a,a
        add a,b
        ld b,a
        ld a,c
        sub b
        jr c,2F
        cp 3
        jr nc,2F
        ld b,a
        ld a,(dkey)
        cp b
        jr c,3F
        jr z,3F
2:      ld a,(dcode)
        cp (hl)
        scf
        ret z
3:      inc hl
        inc c
        ld a,c
        cp 9
        jr nz,1B
        ld hl,dres              ; and the game's own keys
.joy:   ld b,3
        ld a,(dcode)
1:      cp (hl)
        scf
        ret z
        inc hl
        djnz 1B
        or a
        ret
dres:   db 7*8+2,3*8+5,7*8+2    ; M (music on/off), ESC (quit)

; C = row of line A (under the title)
drow:   ld c,MTOP+18
        or a
        ret z
1:      push af
        ld a,c
        add a,18
        ld c,a
        pop af
        dec a
        jr nz,1B
        ret

; fill: A = byte, B = bytes wide, C = column, E = rows, L = top row
mclear: ld h,l
        ld l,0
        srl h
        rr l
        ld d,a
        ld a,c
        add a,l
        ld l,a
        set 7,h
.r:     push hl
        push bc
1:      ld (hl),d
        inc hl
        djnz 1B
        pop bc
        pop hl
        push bc
        ld bc,128
        add hl,bc
        pop bc
        dec e
        jr nz,.r
        ret

; text HL (0-terminated) centred on row C
mcentre:
        push hl
        push bc
        ld b,0                  ; width in bytes
1:      ld a,(hl)
        inc hl
        or a
        jr z,2F
        push hl
        call mglyph
        ld a,b
        jr nc,3F
        add a,(hl)
        jr 4F
3:      add a,2
4:      ld b,a
        pop hl
        jr 1B
2:      ld a,64
        srl b
        sub b
        ld b,a
        pop de                  ; (C back)
        ld c,e
        pop hl
        ; fall into mtext
; text HL at column B, row C
mtext:  ld a,(hl)
        inc hl
        or a
        ret z
        push hl
        push bc
        call mglyph
        pop bc
        jr nc,1F
        push hl
        push bc
        call mdraw
        pop bc
        pop hl
        ld a,b
        add a,(hl)
        ld b,a
        jr 2F
1:      inc b                   ; (space)
        inc b
2:      pop hl
        jr mtext

; character A -> HL = its glyph, carry (no carry: not in the font)
mglyph: ld hl,fontchars
        ld c,0
1:      cp (hl)
        jr z,2F
        inc hl
        inc c
        ld e,a
        ld a,(hl)
        or a
        ld a,e
        jr nz,1B
        or a
        ret
2:      ld l,c
        ld h,0
        add hl,hl
        ld de,fontptrs
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        scf
        ret

; F1-F8? carry, A = track (as on the track select screen)
mfkeys: ld a,0xfe
        in a,(0xf9)
        ld c,0
        call .bits
        ret c
        ld a,0xfd
        in a,(0xf9)
        ld c,3
        call .bits
        ret c
        ld a,0xfb
        in a,(0xf9)
        or 0x80
        ld c,6
.bits:  cpl
        rlca
        rlca
        rlca
        ld b,3
1:      rrca
        jr c,2F
        inc c
        djnz 1B
        or a
        ret
2:      ld a,c
        scf
        ret

dtitle:  db "PLAYER 1 CONTROLS",0
dlabels: dw dl0,dl1,dl2
dl0:     db "LEFT",0
dl1:     db "RIGHT",0
dl2:     db "ACCELERATE",0
dplayer: db 0
dkey:    db 0
dcode:   db 0

; key names, by code (row * 8 + bit)
keynames:
        dw kSHIFT,kZ,kX,kC,kV,kF1,kF2,kF3
        dw kA,kS,kD,kF,kG,kF4,kF5,kF6
        dw kQ,kW,kE,kR,kT,kF7,kF8,kF9
        dw k1,k2,k3,k4,k5,kESC,kTAB,kCAPS
        dw k0,k9,k8,k7,k6,kMINUS,kPLUS,kDEL
        dw kP,kO,kI,kU,kY,kEQU,kQUOTE,kF0
        dw kENTER,kL,kK,kJ,kH,kSEMI,kCOLON,kEDIT
        dw kSPACE,kSYM,kM,kN,kB,kCOMMA,kDOT,kINV
        dw kCTRL,kUP,kDOWN,kLEFT,kRIGHT,kNONE,kNONE,kNONE
kSHIFT: db "SHIFT",0
kZ:     db "Z",0
kX:     db "X",0
kC:     db "C",0
kV:     db "V",0
kF1:    db "F1",0
kF2:    db "F2",0
kF3:    db "F3",0
kA:     db "A",0
kS:     db "S",0
kD:     db "D",0
kF:     db "F",0
kG:     db "G",0
kF4:    db "F4",0
kF5:    db "F5",0
kF6:    db "F6",0
kQ:     db "Q",0
kW:     db "W",0
kE:     db "E",0
kR:     db "R",0
kT:     db "T",0
kF7:    db "F7",0
kF8:    db "F8",0
kF9:    db "F9",0
k1:     db "1",0
k2:     db "2",0
k3:     db "3",0
k4:     db "4",0
k5:     db "5",0
kESC:   db "ESC",0
kTAB:   db "TAB",0
kCAPS:  db "CAPS",0
k0:     db "0",0
k9:     db "9",0
k8:     db "8",0
k7:     db "7",0
k6:     db "6",0
kMINUS: db "MINUS",0
kPLUS:  db "PLUS",0
kDEL:   db "DELETE",0
kP:     db "P",0
kO:     db "O",0
kI:     db "I",0
kU:     db "U",0
kY:     db "Y",0
kEQU:   db "EQUALS",0
kQUOTE: db "QUOTE",0
kF0:    db "F0",0
kENTER: db "ENTER",0
kL:     db "L",0
kK:     db "K",0
kJ:     db "J",0
kH:     db "H",0
kSEMI:  db "SEMICOLON",0
kCOLON: db "COLON",0
kEDIT:  db "EDIT",0
kSPACE: db "SPACE",0
kSYM:   db "SYMBOL",0
kM:     db "M",0
kN:     db "N",0
kB:     db "B",0
kCOMMA: db "COMMA",0
kDOT:   db "DOT",0
kINV:   db "INV",0
kCTRL:  db "CTRL",0
kUP:    db "UP",0
kDOWN:  db "DOWN",0
kLEFT:  db "LEFT",0
kRIGHT: db "RIGHT",0
kNONE:  db "-",0
        include "font.inc"
